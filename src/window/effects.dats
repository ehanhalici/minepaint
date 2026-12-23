// src/window/effects.dats
// Oturum yorumlayicisi (G22): cekirdegin (ui) ihtiyacini dosya sistemi ve gunluk kanitlariyla yerine getirir ve
// tipli DUZ yanitlar verir (effect/need.sats Reply). Dosyanin yeri isletim sistemi arka ucundadir (sys/fs_io.sats).
// Tamponlar cagiranindir (SessionBufs: tek satir tamponu, iki 512 baytlik yol tamponu, satir retleri tamponu) ve
// baslangicta bir kez ayrilir: okuma ve yazma satir/istek basina tahsis yapmaz (scripts/check_tailcall.py T006 bunu cagri cizgesinde kanitlar).
// Okuma: satirlar tek tampona birer birer okunur ve her biri hemen cekirdege verilir (ui/session.dats
// session_load_line); en cok 4096 satir (tavanda hala satir varsa LoadTruncated); dosya yoksa (ilk calisma) ret
// degildir. fgets false dondugunde dosya sonu ile okuma hatasi ayrilir (file_read_stop): hata LoadFailed'dir, cekirdek
// uygulanmis satirlari geri alir, satir retleri loglanmaz, tek satir loglanir; cikistaki kayit bastirilir (SavePolicy).
// Yazma: once butun satirlar tampona bicimlenip sigdigi denetlenir (dosyaya dokunmadan; tasma SaveFormatOverflow),
// sonra atomik kalicilik: gecici dosya + satir satir yazma + diske indirip kapatma + yerine koyma; herhangi bir
// adim basarisizsa iyi dosyanin uzerine yazilmaz, gecici dosya silinir ve neden tek satir olarak kaydedilir.
// Ret ve basarisizlik satirlarinin metni yalniz buradadir: window.dats ve xi2.dats ile ayni JSON bicimi
// (`{"level":..,"event":..,"status":..,"reason":..,"fallback":..}`; ret warn, kayit basarisizligi error).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/buf.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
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

// --- Okuma ---
fn stop_end{l:agz}(fsio: !FS_IO | f: !FileP(l, cf_session, fm_read)):<!exn,!ref,!wrt> LoadEnd =
    case+ file_read_stop(fsio | f) of
    | ReadStopEof() => LoadComplete()
    | ReadStopError() => LoadFailed()

// Satirlar tek tampona birer birer okunur ve cekirdege verilir; n: satir retleri (n <= i). Olcu tavan - i. Tavanda bir
// satir daha okunabiliyorsa dosya bitmemistir: fazlasi okunmaz (LoadTruncated; bakis ayni tampona okunur).
fun read_lines{l:agz}{i,n:nat | n <= i; i <= session_read_max} .<session_read_max-i>. (
    fsio: !FS_IO | f: !FileP(l, cf_session, fm_read),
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

fn read_file(
    fsio: !FS_IO | f: File(cf_session, fm_read),
    b: &SessionBufs,
    u: &UiState
):<!exn,!ref,!wrt> @(LoadReply, [m:nat | m <= session_read_max] int(m)) = let
    val @(fin, m) = read_lines(fsio | f, 0, 0, b, u)
    // Okuma akisinin kapanisi sonucu degistirmez (sonuc kapanistan ONCE kesinlesti); CloseFate cekirdege gider.
    val closed = file_close_ok(fsio | f)
in
    @(@{fin = fin, close = (if closed then CloseOk() else CloseFailed()): CloseFate}, m)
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

// Yol yoksa (ayar dizini bilinmiyor ya da yol sigmadi) okuma yapilmaz. Dosya acilamazsa (yok: ilk calisma) varsayilanlar
// kalir; bu bir ret degildir.
fn session_read(
    fsio: !FS_IO | b: &SessionBufs,
    u: &UiState
):<!exn,!ref,!wrt> @(LoadReply, [m:nat | m <= session_read_max] int(m)) = let
    var f: File(cf_session, fm_read)?
    val fate = config_open(fsio | b.path, 512, ConfigSession(), FileRead(), f)
in
    case+ fate of
    | OpenOk() => let
            prval () = opt_unsome(f)
        in
            read_file(fsio | f, b, u)
        end
    | OpenNoPath() => let
            prval () = opt_unnone(f)
        in
            @(@{fin = LoadNoPath(), close = CloseNone()}, 0)
        end
    | OpenFailed() => let
            prval () = opt_unnone(f)
        in
            @(@{fin = LoadAbsent(), close = CloseNone()}, 0)
        end
end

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
// bicimlenir ve yazilir; ilk yazma hatasinda durur.
fun put_lines{l:agz}{i:nat | i <= session_write_lines} .<session_write_lines-i>. (
    fsio: !FS_IO | f: !FileP(l, cf_session_tmp, fm_create),
    i: int(i),
    b: &SessionBufs,
    u: &UiState
):<!exn,!ref,!wrt> SaveFate =
    if i >= 27 then (* session_write_lines (effect/need.sats) *)
        SaveOk()
    else if not(fmt_line(b, i, u)) then
        SaveFormatOverflow()
    else if file_put(fsio | f, b.line) then
        put_lines(fsio | f, i + 1, b, u)
    else
        SaveWriteFailed()

fn save_is_ok(fate: SaveFate):<> bool =
    case+ fate of
    | SaveOk() => true
    | SaveNoPath() => false
    | SaveFormatOverflow() => false
    | SaveOpenFailed() => false
    | SaveWriteFailed() => false
    | SaveSyncFailed() => false
    | SaveRenameFailed() => false

// Gecici dosya hic olusmadiysa (acma basarisiz) ya da silinemediyse TmpKept (effect/need.sats TmpFate).
fn discard_tmp(fsio: !FS_IO | b: &SessionBufs):<!exn,!ref,!wrt> TmpFate =
    if config_remove(fsio | b.tmp, 512, ConfigSessionTmp()) then
        TmpRemoved()
    else
        TmpKept()

fn save_failed(fsio: !FS_IO | b: &SessionBufs, fate: SaveFate):<!exn,!ref,!wrt> @(SaveFate, TmpFate) =
    @(fate, discard_tmp(fsio | b))

// Yerine koyma, dosyanin diske indigi ve kapandigi kaniti ister (sys/fs_io.sats COMMITTED): aksi halde onceki iyi dosya
// yerinde kalir.
fn commit_tmp(
    fsio: !FS_IO | f: File(cf_session_tmp, fm_create),
    b: &SessionBufs
):<!exn,!ref,!wrt> @(SaveFate, TmpFate) = let
    val (pf | fate) = file_commit(fsio | f)
in
    case+ fate of
    | CommitOk() => let
            prval Some_v(done) = pf
        in
            if config_replace(fsio, done | b.tmp, 512, b.path, 512) then
                @(SaveOk(), TmpUntouched())
            else
                save_failed(fsio | b, SaveRenameFailed())
        end
    | CommitSyncFailed() => let
            prval None_v() = pf
        in
            save_failed(fsio | b, SaveSyncFailed())
        end
    | CommitCloseFailed() => let
            prval None_v() = pf
        in
            save_failed(fsio | b, SaveWriteFailed())
        end
end

// Yazma hatasindan sonra kapanisin sonucu bilgi tasimaz: dosya zaten atilacaktir.
fn write_tmp(
    fsio: !FS_IO | f: File(cf_session_tmp, fm_create),
    b: &SessionBufs,
    u: &UiState
):<!exn,!ref,!wrt> @(SaveFate, TmpFate) = let
    val fate = put_lines(fsio | f, 0, b, u)
in
    if save_is_ok(fate) then
        commit_tmp(fsio | f, b)
    else let
        val () = if file_close_ok(fsio | f) then () else ()
    in
        save_failed(fsio | b, fate)
    end
end

fn save_atomically(
    fsio: !FS_IO | b: &SessionBufs,
    u: &UiState
):<!exn,!ref,!wrt> @(SaveFate, TmpFate) = let
    var f: File(cf_session_tmp, fm_create)?
    val fate = config_open(fsio | b.tmp, 512, ConfigSessionTmp(), FileCreate(), f)
in
    case+ fate of
    | OpenOk() => let
            prval () = opt_unsome(f)
        in
            write_tmp(fsio | f, b, u)
        end
    | OpenNoPath() => let
            prval () = opt_unnone(f)
        in
            @(SaveNoPath(), TmpUntouched())
        end
    | OpenFailed() => let
            prval () = opt_unnone(f)
        in
            save_failed(fsio | b, SaveOpenFailed())
        end
end

// Bicimleme tasmasi dosyaya dokunmadan basarisizliktir (kirpilmis oturum yazilmaz).
fn save_lines(fsio: !FS_IO | b: &SessionBufs, u: &UiState):<!exn,!ref,!wrt> SaveReply =
    if not(all_fit(0, b, u)) then
        @{fate = SaveFormatOverflow(), dirs = DirsNotCreated(), tmp = TmpUntouched()}
    else let
        val made = config_dirs(fsio | b.path, 512)
        val @(fate, tmp) = save_atomically(fsio | b, u)
    in
        @{fate = fate, dirs = (if made then DirsReady() else DirsNotCreated()): DirFate, tmp = tmp}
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
