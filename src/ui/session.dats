// src/ui/session.dats
// Oturum dosyasi (~/.config/minepaint/session.conf): satir tabanli okuma/yazma.
// Okuma: her satir bir kez ayristirilir (G14); gecersiz deger sessizce kirpilmaz, satir reddedilir, varsayilan
// korunur ve tek satirlik `event=... status=rejected reason=... fallback=...` kaydi yazilir.
// Yazma: atomik kalicilik: gecici dosya + fflush + fsync + rename; herhangi bir adim basarisizsa iyi dosyanin
// uzerine yazilmaz ve neden kaydedilir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"

staload "sys/libc.sats"
staload "sys/text_io.sats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "ui/state.dats"
staload "ui/slider_id.sats"
staload "ui/sidebar_state.sats"
staload "brushes/brush_group.sats"
staload "ui/palette.dats"

macdef MODE_0755 = $extval(uint, "0755")

fn f2d(v: float): double = g0float2float_float_double(v)

// --- Kayit ---
// Ret/basarisizlik satiri: LOG_IO kaniti ile log_error uzerinden stderr'e tek satir yazilir.
extern fun session_log(logio: !LOG_IO | msg: string): void = "ext#session_log"

implement session_log(logio | msg) = log_error(logio | msg)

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

fn ensure_dir(fsio: !FS_IO | buf: !Text(512), suffix: string): void =
    if build_session_path(fsio | buf, 512, suffix) then let
        (* seen: dizin varsa EEXIST beklenir; gercek hata sonraki fopen'da SaveOpenFailed olarak kaydedilir *)
        val _ = mkdir(fsio | buf, MODE_0755)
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

// --- Okuma: satir ayristiricilari ---
// Her parse_* satir kendi anahtarini tasiyorsa true doner (uygulandi ya da reddedildi), degilse false.
fn unit_range(v: float): bool = g0float_gte(v, 0.0f) && g0float_lte(v, 1.0f)

fn unit_rgb(r: float, g: float, b: float): bool = unit_range(r) && unit_range(g) && unit_range(b)

fn apply_swatch(logio: !LOG_IO | idx: int, r: float, g: float, b: float): void = let
    val @(ok, i) = ix_try(idx, 12)
in
    if not(ok) then
        session_log(logio | "minepaint: event=session_load status=rejected reason=swatch_index_out_of_range fallback=default_swatch")
    else if not(unit_rgb(r, g, b)) then
        session_log(logio | "minepaint: event=session_load status=rejected reason=swatch_color_out_of_range fallback=default_swatch")
    else let
        val () = pal_set(i, 0, r)
        val () = pal_set(i, 1, g)
    in
        pal_set(i, 2, b)
    end
end

fn parse_swatch(logio: !LOG_IO | line: !Text(256)): bool = let
    var idx: int = 0
    var a: float = 0.0f
    var b: float = 0.0f
    var c: float = 0.0f
    val n = sscanf_ifff(line, "swatch %d %f %f %f", idx, a, b, c)
in
    if n = 4 then (apply_swatch(logio | idx, a, b, c); true) else false
end

fn parse_active_swatch(logio: !LOG_IO | line: !Text(256)): bool = let
    var idx: int = 0
    val n = sscanf_i(line, "active_swatch %d", idx)
in
    if n != 1 then
        false
    else let
        val @(ok, sel) = selection_of_code(idx, 12)
        val u = ui_get()
        val () =
            if ok then
                u->active_swatch := sel
            else
                session_log(logio | "minepaint: event=session_load status=rejected reason=active_swatch_out_of_range fallback=no_active_swatch")
    in
        true
    end
end

fn parse_group(logio: !LOG_IO | line: !Text(256)): bool = let
    var idx: int = 0
    val n = sscanf_i(line, "group %d", idx)
in
    if n != 1 then
        false
    else let
        val @(ok, g) = brush_group_try(idx)
        val u = ui_get()
        val () =
            if ok then
                u->active_group := g
            else
                session_log(logio | "minepaint: event=session_load status=rejected reason=group_out_of_range fallback=group_classic")
    in
        true
    end
end

// Firca indeksinin ust siniri (katalogdaki sayi) gruba baglidir; o denetim geri yuklemede yapilir
// (sidebar_state.dats apply_saved_brush).
fn parse_brush(logio: !LOG_IO | line: !Text(256)): bool = let
    var idx: int = 0
    val n = sscanf_i(line, "brush %d", idx)
in
    if n != 1 then
        false
    else let
        val @(ok, sel) = selection_of_code(idx, 2147483647)
        val u = ui_get()
        val () =
            if ok then
                u->active_brush := sel
            else
                session_log(logio | "minepaint: event=session_load status=rejected reason=brush_index_negative fallback=startup_brush")
    in
        true
    end
end

fn parse_scroll(logio: !LOG_IO | line: !Text(256)): bool = let
    var idx: int = 0
    val n = sscanf_i(line, "scroll %d", idx)
in
    if n != 1 then
        false
    else let
        val @(ok, k) = nat_try(idx)
        val u = ui_get()
        val () =
            if ok then
                u->brush_scroll := k
            else
                session_log(logio | "minepaint: event=session_load status=rejected reason=scroll_negative fallback=scroll_top")
    in
        true
    end
end

fn apply_color(logio: !LOG_IO | r: float, g: float, b: float): void =
    if unit_rgb(r, g, b) then let
        val u = ui_get()
        val () = u->cur_r := r
        val () = u->cur_g := g
    in
        u->cur_b := b
    end else
        session_log(logio | "minepaint: event=session_load status=rejected reason=color_out_of_range fallback=default_color")

fn parse_color(logio: !LOG_IO | line: !Text(256)): bool = let
    var a: float = 0.0f
    var b: float = 0.0f
    var c: float = 0.0f
    val n = sscanf_fff(line, "color %f %f %f", a, b, c)
in
    if n = 3 then (apply_color(logio | a, b, c); true) else false
end

// Kaydirici anahtarlari: okuma ve yazma bicimleri ayni adlari kullanir.
fn slider_scan_fmt(i: SliderId): string =
    case+ i of
    | SliderSize() => "size %f"
    | SliderOpaque() => "opaque %f"
    | SliderSharp() => "sharp %f"
    | SliderGrain() => "grain %f"
    | SliderPigment() => "pigment %f"
    | SliderSmooth() => "smooth %f"
    | SliderPressure() => "pressure %f"
    | SliderTwist() => "twist %f"

fn slider_print_fmt(i: SliderId): string =
    case+ i of
    | SliderSize() => "size %.6f\n"
    | SliderOpaque() => "opaque %.6f\n"
    | SliderSharp() => "sharp %.6f\n"
    | SliderGrain() => "grain %.6f\n"
    | SliderPigment() => "pigment %.6f\n"
    | SliderSmooth() => "smooth %.6f\n"
    | SliderPressure() => "pressure %.6f\n"
    | SliderTwist() => "twist %.6f\n"

fn apply_slider(logio: !LOG_IO | id: SliderId, v: float): void =
    if slider_accepts(id, v) then
        slider_set_val(id, v)
    else
        session_log(logio | "minepaint: event=session_load status=rejected reason=slider_out_of_range fallback=slider_default")

fun parse_slider_from{i:nat | i <= 8} .<8-i>. (logio: !LOG_IO | line: !Text(256), i: int(i)): bool =
    if i >= 8 then
        false
    else let
        val id = slider_id_at(i)
        var a: float = 0.0f
    in
        if sscanf_f(line, slider_scan_fmt(id), a) = 1 then
            (apply_slider(logio | id, a); true)
        else
            parse_slider_from(logio | line, i + 1)
    end

fn apply_line(logio: !LOG_IO | line: !Text(256)): void =
    if parse_swatch(logio | line) then
        ()
    else if parse_active_swatch(logio | line) then
        ()
    else if parse_group(logio | line) then
        ()
    else if parse_brush(logio | line) then
        ()
    else if parse_scroll(logio | line) then
        ()
    else if parse_color(logio | line) then
        ()
    else if parse_slider_from(logio | line, 0) then
        ()
    else
        session_log(logio | "minepaint: event=session_load status=rejected reason=unknown_line fallback=ignore_line")

// --- Okuma: dosya ---
// Oturum dosyasi ~25 satirdir; tavan, bozuk/dev bir dosyanin acilisi kilitlemesini onler. Olcu m - i.
// Donus: true = dosya sonuna ulasildi; false = tavanda hala satir vardi (fazlasi okunmadi).
fun read_lines{m:nat}{i:nat | i <= m} .<m-i>. (
    fsio: !FS_IO, logio: !LOG_IO | f: !File,
    i: int(i),
    max: int(m),
    p_line: !Text(256)
): bool =
    if i >= max then
        not(fgets(fsio | p_line, 256, f))
    else if fgets(fsio | p_line, 256, f) then let
        val () = apply_line(logio | p_line)
    in
        read_lines(fsio, logio | f, i + 1, max, p_line)
    end else
        true

// Acik dosyayi okur ve kapatir.
fn load_session_file(fsio: !FS_IO, logio: !LOG_IO | f: File): void = let
    val line_buf = text_new(256)
    val complete = read_lines(fsio, logio | f, 0, 4096, line_buf)
    val () = file_close(fsio | f)
    val () = text_free(line_buf)
in
    if complete then
        ()
    else
        session_log(logio | "minepaint: event=session_load status=rejected reason=too_many_lines fallback=ignore_rest")
end

// Dosya yoksa (ilk calisma) false: varsayilanlar kalir; bu bir ret degildir, kayit yazilmaz.
fn open_and_load(fsio: !FS_IO, logio: !LOG_IO | path_buf: !Text(512)): bool =
    case+ file_open(fsio | path_buf, "r") of
    | ~None_vt() => false
    | ~Some_vt(f) => (load_session_file(fsio, logio | f); true)

// true: oturum dosyasi okundu (gecerli satirlar uygulandi), false: varsayilanlar degismedi.
extern fun session_load(fsio: !FS_IO, logio: !LOG_IO | ): bool = "ext#session_load"

implement session_load(fsio, logio | ) = let
    val path_buf = text_new(512)
    val ok = build_session_path(fsio | path_buf, 512, "/.config/minepaint/session.conf")
    val loaded =
        if ok then
            open_and_load(fsio, logio | path_buf)
        else
            (session_log(logio | "minepaint: event=session_load status=rejected reason=no_session_path fallback=defaults"); false)
    val () = text_free(path_buf)
in
    loaded
end

// --- Yazma ---
datatype SaveFate =
    | SaveOk
    | SaveNoPath
    | SaveOpenFailed
    | SaveWriteFailed
    | SaveSyncFailed
    | SaveRenameFailed

// Bicimlenen satir tampona tam sigdiysa (kesilme yok) yazar; fputs hatasi false.
fn put_line(fsio: !FS_IO | f: !File, buf: !Text(256), r: int): bool =
    if (r >= 0) && (r < 256) then fputs(fsio | buf, f) >= 0 else false

fn emit_i(fsio: !FS_IO | f: !File, buf: !Text(256), fmt: string, v: int): bool = let
    val r = mp_snprintf_i(buf, 256, fmt, v)
in
    put_line(fsio | f, buf, r)
end

fn emit_f(fsio: !FS_IO | f: !File, buf: !Text(256), fmt: string, v: float): bool = let
    val r = mp_snprintf_f(buf, 256, fmt, f2d(v))
in
    put_line(fsio | f, buf, r)
end

// Ust duzey (ic ice degil): dogrusal !File parametresi ic ice fonksiyonda C koduna dogru uretilmez.
fun save_swatches{i:nat | i <= 12} .<12-i>. (fsio: !FS_IO | f: !File, i: int(i), buf: !Text(256)): bool =
    if i >= 12 then
        true
    else let
        val r = pal_get(i, 0)
        val g = pal_get(i, 1)
        val b = pal_get(i, 2)
        val n = mp_snprintf_ifff(buf, 256, "swatch %d %.6f %.6f %.6f\n", i, f2d(r), f2d(g), f2d(b))
    in
        if put_line(fsio | f, buf, n) then save_swatches(fsio | f, i + 1, buf) else false
    end

fn save_color(fsio: !FS_IO | f: !File, buf: !Text(256)): bool = let
    val u = ui_get()
    val n = mp_snprintf_fff(buf, 256, "color %.6f %.6f %.6f\n", f2d(u->cur_r), f2d(u->cur_g), f2d(u->cur_b))
in
    put_line(fsio | f, buf, n)
end

fn save_selection(fsio: !FS_IO | f: !File, buf: !Text(256)): bool = let
    val u = ui_get()
in
    emit_i(fsio | f, buf, "active_swatch %d\n", selection_code(u->active_swatch))
    andalso emit_i(fsio | f, buf, "group %d\n", brush_group_to_int(u->active_group))
    andalso emit_i(fsio | f, buf, "brush %d\n", selection_code(u->active_brush))
    andalso emit_i(fsio | f, buf, "scroll %d\n", u->brush_scroll)
end

fun save_sliders{i:nat | i <= 8} .<8-i>. (fsio: !FS_IO | f: !File, i: int(i), buf: !Text(256)): bool =
    if i >= 8 then
        true
    else let
        val id = slider_id_at(i)
    in
        if emit_f(fsio | f, buf, slider_print_fmt(id), slider_get_val(id)) then
            save_sliders(fsio | f, i + 1, buf)
        else
            false
    end

fn write_session_file(fsio: !FS_IO | f: !File): bool = let
    val buf = text_new(256)
    val ok =
        save_swatches(fsio | f, 0, buf)
        andalso save_selection(fsio | f, buf)
        andalso save_color(fsio | f, buf)
        andalso save_sliders(fsio | f, 0, buf)
    val () = text_free(buf)
in
    ok
end

fn sync_to_disk(fsio: !FS_IO | f: !File): bool =
    (fflush(fsio | f) = 0) andalso (fsync(fsio | fileno(fsio | f)) = 0)

fn write_and_sync(fsio: !FS_IO | f: !File): SaveFate =
    if not(write_session_file(fsio | f)) then
        SaveWriteFailed()
    else if not(sync_to_disk(fsio | f)) then
        SaveSyncFailed()
    else
        SaveOk()

fn write_session_tmp(fsio: !FS_IO | p_tmp: !Text(512)): SaveFate =
    case+ file_open(fsio | p_tmp, "w") of
    | ~None_vt() => SaveOpenFailed()
    | ~Some_vt(f) => let
            val fate = write_and_sync(fsio | f)
            val () = file_close(fsio | f)
        in
            fate
        end

fn save_is_ok(fate: SaveFate): bool =
    case+ fate of
    | SaveOk() => true
    | SaveNoPath() => false
    | SaveOpenFailed() => false
    | SaveWriteFailed() => false
    | SaveSyncFailed() => false
    | SaveRenameFailed() => false

// Yalniz gecici dosya tam yazilip diske indiyse rename edilir; aksi halde onceki iyi dosya yerinde kalir.
fn save_atomically(fsio: !FS_IO | p_tmp: !Text(512), path_buf: !Text(512)): SaveFate = let
    val fate = write_session_tmp(fsio | p_tmp)
in
    if not(save_is_ok(fate)) then
        fate
    else if rename(fsio | p_tmp, path_buf) = 0 then
        SaveOk()
    else
        SaveRenameFailed()
end

fn report_save(logio: !LOG_IO | fate: SaveFate): void =
    case+ fate of
    | SaveOk() => ()
    | SaveNoPath() =>
        session_log(logio | "minepaint: event=session_save status=failed reason=no_session_path fallback=session_not_saved")
    | SaveOpenFailed() =>
        session_log(logio | "minepaint: event=session_save status=failed reason=open_tmp_failed fallback=keep_previous_file")
    | SaveWriteFailed() =>
        session_log(logio | "minepaint: event=session_save status=failed reason=write_failed fallback=keep_previous_file")
    | SaveSyncFailed() =>
        session_log(logio | "minepaint: event=session_save status=failed reason=sync_failed fallback=keep_previous_file")
    | SaveRenameFailed() =>
        session_log(logio | "minepaint: event=session_save status=failed reason=rename_failed fallback=keep_previous_file")

extern fun session_save(fsio: !FS_IO, logio: !LOG_IO | ): void = "ext#session_save"

implement session_save(fsio, logio | ) = let
    val () = ensure_dirs(fsio | )
    val path_buf = text_new(512)
    val tmp_buf = text_new(512)
    val ok_path = build_session_path(fsio | path_buf, 512, "/.config/minepaint/session.conf")
    val ok_tmp = build_session_path(fsio | tmp_buf, 512, "/.config/minepaint/session.conf.tmp")
    val fate =
        if ok_path andalso ok_tmp then
            save_atomically(fsio | tmp_buf, path_buf)
        else
            SaveNoPath()
    val () = report_save(logio | fate)
    val () = text_free(path_buf)
in
    text_free(tmp_buf)
end
