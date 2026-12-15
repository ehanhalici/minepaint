// src/ui/session.dats
// Oturum icerigi (~/.config/minepaint/session.conf bicimi): saf ayristirma, uygulama ve bicimleme. Dosya ve
// gunluk etkisi yoktur (G22): kabuk (window/effects.dats) satirlari cagiranin TEK satir tamponuna birer birer okur ve
// her birini Reply(nk_session_line, int(i)) ile buraya verir; kayitta her satiri ayni tampona burada bicimletir.
// Satir ya da istek basina tahsis yoktur.
// Okuma: her satir bir kez tipli bir kayda ayristirilir (G14: parse_line); gecersiz deger sessizce kirpilmaz,
// satir `SessionReject` olarak reddedilir ve varsayilan korunur. Uygulama (apply_line) yalniz dogrulanmis kaydi
// arayuz durumuna yazar. Ret, cagiranin ret tamponuna (effect/need.sats RejectBuf) dosya sirasiyla yazilir; kaydi
// (yalniz okuma basariyla bittiyse) kabuk yazar. Okuma hatasinda uygulanmis satirlar ui_session_defaults ile geri
// alinir (ui/sidebar_state.dats session_load_finish).
// Yazma: satir i (0 <= i < session_write_lines) tampona bicimlenir; sigmazsa false (kabuk dosyaya dokunmadan once
// tum satirlari denetler; kirpilmis oturum yazilmaz).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/buf.sats"
staload "sys/libc.sats"
staload "sys/text_io.sats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "effect/need.sats"
staload "ui/state.sats"
staload "ui/slider_id.sats"
staload "ui/sidebar_state.sats"
staload "brushes/brush_group.sats"
staload "ui/palette.sats"
staload "ui/layout.sats"
staload "draw_engine/color.sats"
staload "ui/ui.sats"
staload "ui/session.sats"

fn f2d(v: float):<> double = g0float2float_float_double(v)

// --- Uygulama: dogrulanmis deger -> arayuz durumu (yalniz aralik tipli / denetlenmis degerler) ---
fn apply_swatch(i: Ix(12), r: float, g: float, b: float, u: &UiState):<!wrt> void = let
    val () = pal_set(i, 0, r, u)
    val () = pal_set(i, 1, g, u)
in
    pal_set(i, 2, b, u)
end

fn apply_color(r: float, g: float, b: float, u: &UiState):<!wrt> void = let
    val () = u.cur_r := r
    val () = u.cur_g := g
in
    u.cur_b := b
end

// --- Ayristirma ve uygulama: satir -> dogrulanmis deger -> durum ---
// Satir bir kez ayristirilir: anahtar eslesirse deger aralik tipine/denetimine alinir; gecerli deger HEMEN duruma
// yazilir (tipli uygulayicilar yukarida), gecersiz deger sessizce kirpilmaz, satir reddedilir ve varsayilan korunur.
// Sonuc DUZ bir kayittir (satir basina kutu yok): matched = anahtar eslesti, rejected = deger reddedildi (why);
// rejected ancak matched ise dogru olabilir (tipte: m || ~r).
typedef LineResult = [m:bool][r:bool | m || ~r] @{
    matched = bool(m),
    rejected = bool(r),
    why = SessionReject
}

fn no_match():<> LineResult = @{matched = false, rejected = false, why = RejectUnknownLine()}

fn applied():<> LineResult = @{matched = true, rejected = false, why = RejectUnknownLine()}

fn rejected_by(r: SessionReject):<> LineResult = @{matched = true, rejected = true, why = r}

fn unit_range(v: float):<> bool = g0float_gte(v, 0.0f) && g0float_lte(v, 1.0f)

fn unit_rgb(r: float, g: float, b: float):<> bool = unit_range(r) && unit_range(g) && unit_range(b)

fn swatch_of(idx: int, r: float, g: float, b: float, u: &UiState):<!wrt> LineResult = let
    val @(ok, i) = ix_try(idx, 12)
in
    if not(ok) then
        rejected_by(RejectSwatchIndex())
    else if not(unit_rgb(r, g, b)) then
        rejected_by(RejectSwatchColor())
    else
        (apply_swatch(i, r, g, b, u); applied())
end

fn active_swatch_of(code: int, u: &UiState):<!wrt> LineResult = let
    val @(ok, sel) = swatch_selection_of_code(code)
in
    if ok then
        (u.active_swatch := sel; applied())
    else
        rejected_by(RejectActiveSwatch())
end

fn group_of(code: int, u: &UiState):<!wrt> LineResult = let
    val @(ok, g) = brush_group_try(code)
in
    if ok then
        (u.active_group := g; applied())
    else
        rejected_by(RejectGroup())
end

// Firca indeksinin ust siniri (katalogdaki sayi) gruba baglidir; o denetim geri yuklemede yapilir
// (sidebar_state.dats apply_saved_brush): ham kod u.saved_brush'ta bekler, secim (BrushSel) orada gruplu kurulur.
fn brush_of(code: int, u: &UiState):<!wrt> LineResult = let
    val @(ok, sel) = selection_of_code(code, 2147483647)
in
    if ok then
        (u.saved_brush := sel; applied())
    else
        rejected_by(RejectBrushNegative())
end

// Dosyadaki kaydirma ilk gorunen fircanin indeksidir, [0, BRUSH_LIST_MAX]: negatif ya da tavan ustu deger reddedilir.
// Durumda satir sayisidir (ui.sats ScrollPos, F7): v / 4 (eski dosyanin satir basi olmayan degeri o satira iner).
fn scroll_of(v: int, u: &UiState):<!wrt> LineResult = let
    val @(ok, k) = ix_try(v, BRUSH_LIST_MAX + 1)
in
    if ok then
        (u.brush_scroll := k / 4; applied())
    else
        rejected_by(RejectScroll())
end

fn color_of(r: float, g: float, b: float, u: &UiState):<!wrt> LineResult =
    if unit_rgb(r, g, b) then
        (apply_color(r, g, b, u); applied())
    else
        rejected_by(RejectColor())

// Dock yani: 0 sag, 1 sol (baska deger reddedilir).
fn dock_of(code: int, u: &UiState):<!wrt> LineResult =
    if code = 0 then
        (u.dock := DockRight(); applied())
    else if code = 1 then
        (u.dock := DockLeft(); applied())
    else
        rejected_by(RejectDock())

// Arkaplan: ton / doygunluk / deger [0, 1]; RGB HSV'den turetilir (iki gosterim tutarli kalir).
fn bg_of(h: float, s: float, v: float, u: &UiState):<!wrt> LineResult =
    if unit_rgb(h, s, v) then let
        val @(nr, ng, nb) = hsv_to_rgb(h, s, v)
        val () = u.bg_h := h
        val () = u.bg_s := s
        val () = u.bg_v := v
        val () = u.bg_r := nr
        val () = u.bg_g := ng
        val () = u.bg_b := nb
    in
        applied()
    end else
        rejected_by(RejectBackground())

fn slider_of(id: SliderId, v: float, u: &UiState):<!wrt> LineResult =
    if slider_accepts(id, v, u) then
        (slider_set_val(id, v, u); slider_mark_loaded(id, u); applied())
    else
        rejected_by(RejectSlider())

// Tarayicilar: satir anahtarin bicimine uymuyorsa no_match (sonraki anahtar denenir).
fn scan_swatch(line: !SessionLine, u: &UiState):<!wrt> LineResult = let
    var idx: int = 0
    var a: float = 0.0f
    var b: float = 0.0f
    var c: float = 0.0f
    val n = sscanf_ifff(line, "swatch %d %f %f %f", idx, a, b, c)
in
    if n = 4 then
        swatch_of(idx, a, b, c, u)
    else
        no_match()
end

fn scan_active_swatch(line: !SessionLine, u: &UiState):<!wrt> LineResult = let
    var idx: int = 0
    val n = sscanf_i(line, "active_swatch %d", idx)
in
    if n = 1 then
        active_swatch_of(idx, u)
    else
        no_match()
end

fn scan_group(line: !SessionLine, u: &UiState):<!wrt> LineResult = let
    var idx: int = 0
    val n = sscanf_i(line, "group %d", idx)
in
    if n = 1 then group_of(idx, u) else no_match()
end

fn scan_brush(line: !SessionLine, u: &UiState):<!wrt> LineResult = let
    var idx: int = 0
    val n = sscanf_i(line, "brush %d", idx)
in
    if n = 1 then brush_of(idx, u) else no_match()
end

fn scan_scroll(line: !SessionLine, u: &UiState):<!wrt> LineResult = let
    var idx: int = 0
    val n = sscanf_i(line, "scroll %d", idx)
in
    if n = 1 then scroll_of(idx, u) else no_match()
end

fn scan_color(line: !SessionLine, u: &UiState):<!wrt> LineResult = let
    var a: float = 0.0f
    var b: float = 0.0f
    var c: float = 0.0f
    val n = sscanf_fff(line, "color %f %f %f", a, b, c)
in
    if n = 3 then color_of(a, b, c, u) else no_match()
end

fn scan_dock(line: !SessionLine, u: &UiState):<!wrt> LineResult = let
    var idx: int = 0
    val n = sscanf_i(line, "dock %d", idx)
in
    if n = 1 then dock_of(idx, u) else no_match()
end

fn scan_bg(line: !SessionLine, u: &UiState):<!wrt> LineResult = let
    var a: float = 0.0f
    var b: float = 0.0f
    var c: float = 0.0f
    val n = sscanf_fff(line, "bg %f %f %f", a, b, c)
in
    if n = 3 then bg_of(a, b, c, u) else no_match()
end

// Kaydirici anahtarlari: okuma ve yazma bicimleri ayni adlari kullanir.
fn slider_scan_fmt(i: SliderId):<> string =
    case+ i of
    | SliderSize() => "size %f"
    | SliderOpaque() => "opaque %f"
    | SliderSharp() => "sharp %f"
    | SliderGrain() => "grain %f"
    | SliderPigment() => "pigment %f"
    | SliderSmooth() => "smooth %f"
    | SliderPressure() => "pressure %f"
    | SliderTwist() => "twist %f"

// Yazma: %.9g (F11): float -> double -> 9 anlamli basamak; sscanf %f (strtof) geri okumasi her sonlu float'u bit
// bit geri verir (tests/app oturum gidis-donusu). Eski `%.6f` dosyalari ayni okuma bicimiyle okunur. Anahtar adlari
// iki tabloda (G18f: snprintf/sscanf bicimi sabit dizge olmali, birlestirilemez); eslesmeleri tests/app oturum
// gidis-donusu her kaydirici icin denetler (yazilan satir okununca ayni kaydirici yuklenir).
fn slider_print_fmt(i: SliderId):<> string =
    case+ i of
    | SliderSize() => "size %.9g\n"
    | SliderOpaque() => "opaque %.9g\n"
    | SliderSharp() => "sharp %.9g\n"
    | SliderGrain() => "grain %.9g\n"
    | SliderPigment() => "pigment %.9g\n"
    | SliderSmooth() => "smooth %.9g\n"
    | SliderPressure() => "pressure %.9g\n"
    | SliderTwist() => "twist %.9g\n"

fun scan_slider_from{i:nat | i <= 8} .<8-i>. (
    line: !SessionLine,
    i: int(i),
    u: &UiState
):<!wrt> LineResult =
    if i >= 8 then
        no_match()
    else let
        val id = slider_id_at(i)
        var a: float = 0.0f
    in
        if sscanf_f(line, slider_scan_fmt(id), a) = 1 then
            slider_of(id, a, u)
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
    | KeyDock
    | KeyBg
    | KeySliders

fn line_key_at{i:nat | i < 9}(i: int(i)):<> LineKey =
    case+ i of
    | 0 => KeySwatch()
    | 1 => KeyActiveSwatch()
    | 2 => KeyGroup()
    | 3 => KeyBrush()
    | 4 => KeyScroll()
    | 5 => KeyColor()
    | 6 => KeyDock()
    | 7 => KeyBg()
    | k => KeySliders()

fn scan_key(line: !SessionLine, k: LineKey, u: &UiState):<!wrt> LineResult =
    case+ k of
    | KeySwatch() => scan_swatch(line, u)
    | KeyActiveSwatch() => scan_active_swatch(line, u)
    | KeyGroup() => scan_group(line, u)
    | KeyBrush() => scan_brush(line, u)
    | KeyScroll() => scan_scroll(line, u)
    | KeyColor() => scan_color(line, u)
    | KeyDock() => scan_dock(line, u)
    | KeyBg() => scan_bg(line, u)
    | KeySliders() => scan_slider_from(line, 0, u)

fun parse_from{i:nat | i <= 9} .<9-i>. (
    line: !SessionLine,
    i: int(i),
    u: &UiState
):<!wrt> LineResult =
    if i >= 9 then
        rejected_by(RejectUnknownLine())
    else let
        val r = scan_key(line, line_key_at(i), u)
    in
        if r.matched then
            r
        else
            parse_from(line, i + 1, u)
    end

// Satir n <= i < session_read_max: ret tamponunun n. yeri tipte sinir icindedir.
implement session_load_line{i,n}(r, line, n, rb, u) = let
    val res = parse_from(line, 0, u)
in
    if res.rejected then let
        val () = reject_buf_set(rb, n, res.why)
    in
        n + 1
    end else
        n
end

// --- Bicimleme: arayuz durumu -> satir i ---
// Satir sirasi dosya bicimidir: 12 swatch (0..11), secimler (12..15), renk (16), 8 kaydirici (17..24), dock (25), arkaplan (26). Satir tampona
// tam sigdiysa (kesilme yok, hata yok) true.
fn fits(r: FmtLen):<> bool = (r >= 0) && (r < 256)

fn fmt_i(line: !SessionLine, fmt: string, v: int):<!wrt> bool =
    fits(mp_snprintf_i(line, 256, fmt, v))

fn fmt_slider{k:nat | k < 8}(line: !SessionLine, k: int(k), u: &UiState):<!wrt> bool = let
    val id = slider_id_at(k)
in
    fits(mp_snprintf_f(line, 256, slider_print_fmt(id), f2d(slider_get_val(id, u))))
end

fn fmt_swatch{i:nat | i < 12}(line: !SessionLine, i: int(i), u: &UiState):<!wrt> bool =
    fits(mp_snprintf_ifff(
        line,
        256,
        "swatch %d %.9g %.9g %.9g\n",
        i,
        f2d(pal_get(i, 0, u)),
        f2d(pal_get(i, 1, u)),
        f2d(pal_get(i, 2, u))
    ))

fn fmt_color(line: !SessionLine, u: &UiState):<!wrt> bool =
    fits(mp_snprintf_fff(
        line,
        256,
        "color %.9g %.9g %.9g\n",
        f2d(u.cur_r),
        f2d(u.cur_g),
        f2d(u.cur_b)
    ))

fn fmt_bg(line: !SessionLine, u: &UiState):<!wrt> bool =
    fits(mp_snprintf_fff(
        line,
        256,
        "bg %.9g %.9g %.9g\n",
        f2d(u.bg_h),
        f2d(u.bg_s),
        f2d(u.bg_v)
    ))

// Dosyadaki `group`: secim varsa SECIMIN grubu (F1: `brush` o grubun indeksidir; yuklemede sekme o gruba acilir),
// yoksa gorunen sekme. `scroll` gorunen listenin ilk fircasi (4 * satir); yuklemede satira cevrilir ve cizimde yuklenen
// grubun satir sayisina scroll_fit ile oturtulur (sekme secimin grubu degilse de liste disina tasamaz).
fn saved_group_code(u: &UiState):<> [k:nat | k < 8] int(k) = let
    val s = u.brush_sel
in
    if s.found then brush_group_to_int(s.grp) else brush_group_to_int(u.active_group)
end


fn dock_code(d: DockSide):<> int =
    case+ d of
    | DockRight() => 0
    | DockLeft() => 1

implement session_format_line(i, line, u) =
    if i < 12 then
        fmt_swatch(line, i, u)
    else if i = 12 then
        fmt_i(line, "active_swatch %d\n", selection_code(u.active_swatch))
    else if i = 13 then
        fmt_i(line, "group %d\n", saved_group_code(u))
    else if i = 14 then
        fmt_i(line, "brush %d\n", brush_sel_code(u.brush_sel))
    else if i = 15 then
        fmt_i(line, "scroll %d\n", scroll_first(u.brush_scroll))
    else if i = 16 then
        fmt_color(line, u)
    else if i < 25 then
        fmt_slider(line, i - 17, u)
    else if i = 25 then
        fmt_i(line, "dock %d\n", dock_code(u.dock))
    else
        fmt_bg(line, u)
