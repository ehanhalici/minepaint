// src/window/effects.dats
// Oturum yorumlayicisi (G22): cekirdegin (ui) ihtiyacini dosya sistemi ve gunluk kanitlariyla yerine getirir ve
// tipli DUZ yanitlar verir (effect/need.sats Reply). Oturum dosyasi: ~/.config/minepaint/session.conf.
// Tamponlar cagiranindir (SessionBufs: tek satir tamponu, iki 512 baytlik yol tamponu, satir retleri tamponu) ve
// baslangicta bir kez ayrilir: okuma ve yazma satir/istek basina tahsis yapmaz (scripts/check_tailcall.py T006 bunu cagri cizgesinde kanitlar).
// Okuma: satirlar tek tampona birer birer okunur ve her biri hemen cekirdege verilir (ui/session.dats
// session_load_line); en cok 4096 satir (tavanda hala satir varsa LoadTruncated); dosya yoksa (ilk calisma) ret
// degildir. fgets false dondugunde dosya sonu ile okuma hatasi ayrilir (file_read_stop): hata LoadFailed'dir, cekirdek
// uygulanmis satirlari geri alir, satir retleri loglanmaz, tek satir loglanir; cikistaki kayit bastirilir (SavePolicy).
// Yazma: once butun satirlar tampona bicimlenip sigdigi denetlenir (dosyaya dokunmadan; tasma SaveFormatOverflow),
// sonra atomik kalicilik: gecici dosya + satir satir fputs + fflush + fsync + denetimli fclose + rename; herhangi bir
// adim basarisizsa iyi dosyanin uzerine yazilmaz, gecici dosya silinir ve neden tek satir olarak kaydedilir.
// Ret ve basarisizlik satirlarinin metni yalniz buradadir: window.dats ve xi2.dats ile ayni JSON bicimi
// (`{"level":..,"event":..,"status":..,"reason":..,"fallback":..}`; ret warn, kayit basarisizligi error).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/bounded_int.hats"
staload "sys/buf.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "sys/ret.sats"
staload "sys/text_io.sats"
staload "effect/need.sats"
staload "canvas/canvas.sats"
staload "ui/ui.sats"
staload "ui/session.sats"
staload "window/effects.sats"

implement session_bufs_new() =
    @{line = text_new(256), path = text_new(512), tmp = text_new(512), rejects = reject_buf_new()}

implement session_bufs_free(b) = let
    val () = text_free(b.line)
    val () = text_free(b.path)
    val () = text_free(b.tmp)
in
    reject_buf_free(b.rejects)
end

// --- Yol ---
// HOME tanimli ve bos degil mi (saf siniflayici; M009: kanit tutan islev yalniz yorumlar).
fn home_is_set(s: string):<> bool = airlock_cstr_len(s) > 0

// HOME + suffix yolunu tampona yazar; HOME bossa ya da yol kapasiteye sigmazsa false (yol kullanilmaz).
fn build_session_path{n:pos}(
    fsio: !FS_IO | buf: !Text(n),
    cap: int(n),
    suffix: string
):<!exn,!ref,!wrt> bool = let
    val home_str = getenv_or_empty(fsio | "HOME")
in
    if home_is_set(home_str) then let
        val r = mp_format_path(buf, cap, home_str, suffix)
    in
        ret_fits(r, cap)
    end else
        false
end

// Dizin kipi 0755 (sekizli) = 493. Dizin zaten varsa mkdir EEXIST ile basarisiz olur: sonuc DirFate'e tasinir,
// karar gecici dosyanin fopen'idir (effect/need.sats DirFate).
fn ensure_dir(fsio: !FS_IO | buf: !Text(512), suffix: string):<!exn,!ref,!wrt> bool =
    if build_session_path(fsio | buf, 512, suffix) then
        ret_zero(mkdir(fsio | buf, 493u))
    else
        false

fn ensure_dirs(fsio: !FS_IO | buf: !Text(512)):<!exn,!ref,!wrt> DirFate = let
    val a = ensure_dir(fsio | buf, "/.config")
    val b = ensure_dir(fsio | buf, "/.config/minepaint")
in
    if ret_both(a, b) then
        DirsReady()
    else
        DirsNotCreated()
end

// --- Okuma ---
fn stop_end{l:agz}(fsio: !FS_IO | f: !FileP(l)):<!exn,!ref,!wrt> LoadEnd =
    case+ file_read_stop(fsio | f) of
    | ReadStopEof() => LoadComplete()
    | ReadStopError() => LoadFailed()

// Satirlar tek tampona birer birer okunur ve cekirdege verilir; n: satir retleri (n <= i). Olcu tavan - i. Tavanda bir
// satir daha okunabiliyorsa dosya bitmemistir: fazlasi okunmaz (LoadTruncated; bakis ayni tampona okunur).
fun read_lines{l:agz}{i,n:nat | n <= i; i <= session_read_max} .<session_read_max-i>. (
    fsio: !FS_IO | f: !FileP(l),
    i: int(i),
    n: int(n),
    b: &SessionBufs,
    u: &UiState
):<!exn,!ref,!wrt> @(LoadEnd, [m:nat | m <= session_read_max] int(m)) =
    if i >= 4096 then (
        if fgets(fsio | b.line, 256, f) then
            @(LoadTruncated(), n)
        else
            @(stop_end(fsio | f), n)
    ) else if fgets(fsio | b.line, 256, f) then
        read_lines(
            fsio | f,
            i + 1,
            session_load_line(@{kind = 2, body = i}, b.line, n, b.rejects, u),
            b,
            u
        )
    else
        @(stop_end(fsio | f), n)

// Dosya acilamazsa (yok: ilk calisma) varsayilanlar kalir; bu bir ret degildir.
fn read_open(
    fsio: !FS_IO | b: &SessionBufs,
    u: &UiState
):<!exn,!ref,!wrt> @(LoadReply, [m:nat | m <= session_read_max] int(m)) = let
    val f = file_open(fsio | b.path, "r")
in
    if file_is_open(f) then let
        val @(fin, m) = read_lines(fsio | f, 0, 0, b, u)
        // Okuma akisinin kapanisi sonucu degistirmez (sonuc fclose'dan ONCE kesinlesti); CloseFate cekirdege gider.
        val closed = file_close_ok(fsio | f)
    in
        @(@{fin = fin, close = (if closed then CloseOk() else CloseFailed()): CloseFate}, m)
    end else let
        val () = file_unopened(f)
    in
        @(@{fin = LoadAbsent(), close = CloseNone()}, 0)
    end
end

// Okuma hatasi G/C basarisizligidir (ret degil): kabukta tek satir olarak kaydedilir.
fn report_read(logio: !LOG_IO | e: LoadEnd):<!exn,!ref,!wrt> void =
    case+ e of
    | LoadFailed() => log_error(
            logio |
            "{\"level\":\"error\",\"event\":\"session_load\",\"status\":\"failed\",\"reason\":\"read_failed\",\"fallback\":\"keep_previous_file\"}"
        )
    | LoadNoPath() => ()
    | LoadAbsent() => ()
    | LoadComplete() => ()
    | LoadTruncated() => ()

fn session_read(
    fsio: !FS_IO | b: &SessionBufs,
    u: &UiState
):<!exn,!ref,!wrt> @(LoadReply, [m:nat | m <= session_read_max] int(m)) =
    // Yol kurulamadiysa (HOME bos ya da yol sigmadi) okuma yapilmaz.
    if build_session_path(fsio | b.path, 512, "/.config/minepaint/session.conf") then
        read_open(fsio | b, u)
    else
        @(@{fin = LoadNoPath(), close = CloseNone()}, 0)

// --- Yazma ---
fn fmt_line{i:nat | i < session_write_lines}(b: &SessionBufs, i: int(i), u: &UiState):<!wrt> bool =
    session_format_line(i, b.line, u)

// Dosyaya dokunmadan once: her satir tampona sigiyor mu (bicimleme deterministiktir; yazarken ayni sonuc).
fun all_fit{i:nat | i <= session_write_lines} .<session_write_lines-i>. (
    i: int(i),
    b: &SessionBufs,
    u: &UiState
):<!wrt> bool =
    if i >= 27 then (* session_write_lines (effect/need.sats) *)
        true
    else if fmt_line(b, i, u) then
        all_fit(i + 1, b, u)
    else
        false

// Ust duzey (ic ice degil): dogrusal !File parametresi ic ice fonksiyonda C koduna dogru uretilmez. Satir i tampona
// bicimlenir ve yazilir; ilk fputs hatasinda durur.
fun put_lines{l:agz}{i:nat | i <= session_write_lines} .<session_write_lines-i>. (
    fsio: !FS_IO | f: !FileP(l),
    i: int(i),
    b: &SessionBufs,
    u: &UiState
):<!exn,!ref,!wrt> SaveFate =
    if i >= 27 then (* session_write_lines (effect/need.sats) *)
        SaveOk()
    else if not(fmt_line(b, i, u)) then
        SaveFormatOverflow()
    else if ret_nonneg(fputs(fsio | b.line, f)) then
        put_lines(fsio | f, i + 1, b, u)
    else
        SaveWriteFailed()

fn sync_to_disk{l:agz}(fsio: !FS_IO | f: !FileP(l)):<!exn,!ref,!wrt> bool =
    if ret_zero(fflush(fsio | f)) then
        ret_zero(fsync(fsio | fileno(fsio | f)))
    else
        false

fn save_is_ok(fate: SaveFate):<> bool =
    case+ fate of
    | SaveOk() => true
    | SaveNoPath() => false
    | SaveFormatOverflow() => false
    | SaveOpenFailed() => false
    | SaveWriteFailed() => false
    | SaveSyncFailed() => false
    | SaveRenameFailed() => false

fn write_and_sync{l:agz}(
    fsio: !FS_IO | f: !FileP(l),
    b: &SessionBufs,
    u: &UiState
):<!exn,!ref,!wrt> SaveFate = let
    val fate = put_lines(fsio | f, 0, b, u)
in
    if not(save_is_ok(fate)) then
        fate
    else if not(sync_to_disk(fsio | f)) then
        SaveSyncFailed()
    else
        SaveOk()
end

// fclose hatasi (tampon bosaltilamadi) basarili yazimi da yazma hatasina cevirir; onceki hata korunur.
fn close_failed(fate: SaveFate):<> SaveFate =
    if save_is_ok(fate) then
        SaveWriteFailed()
    else
        fate

fn write_tmp(fsio: !FS_IO | b: &SessionBufs, u: &UiState):<!exn,!ref,!wrt> SaveFate = let
    val f = file_open(fsio | b.tmp, "w")
in
    if file_is_open(f) then let
        val fate = write_and_sync(fsio | f, b, u)
    in
        if file_close_ok(fsio | f) then
            fate
        else
            close_failed(fate)
    end else let
        val () = file_unopened(f)
    in
        SaveOpenFailed()
    end
end

// Gecici dosya hic olusmadiysa (open basarisiz) ya da silinemediyse TmpKept (effect/need.sats TmpFate).
fn discard_tmp(fsio: !FS_IO | b: &SessionBufs):<!exn,!ref,!wrt> TmpFate =
    if file_remove(fsio | b.tmp) then
        TmpRemoved()
    else
        TmpKept()

// Yalniz gecici dosya tam yazilip diske indiyse rename edilir; aksi halde onceki iyi dosya yerinde kalir.
fn save_atomically(
    fsio: !FS_IO | b: &SessionBufs,
    u: &UiState
):<!exn,!ref,!wrt> @(SaveFate, TmpFate) = let
    val written = write_tmp(fsio | b, u)
    val fate =
        if not(save_is_ok(written)) then
            written
        else if ret_zero(rename(fsio | b.tmp, b.path)) then
            SaveOk()
        else
            SaveRenameFailed()
in
    if save_is_ok(fate) then
        @(fate, TmpUntouched())
    else
        @(fate, discard_tmp(fsio | b))
end

// Bicimleme tasmasi dosyaya dokunmadan basarisizliktir (kirpilmis oturum yazilmaz). Dizin tamponu yol tamponudur
// (ensure_dirs onu kullanir, ardindan oturum yolu yeniden kurulur).
fn save_lines(fsio: !FS_IO | b: &SessionBufs, u: &UiState):<!exn,!ref,!wrt> SaveReply =
    if not(all_fit(0, b, u)) then
        @{fate = SaveFormatOverflow(), dirs = DirsNotCreated(), tmp = TmpUntouched()}
    else let
        val dirs = ensure_dirs(fsio | b.path)
        val ok_path = build_session_path(fsio | b.path, 512, "/.config/minepaint/session.conf")
        val ok_tmp = build_session_path(fsio | b.tmp, 512, "/.config/minepaint/session.conf.tmp")
    in
        if ret_both(ok_path, ok_tmp) then let
            val @(fate, tmp) = save_atomically(fsio | b, u)
        in
            @{fate = fate, dirs = dirs, tmp = tmp}
        end else
            @{fate = SaveNoPath(), dirs = dirs, tmp = TmpUntouched()}
    end

fn report_save(logio: !LOG_IO | fate: SaveFate):<!exn,!ref,!wrt> void =
    case+ fate of
    | SaveOk() => ()
    | SaveNoPath() => log_error(
            logio |
            "{\"level\":\"error\",\"event\":\"session_save\",\"status\":\"failed\",\"reason\":\"no_session_path\",\"fallback\":\"session_not_saved\"}"
        )
    | SaveFormatOverflow() => log_error(
            logio |
            "{\"level\":\"error\",\"event\":\"session_save\",\"status\":\"failed\",\"reason\":\"format_overflow\",\"fallback\":\"keep_previous_file\"}"
        )
    | SaveOpenFailed() => log_error(
            logio |
            "{\"level\":\"error\",\"event\":\"session_save\",\"status\":\"failed\",\"reason\":\"open_tmp_failed\",\"fallback\":\"keep_previous_file\"}"
        )
    | SaveWriteFailed() => log_error(
            logio |
            "{\"level\":\"error\",\"event\":\"session_save\",\"status\":\"failed\",\"reason\":\"write_failed\",\"fallback\":\"keep_previous_file\"}"
        )
    | SaveSyncFailed() => log_error(
            logio |
            "{\"level\":\"error\",\"event\":\"session_save\",\"status\":\"failed\",\"reason\":\"sync_failed\",\"fallback\":\"keep_previous_file\"}"
        )
    | SaveRenameFailed() => log_error(
            logio |
            "{\"level\":\"error\",\"event\":\"session_save\",\"status\":\"failed\",\"reason\":\"rename_failed\",\"fallback\":\"keep_previous_file\"}"
        )

implement session_save(fsio, logio | b, u) = let
    val rep = save_lines(fsio | b, u)
    val () = report_save(logio | rep.fate)
in
    session_save_done(@{kind = 1, body = rep})
end

// Bastirilan kayit (window/events.dats save_session SavePolicy kararindan): dosyaya dokunulmaz, neden tek satir.
implement report_save_suppressed(logio | p) =
    case+ p of
    | SaveAllowed() => ()
    | SaveSuppressedLoadFailed() => log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"session_save\",\"status\":\"rejected\",\"reason\":\"load_failed_earlier\",\"fallback\":\"keep_previous_file\"}"
        )
    | SaveSuppressedLoadTruncated() => log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"session_save\",\"status\":\"rejected\",\"reason\":\"load_truncated_earlier\",\"fallback\":\"keep_previous_file\"}"
        )

// --- Retlerin kaydi ---
fn reject_line(r: SessionReject):<> string =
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
        "{\"level\":\"warn\",\"event\":\"session_load\",\"status\":\"rejected\",\"reason\":\"scroll_out_of_range\",\"fallback\":\"scroll_top\"}"
    | RejectColor() =>
        "{\"level\":\"warn\",\"event\":\"session_load\",\"status\":\"rejected\",\"reason\":\"color_out_of_range\",\"fallback\":\"default_color\"}"
    | RejectSlider() =>
        "{\"level\":\"warn\",\"event\":\"session_load\",\"status\":\"rejected\",\"reason\":\"slider_out_of_range\",\"fallback\":\"slider_default\"}"
    | RejectDock() =>
        "{\"level\":\"warn\",\"event\":\"session_load\",\"status\":\"rejected\",\"reason\":\"dock_side_out_of_range\",\"fallback\":\"dock_right\"}"
    | RejectBackground() =>
        "{\"level\":\"warn\",\"event\":\"session_load\",\"status\":\"rejected\",\"reason\":\"background_out_of_range\",\"fallback\":\"default_background\"}"
    | RejectUnknownLine() =>
        "{\"level\":\"warn\",\"event\":\"session_load\",\"status\":\"rejected\",\"reason\":\"unknown_line\",\"fallback\":\"ignore_line\"}"
    | RejectTooManyLines() =>
        "{\"level\":\"warn\",\"event\":\"session_load\",\"status\":\"rejected\",\"reason\":\"too_many_lines\",\"fallback\":\"ignore_rest\"}"
    | RejectBrushNotInGroup() =>
        "{\"level\":\"warn\",\"event\":\"session_restore\",\"status\":\"rejected\",\"reason\":\"brush_not_in_group\",\"fallback\":\"startup_brush\"}"

// Satir retleri tamponundaki k..m-1 retleri dosya sirasiyla loglanir. Olcu m - k.
fun log_line_rejects{k,m:nat | k <= m; m <= session_read_max} .<m-k>. (
    logio: !LOG_IO | rb: !RejectBuf,
    k: int(k),
    m: int(m)
):<!exn,!ref,!wrt> void =
    if k < m then (
        log_error(logio | reject_line(reject_buf_get(rb, k)));
        log_line_rejects(logio | rb, k + 1, m)
    ) else
        ()

// Okuma -> (hata satiri) -> cekirdek bitisi -> retler (sira: yol yok | satir retleri, tavan, geri yukleme).
implement session_load(fsio, logio | b, canvas_ptr, ca, u) = let
    val @(rep, m) = session_read(fsio | b, u)
    val () = report_read(logio | rep.fin)
    val out = session_load_finish(@{kind = 0, body = rep}, canvas_ptr, ca, u)
    val () =
        if out.no_path then
            log_error(logio | reject_line(RejectNoPath()))
        else
            ()
    val () =
        if out.line_rejects then
            log_line_rejects(logio | b.rejects, 0, m)
        else
            ()
    val () =
        if out.too_many then
            log_error(logio | reject_line(RejectTooManyLines()))
        else
            ()
    val () =
        if out.brush_not_in_group then
            log_error(logio | reject_line(RejectBrushNotInGroup()))
        else
            ()
in
    out.policy
end
