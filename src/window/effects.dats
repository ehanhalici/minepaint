// src/window/effects.dats
// Etki yorumlayicisi (G22): cekirdegin `Need(k)` istegini dosya sistemi ve gunluk kanitlariyla yerine getirir,
// ayni turden `Answer(k)` dondurur. Oturum dosyasi: ~/.config/minepaint/session.conf.
// Okuma: en cok 4096 satir okunur (tavanda hala satir varsa ReadTruncated); dosya yoksa (ilk calisma) ret degildir.
// fgets false dondugunde dosya sonu ile okuma hatasi ayrilir (file_read_stop): hata SessionReadFailed'dir, kismi
// satirlar uygulanmaz ve tek satir loglanir; cikistaki kayit bastirilir (SavePolicy, window/events.dats).
// Yazma: atomik kalicilik: gecici dosya + fflush + fsync + denetimli fclose + rename; herhangi bir adim basarisizsa
// iyi dosyanin uzerine yazilmaz, gecici dosya silinir ve neden tek satir olarak kaydedilir.
// Ret ve basarisizlik satirlarinin metni yalniz buradadir: window.dats ve xi2.dats ile ayni JSON bicimi
// (`{"level":..,"event":..,"status":..,"reason":..,"fallback":..}`; ret warn, kayit basarisizligi error).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
staload "sys/buf.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "sys/text_io.sats"
staload "effect/need.sats"
staload "window/effects.sats"

// --- Yol ---
// HOME + suffix yolunu tampona yazar; HOME bossa ya da yol kapasiteye sigmazsa false (yol kullanilmaz).
fn build_session_path{n:pos}(fsio: !FS_IO | buf: !Text(n), cap: int(n), suffix: string): bool = let
    val home_str = getenv_or_empty(fsio | "HOME")
in
    if airlock_cstr_len(home_str) > 0 then let
        val r = mp_format_path(buf, cap, home_str, suffix)
    in
        (r >= 0) && (r < cap)
    end else
        false
end

// Dizin kipi 0755 (sekizli) = 493.
fn ensure_dir(fsio: !FS_IO | buf: !Text(512), suffix: string): void =
    if build_session_path(fsio | buf, 512, suffix) then let
        (* seen: dizin varsa EEXIST beklenir; gercek hata sonraki fopen'da SaveOpenFailed olarak kaydedilir *)
        val _ = mkdir(fsio | buf, 493u)
    in
        ()
    end else
        ()

fn ensure_dirs(fsio: !FS_IO | ): void = let
    val buf = text_new(512)
    val () = ensure_dir(fsio | buf, "/.config")
    val () = ensure_dir(fsio | buf, "/.config/minepaint")
in
    text_free(buf)
end

// --- Okuma ---
// fgets false dondu: dosya sonu (okunan satirlar tam dosyadir) ya da okuma hatasi. Hatada kismen okunan satirlar
// burada birakilir; cekirdege yalniz SessionReadFailed gider (kismi oturum uygulanmaz, kaydetme bastirilir).
fn read_stopped{i:nat | i <= session_read_max}(fsio: !FS_IO | f: !File, acc: SessionLines(i)): SessionRead =
    case+ file_read_stop(fsio | f) of
    | ReadStopEof() => SessionReadLines(list_vt_reverse(acc), ReadComplete())
    | ReadStopError() => (session_lines_free(acc); SessionReadFailed())

// Tavanda bir satir daha okunabiliyorsa dosya bitmemistir: fazlasi okunmaz (ReadTruncated).
fn read_probe{i:nat | i <= session_read_max}(fsio: !FS_IO | f: !File, acc: SessionLines(i)): SessionRead = let
    val probe = text_new(256)
    val more = fgets(fsio | probe, 256, f)
    val () = text_free(probe)
in
    if more then SessionReadLines(list_vt_reverse(acc), ReadTruncated()) else read_stopped(fsio | f, acc)
end

// Satirlar ters sirada biriktirilir ve sonda cevrilir. Olcu tavan - i.
fun read_lines{i:nat | i <= session_read_max} .<session_read_max - i>. (
    fsio: !FS_IO | f: !File,
    i: int(i),
    acc: SessionLines(i)
): SessionRead =
    if i >= 4096 then
        read_probe(fsio | f, acc)
    else let
        val line = text_new(256)
    in
        if fgets(fsio | line, 256, f) then
            read_lines(fsio | f, i + 1, list_vt_cons(line, acc))
        else let
            val () = text_free(line)
        in
            read_stopped(fsio | f, acc)
        end
    end

// Dosya acilamazsa (yok: ilk calisma) varsayilanlar kalir; bu bir ret degildir. Okuma akisinin kapanisi
// sonucu degistirmez: sonuc fclose'dan ONCE kesinlesti (tum satirlar ferror'suz okundu ya da hata zaten
// SessionReadFailed); okuma akisinda bosaltilacak tampon yoktur (gerekce: sys/libc.dats file_close).
fn read_open(fsio: !FS_IO | path: !Text(512)): SessionRead =
    case+ file_open(fsio | path, "r") of
    | ~None_vt() => SessionReadAbsent()
    | ~Some_vt(f) => let
            val r = read_lines(fsio | f, 0, list_vt_nil())
            val () = file_close(fsio | f)
        in
            r
        end

// Yol kurulamadiysa (HOME bos ya da sigmadi) okuma yapilmaz.
fn read_at(fsio: !FS_IO | path: !Text(512), ok_path: bool): SessionRead =
    if ok_path then read_open(fsio | path) else SessionReadNoPath()

// Okuma hatasi G/C basarisizligidir (ret degil): kabukta tek satir olarak kaydedilir. Diger sonuclarin satirlari
// cekirdekten SessionRejects olarak gelir (NeedLogRejects).
fn report_read(logio: !LOG_IO | r: !SessionRead): void =
    case+ r of
    | SessionReadFailed() =>
        log_error(
            logio | "{\"level\":\"error\",\"event\":\"session_load\",\"status\":\"failed\",\"reason\":\"read_failed\",\"fallback\":\"keep_previous_file\"}"
        )
    | SessionReadNoPath() => ()
    | SessionReadAbsent() => ()
    | SessionReadLines(_, _) => ()

fn session_read(fsio: !FS_IO, logio: !LOG_IO | ): SessionRead = let
    val path = text_new(512)
    val ok_path = build_session_path(fsio | path, 512, "/.config/minepaint/session.conf")
    val r = read_at(fsio | path, ok_path)
    val () = text_free(path)
    val () = report_read(logio | r)
in
    r
end

// --- Yazma ---
// Ust duzey (ic ice degil): dogrusal !File parametresi ic ice fonksiyonda C koduna dogru uretilmez.
fun put_lines{m:nat} .<m>. (fsio: !FS_IO | f: !File, ls: !SessionLines(m)): bool =
    case+ ls of
    | @list_vt_cons(x, xs) => let
            val ok = fputs(fsio | x, f) >= 0
            val r = if ok then put_lines(fsio | f, xs) else false
            prval () = fold@(ls)
        in
            r
        end
    | list_vt_nil() => true

fn sync_to_disk(fsio: !FS_IO | f: !File): bool =
    (fflush(fsio | f) = 0) andalso (fsync(fsio | fileno(fsio | f)) = 0)

fn write_and_sync{m:nat}(fsio: !FS_IO | f: !File, ls: !SessionLines(m)): SaveFate =
    if not(put_lines(fsio | f, ls)) then
        SaveWriteFailed()
    else if not(sync_to_disk(fsio | f)) then
        SaveSyncFailed()
    else
        SaveOk()

fn save_is_ok(fate: SaveFate): bool =
    case+ fate of
    | SaveOk() => true
    | SaveNoPath() => false
    | SaveFormatOverflow() => false
    | SaveOpenFailed() => false
    | SaveWriteFailed() => false
    | SaveSyncFailed() => false
    | SaveRenameFailed() => false

// fclose hatasi (tampon bosaltilamadi) basarili yazimi da yazma hatasina cevirir; onceki hata korunur.
fn close_fate(fate: SaveFate, closed: bool): SaveFate =
    if closed then fate else if save_is_ok(fate) then SaveWriteFailed() else fate

fn write_tmp{m:nat}(fsio: !FS_IO | p_tmp: !Text(512), ls: !SessionLines(m)): SaveFate =
    case+ file_open(fsio | p_tmp, "w") of
    | ~None_vt() => SaveOpenFailed()
    | ~Some_vt(f) => let
            val fate = write_and_sync(fsio | f, ls)
            val closed = file_close_ok(fsio | f)
        in
            close_fate(fate, closed)
        end

fn discard_tmp(fsio: !FS_IO | p_tmp: !Text(512)): void = let
    (* seen: gecici dosya hic olusmadiysa (open basarisiz) silme basarisiz olur; iyi dosya bundan etkilenmez *)
    val _ = file_remove(fsio | p_tmp)
in
    ()
end

// Yalniz gecici dosya tam yazilip diske indiyse rename edilir; aksi halde onceki iyi dosya yerinde kalir.
fn save_atomically{m:nat}(fsio: !FS_IO | p_tmp: !Text(512), path_buf: !Text(512), ls: !SessionLines(m)): SaveFate = let
    val written = write_tmp(fsio | p_tmp, ls)
    val fate =
        if not(save_is_ok(written)) then
            written
        else if rename(fsio | p_tmp, path_buf) = 0 then
            SaveOk()
        else
            SaveRenameFailed()
in
    if save_is_ok(fate) then fate else (discard_tmp(fsio | p_tmp); fate)
end

fn save_lines{m:nat}(fsio: !FS_IO | ls: SessionLines(m)): SaveFate = let
    val () = ensure_dirs(fsio | )
    val path_buf = text_new(512)
    val tmp_buf = text_new(512)
    val ok_path = build_session_path(fsio | path_buf, 512, "/.config/minepaint/session.conf")
    val ok_tmp = build_session_path(fsio | tmp_buf, 512, "/.config/minepaint/session.conf.tmp")
    val fate =
        if ok_path andalso ok_tmp then
            save_atomically(fsio | tmp_buf, path_buf, ls)
        else
            SaveNoPath()
    val () = session_lines_free(ls)
    val () = text_free(path_buf)
    val () = text_free(tmp_buf)
in
    fate
end

// Bicimleme tasmasi dosyaya dokunmadan basarisizliktir (kirpilmis oturum yazilmaz).
fn save_text(fsio: !FS_IO | t: SessionText): SaveFate =
    case+ t of
    | ~SessionTextLines(ls) => save_lines(fsio | ls)
    | ~SessionTextOverflow() => SaveFormatOverflow()

fn report_save(logio: !LOG_IO | fate: SaveFate): void =
    case+ fate of
    | SaveOk() => ()
    | SaveNoPath() =>
        log_error(
            logio | "{\"level\":\"error\",\"event\":\"session_save\",\"status\":\"failed\",\"reason\":\"no_session_path\",\"fallback\":\"session_not_saved\"}"
        )
    | SaveFormatOverflow() =>
        log_error(
            logio | "{\"level\":\"error\",\"event\":\"session_save\",\"status\":\"failed\",\"reason\":\"format_overflow\",\"fallback\":\"keep_previous_file\"}"
        )
    | SaveOpenFailed() =>
        log_error(
            logio | "{\"level\":\"error\",\"event\":\"session_save\",\"status\":\"failed\",\"reason\":\"open_tmp_failed\",\"fallback\":\"keep_previous_file\"}"
        )
    | SaveWriteFailed() =>
        log_error(
            logio | "{\"level\":\"error\",\"event\":\"session_save\",\"status\":\"failed\",\"reason\":\"write_failed\",\"fallback\":\"keep_previous_file\"}"
        )
    | SaveSyncFailed() =>
        log_error(
            logio | "{\"level\":\"error\",\"event\":\"session_save\",\"status\":\"failed\",\"reason\":\"sync_failed\",\"fallback\":\"keep_previous_file\"}"
        )
    | SaveRenameFailed() =>
        log_error(
            logio | "{\"level\":\"error\",\"event\":\"session_save\",\"status\":\"failed\",\"reason\":\"rename_failed\",\"fallback\":\"keep_previous_file\"}"
        )

fn session_write(fsio: !FS_IO, logio: !LOG_IO | t: SessionText): SaveFate = let
    val fate = save_text(fsio | t)
    val () = report_save(logio | fate)
in
    fate
end

// Bastirilan kayit (run_session SavePolicy kararindan): dosyaya dokunulmaz, neden tek satir.
implement report_save_suppressed(logio | p) =
    case+ p of
    | SaveAllowed() => ()
    | SaveSuppressedLoadFailed() =>
        log_error(
            logio | "{\"level\":\"warn\",\"event\":\"session_save\",\"status\":\"rejected\",\"reason\":\"load_failed_earlier\",\"fallback\":\"keep_previous_file\"}"
        )
    | SaveSuppressedLoadTruncated() =>
        log_error(
            logio | "{\"level\":\"warn\",\"event\":\"session_save\",\"status\":\"rejected\",\"reason\":\"load_truncated_earlier\",\"fallback\":\"keep_previous_file\"}"
        )

// --- Retlerin kaydi ---
fn reject_line(r: SessionReject): string =
    case+ r of
    | RejectNoPath() =>
        "{\"level\":\"warn\",\"event\":\"session_load\",\"status\":\"rejected\",\"reason\":\"no_session_path\",\"fallback\":\"defaults\"}"
    | RejectSwatchIndex() =>
        "{\"level\":\"warn\",\"event\":\"session_load\",\"status\":\"rejected\",\"reason\":\"swatch_index_out_of_range\",\"fallback\":\"default_swatch\"}"
    | RejectSwatchColor() =>
        "{\"level\":\"warn\",\"event\":\"session_load\",\"status\":\"rejected\",\"reason\":\"swatch_color_out_of_range\",\"fallback\":\"default_swatch\"}"
    | RejectActiveSwatch() =>
        "{\"level\":\"warn\",\"event\":\"session_load\",\"status\":\"rejected\",\"reason\":\"active_swatch_out_of_range\",\"fallback\":\"no_active_swatch\"}"
    | RejectGroup() =>
        "{\"level\":\"warn\",\"event\":\"session_load\",\"status\":\"rejected\",\"reason\":\"group_out_of_range\",\"fallback\":\"group_classic\"}"
    | RejectBrushNegative() =>
        "{\"level\":\"warn\",\"event\":\"session_load\",\"status\":\"rejected\",\"reason\":\"brush_index_negative\",\"fallback\":\"startup_brush\"}"
    | RejectScroll() =>
        "{\"level\":\"warn\",\"event\":\"session_load\",\"status\":\"rejected\",\"reason\":\"scroll_negative\",\"fallback\":\"scroll_top\"}"
    | RejectColor() =>
        "{\"level\":\"warn\",\"event\":\"session_load\",\"status\":\"rejected\",\"reason\":\"color_out_of_range\",\"fallback\":\"default_color\"}"
    | RejectSlider() =>
        "{\"level\":\"warn\",\"event\":\"session_load\",\"status\":\"rejected\",\"reason\":\"slider_out_of_range\",\"fallback\":\"slider_default\"}"
    | RejectUnknownLine() =>
        "{\"level\":\"warn\",\"event\":\"session_load\",\"status\":\"rejected\",\"reason\":\"unknown_line\",\"fallback\":\"ignore_line\"}"
    | RejectTooManyLines() =>
        "{\"level\":\"warn\",\"event\":\"session_load\",\"status\":\"rejected\",\"reason\":\"too_many_lines\",\"fallback\":\"ignore_rest\"}"
    | RejectBrushNotInGroup() =>
        "{\"level\":\"warn\",\"event\":\"session_restore\",\"status\":\"rejected\",\"reason\":\"brush_not_in_group\",\"fallback\":\"startup_brush\"}"

fun log_rejects{m:nat} .<m>. (logio: !LOG_IO | rs: list_vt(SessionReject, m)): void =
    case+ rs of
    | ~list_vt_cons(r, rest) => (log_error(logio | reject_line(r)); log_rejects(logio | rest))
    | ~list_vt_nil() => ()

// --- Yorumlayici ---
implement perform{k}(fsio, logio | n) =
    case+ n of
    | ~NeedSessionRead() => AnswerSessionRead(session_read(fsio, logio | ))
    | ~NeedSessionWrite(t) => AnswerSessionWrite(session_write(fsio, logio | t))
    | ~NeedLogRejects(rs) => (log_rejects(logio | rs); AnswerLogged())
