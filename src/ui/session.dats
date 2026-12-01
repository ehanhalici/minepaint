// src/ui/session.dats
// Oturum icerigi (~/.config/minepaint/session.conf bicimi): saf ayristirma, uygulama ve bicimleme. Dosya ve
// gunluk etkisi yoktur (G22): satirlar kabuktan `SessionRead` olarak gelir, bicimlenen satirlar `SessionText`
// olarak kabuga gider (window/effects.dats).
// Okuma: her satir bir kez tipli bir kayda ayristirilir (G14: parse_line); gecersiz deger sessizce kirpilmaz,
// satir `SessionReject` olarak reddedilir ve varsayilan korunur. Uygulama (apply_line) yalniz dogrulanmis kaydi
// arayuz durumuna yazar. Retler veri olarak (dosya sirasiyla) dondurulur; kaydi kabuk yazar.
// Yazma: satirlar sahipli Text(256) tamponlarina bicimlenir; bir satir sigmazsa ya da satir sayisi tavani asarsa
// sonuc SessionTextOverflow'dur (kirpilmis oturum yazilmaz).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "sys/libc.sats"
staload "sys/text_io.sats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "effect/need.sats"
staload "ui/state.dats"
staload "ui/slider_id.sats"
staload "ui/sidebar_state.sats"
staload "brushes/brush_group.sats"
staload "ui/palette.dats"
staload "ui/ui.sats"

fn f2d(v: float): double = g0float2float_float_double(v)

// --- Ayristirma: satir -> dogrulanmis kayit ---
// Her kurucu yalniz gecerli degeri tasir; gecersiz deger LineRejected olur (uygulamada tekrar denetim yok).
datavtype LineParse =
    | LineSwatch of (Ix(12), float, float, float)
    | LineActiveSwatch of (Selection)
    | LineGroup of (BrushGroup)
    | LineBrush of (Selection)
    | LineScroll of ([n:nat] int(n))
    | LineColor of (float, float, float)
    | LineSlider of (SliderId, float)
    | LineRejected of (SessionReject)

fn unit_range(v: float): bool = g0float_gte(v, 0.0f) && g0float_lte(v, 1.0f)

fn unit_rgb(r: float, g: float, b: float): bool = unit_range(r) && unit_range(g) && unit_range(b)

fn swatch_of(idx: int, r: float, g: float, b: float): LineParse = let
    val @(ok, i) = ix_try(idx, 12)
in
    if not(ok) then
        LineRejected(RejectSwatchIndex())
    else if not(unit_rgb(r, g, b)) then
        LineRejected(RejectSwatchColor())
    else
        LineSwatch(i, r, g, b)
end

fn active_swatch_of(code: int): LineParse = let
    val @(ok, sel) = selection_of_code(code, 12)
in
    if ok then LineActiveSwatch(sel) else LineRejected(RejectActiveSwatch())
end

fn group_of(code: int): LineParse = let
    val @(ok, g) = brush_group_try(code)
in
    if ok then LineGroup(g) else LineRejected(RejectGroup())
end

// Firca indeksinin ust siniri (katalogdaki sayi) gruba baglidir; o denetim geri yuklemede yapilir
// (sidebar_state.dats apply_saved_brush).
fn brush_of(code: int): LineParse = let
    val @(ok, sel) = selection_of_code(code, 2147483647)
in
    if ok then LineBrush(sel) else LineRejected(RejectBrushNegative())
end

fn scroll_of(v: int): LineParse = let
    val @(ok, k) = nat_try(v)
in
    if ok then LineScroll(k) else LineRejected(RejectScroll())
end

fn color_of(r: float, g: float, b: float): LineParse =
    if unit_rgb(r, g, b) then LineColor(r, g, b) else LineRejected(RejectColor())

fn slider_of(id: SliderId, v: float, u: &UiState): LineParse =
    if slider_accepts(id, v, u) then LineSlider(id, v) else LineRejected(RejectSlider())

// Tarayicilar: satir anahtarin bicimine uymuyorsa None_vt (sonraki anahtar denenir).
fn scan_swatch(line: !SessionLine): Option_vt(LineParse) = let
    var idx: int = 0
    var a: float = 0.0f
    var b: float = 0.0f
    var c: float = 0.0f
    val n = sscanf_ifff(line, "swatch %d %f %f %f", idx, a, b, c)
in
    if n = 4 then Some_vt(swatch_of(idx, a, b, c)) else None_vt()
end

fn scan_active_swatch(line: !SessionLine): Option_vt(LineParse) = let
    var idx: int = 0
    val n = sscanf_i(line, "active_swatch %d", idx)
in
    if n = 1 then Some_vt(active_swatch_of(idx)) else None_vt()
end

fn scan_group(line: !SessionLine): Option_vt(LineParse) = let
    var idx: int = 0
    val n = sscanf_i(line, "group %d", idx)
in
    if n = 1 then Some_vt(group_of(idx)) else None_vt()
end

fn scan_brush(line: !SessionLine): Option_vt(LineParse) = let
    var idx: int = 0
    val n = sscanf_i(line, "brush %d", idx)
in
    if n = 1 then Some_vt(brush_of(idx)) else None_vt()
end

fn scan_scroll(line: !SessionLine): Option_vt(LineParse) = let
    var idx: int = 0
    val n = sscanf_i(line, "scroll %d", idx)
in
    if n = 1 then Some_vt(scroll_of(idx)) else None_vt()
end

fn scan_color(line: !SessionLine): Option_vt(LineParse) = let
    var a: float = 0.0f
    var b: float = 0.0f
    var c: float = 0.0f
    val n = sscanf_fff(line, "color %f %f %f", a, b, c)
in
    if n = 3 then Some_vt(color_of(a, b, c)) else None_vt()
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

fun scan_slider_from{i:nat | i <= 8} .<8-i>. (line: !SessionLine, i: int(i), u: &UiState): Option_vt(LineParse) =
    if i >= 8 then
        None_vt()
    else let
        val id = slider_id_at(i)
        var a: float = 0.0f
    in
        if sscanf_f(line, slider_scan_fmt(id), a) = 1 then
            Some_vt(slider_of(id, a, u))
        else
            scan_slider_from(line, i + 1, u)
    end

// Satir anahtarlari, deneme sirasiyla.
datatype LineKey =
    | KeySwatch
    | KeyActiveSwatch
    | KeyGroup
    | KeyBrush
    | KeyScroll
    | KeyColor
    | KeySliders

fn line_key_at{i:nat | i < 7}(i: int(i)): LineKey =
    case+ i of
    | 0 => KeySwatch()
    | 1 => KeyActiveSwatch()
    | 2 => KeyGroup()
    | 3 => KeyBrush()
    | 4 => KeyScroll()
    | 5 => KeyColor()
    | k => KeySliders()

fn scan_key(line: !SessionLine, k: LineKey, u: &UiState): Option_vt(LineParse) =
    case+ k of
    | KeySwatch() => scan_swatch(line)
    | KeyActiveSwatch() => scan_active_swatch(line)
    | KeyGroup() => scan_group(line)
    | KeyBrush() => scan_brush(line)
    | KeyScroll() => scan_scroll(line)
    | KeyColor() => scan_color(line)
    | KeySliders() => scan_slider_from(line, 0, u)

fun parse_from{i:nat | i <= 7} .<7-i>. (line: !SessionLine, i: int(i), u: &UiState): LineParse =
    if i >= 7 then
        LineRejected(RejectUnknownLine())
    else
        case+ scan_key(line, line_key_at(i), u) of
        | ~Some_vt(p) => p
        | ~None_vt() => parse_from(line, i + 1, u)

fn parse_line(line: !SessionLine, u: &UiState): LineParse = parse_from(line, 0, u)

// --- Uygulama: dogrulanmis kayit -> arayuz durumu ---
fn apply_swatch(i: Ix(12), r: float, g: float, b: float, u: &UiState): void = let
    val () = pal_set(i, 0, r, u)
    val () = pal_set(i, 1, g, u)
in
    pal_set(i, 2, b, u)
end

fn apply_color(r: float, g: float, b: float, u: &UiState): void = let
    val () = u.cur_r := r
    val () = u.cur_g := g
in
    u.cur_b := b
end

// Gecerli kayit duruma yazilir; ret listeye eklenir (liste ters siradadir, cagiran cevirir).
fn apply_line(rs: SessionRejects, p: LineParse, u: &UiState): SessionRejects = let
in
    case+ p of
    | ~LineSwatch(i, r, g, b) => (apply_swatch(i, r, g, b, u); rs)
    | ~LineActiveSwatch(sel) => (u.active_swatch := sel; rs)
    | ~LineGroup(g) => (u.active_group := g; rs)
    | ~LineBrush(sel) => (u.active_brush := sel; rs)
    | ~LineScroll(k) => (u.brush_scroll := k; rs)
    | ~LineColor(r, g, b) => (apply_color(r, g, b, u); rs)
    | ~LineSlider(id, v) => (slider_set_val(id, v, u); rs)
    | ~LineRejected(why) => list_vt_cons(why, rs)
end

fun apply_lines{m:nat} .<m>. (rs: SessionRejects, ls: SessionLines(m), u: &UiState): SessionRejects =
    case+ ls of
    | ~list_vt_cons(line, rest) => let
            val p = parse_line(line, u)
            val () = text_free(line)
        in
            apply_lines(apply_line(rs, p, u), rest, u)
        end
    | ~list_vt_nil() => rs

fn read_end_rejects(rs: SessionRejects, e: ReadEnd): SessionRejects =
    case+ e of
    | ReadComplete() => rs
    | ReadTruncated() => list_vt_cons(RejectTooManyLines(), rs)

// Kaydetme politikasi (effect/need.sats SavePolicy) yukleme sonucunun TEK karar yeridir:
//   yol yok / dosya yok / tam okunan dosya (satir retleri dahil) -> SaveAllowed (diskte okunmamis veri yok)
//   okuma hatasi -> SaveSuppressedLoadFailed; 4096 satir tavaninda kesilme -> SaveSuppressedLoadTruncated
//   (cikista yazmak dosyanin okunamayan/okunmayan kismini yok ederdi).
fn read_end_policy(e: ReadEnd): SavePolicy =
    case+ e of
    | ReadComplete() => SaveAllowed()
    | ReadTruncated() => SaveSuppressedLoadTruncated()

// Donus: @(dosya uygulandi mi, kaydetme politikasi, retler TERS sirada). Dosya yoksa (ilk calisma) ret yoktur ve
// varsayilanlar kalir. Okuma hatasinda hicbir satir gelmez (kabuk birakti): varsayilanlar kalir, ret satiri yoktur
// (basarisizligi kabuk loglar).
extern fun session_read_apply(r: SessionRead, u: &UiState): @(bool, SavePolicy, SessionRejects) = "ext#session_read_apply"

implement session_read_apply(r, u) =
    case+ r of
    | ~SessionReadNoPath() => @(false, SaveAllowed(), list_vt_cons(RejectNoPath(), list_vt_nil()))
    | ~SessionReadAbsent() => @(false, SaveAllowed(), list_vt_nil())
    | ~SessionReadFailed() => @(false, SaveSuppressedLoadFailed(), list_vt_nil())
    | ~SessionReadLines(ls, e) =>
        @(true, read_end_policy(e), read_end_rejects(apply_lines(list_vt_nil(), ls, u), e))

// --- Bicimleme: arayuz durumu -> satirlar ---
// Satirlar ters sirada biriktirilir; ilk tasmadan sonra biriktirme durur (tasma yapiskandir).
datavtype Ser =
    | {m:nat} SerLines of (SessionLines(m))
    | SerOverflow of ()

// Bicimlenen satir tampona tam sigdiysa (kesilme yok, hata yok) eklenir; aksi halde tum satirlar birakilir.
fn ser_push(s: Ser, t: SessionLine, r: FmtLen): Ser =
    case+ s of
    | ~SerOverflow() => (text_free(t); SerOverflow())
    | ~SerLines(ls) =>
        if (r >= 0) && (r < 256) then
            SerLines(list_vt_cons(t, ls))
        else let
            val () = text_free(t)
            val () = session_lines_free(ls)
        in
            SerOverflow()
        end

fn ser_i(s: Ser, fmt: string, v: int): Ser = let
    val t = text_new(256)
    val r = mp_snprintf_i(t, 256, fmt, v)
in
    ser_push(s, t, r)
end

fn ser_f(s: Ser, fmt: string, v: float): Ser = let
    val t = text_new(256)
    val r = mp_snprintf_f(t, 256, fmt, f2d(v))
in
    ser_push(s, t, r)
end

fun ser_swatches{i:nat | i <= 12} .<12-i>. (s: Ser, i: int(i), u: &UiState): Ser =
    if i >= 12 then
        s
    else let
        val t = text_new(256)
        val r = mp_snprintf_ifff(t, 256, "swatch %d %.6f %.6f %.6f\n", i, f2d(pal_get(i, 0, u)), f2d(pal_get(i, 1, u)), f2d(pal_get(i, 2, u)))
    in
        ser_swatches(ser_push(s, t, r), i + 1, u)
    end

fn ser_selection(s: Ser, u: &UiState): Ser = let
    val s = ser_i(s, "active_swatch %d\n", selection_code(u.active_swatch))
    val s = ser_i(s, "group %d\n", brush_group_to_int(u.active_group))
    val s = ser_i(s, "brush %d\n", selection_code(u.active_brush))
in
    ser_i(s, "scroll %d\n", u.brush_scroll)
end

fn ser_color(s: Ser, u: &UiState): Ser = let
    val t = text_new(256)
    val r = mp_snprintf_fff(t, 256, "color %.6f %.6f %.6f\n", f2d(u.cur_r), f2d(u.cur_g), f2d(u.cur_b))
in
    ser_push(s, t, r)
end

fun ser_sliders{i:nat | i <= 8} .<8-i>. (s: Ser, i: int(i), u: &UiState): Ser =
    if i >= 8 then
        s
    else let
        val id = slider_id_at(i)
    in
        ser_sliders(ser_f(s, slider_print_fmt(id), slider_get_val(id, u)), i + 1, u)
    end

// Satir sayisi tavani (session_write_max) asilirsa tasma: kirpilmis oturum yazilmaz.
fn ser_finish(s: Ser): SessionText =
    case+ s of
    | ~SerOverflow() => SessionTextOverflow()
    | ~SerLines(ls) => let
            val ls = list_vt_reverse(ls)
            val n = list_vt_length(ls)
        in
            if n <= 64 then
                SessionTextLines(ls)
            else let
                val () = session_lines_free(ls)
            in
                SessionTextOverflow()
            end
        end

// Satir sirasi dosya bicimidir: 12 swatch, secimler, renk, 8 kaydirici.
extern fun session_serialize(u: &UiState): SessionText = "ext#session_serialize"

implement session_serialize(u) = let
    val s = ser_swatches(SerLines(list_vt_nil()), 0, u)
    val s = ser_selection(s, u)
    val s = ser_color(s, u)
in
    ser_finish(ser_sliders(s, 0, u))
end
