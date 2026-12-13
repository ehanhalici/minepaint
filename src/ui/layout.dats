// src/ui/layout.dats
// Kenar cubugu yerlesimi ve isabet testleri (SAF: durum okumaz/yazmaz, GL cagirmaz; yuz ui/layout.sats).
// Yerlesim sabitleri yalniz bu dosyadadir. Kayan sabitler piksel tamsayilaridir; panel kokeni (sx), genisligi (sw)
// ve yuksekligi (sh) uygulamada tamsayidan (i2f) gelir ve |deger| < 2^24 oldugundan bu islevlerdeki toplama/cikarma
// tam (yuvarlamasiz) yapilir: isabet testinin panel yerel geometrisi cizimin geometrisiyle ayni islevden gelir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "brushes/brush_group.sats"
staload "ui/slider_id.sats"
staload "sys/screen_px.sats"
staload "ui/ui.sats"
staload "ui/layout.sats"
staload "sys/nzfloat.sats"

// Isabet testlerinin sabit panel genisligi (window/events.dats sidebar_w) ve iz kenar boslugu (iki yanda 20).
#define PANEL_W_PX 250
#define TRACK_MARGIN_PX 40
// SV kutusunun yuksekligi; firca listesinin ust kenari ve satir adimi.
#define SV_H_PX 75
#define LIST_TOP_PX 620
#define ROW_PITCH_PX 54
// Firca karolari: 50 x 50 piksel, 54 adim; sol kenar bosluk 16, ust bosluk (LIST_TOP_PX uzerinde) 4.
#define TILE_PX 50
#define TILE_X0_PX 16
#define TILE_Y0_PX 624
// Liste alti boslugu (list_visible: (sh - (LIST_TOP_PX + LIST_BOTTOM_PX)) / ROW_PITCH_PX; satir = karo satiri).
#define LIST_BOTTOM_PX 10

fn f_add(a: float, b: float):<> float = g0float_add_float(a, b)

fn f_sub(a: float, b: float):<> float = g0float_sub_float(a, b)

fn f_mul(a: float, b: float):<> float = g0float_mul_float(a, b)

fn f_min(a: float, b: float):<> float = if g0float_lt(a, b) then a else b

fn f_max(a: float, b: float):<> float = if g0float_gt(a, b) then a else b

fn f_clamp(x: float, lo: float, hi: float):<> float = f_max(lo, f_min(hi, x))

fn f_lt(a: float, b: float):<> bool = g0float_lt(a, b)

fn f_gte(a: float, b: float):<> bool = g0float_gte(a, b)

fn d_sub(a: double, b: double):<> double = g0float_sub_double(a, b)

fn d_gte(a: double, b: double):<> bool = g0float_gte_double(a, b)

fn d_lte(a: double, b: double):<> bool = g0float_lte_double(a, b)

fn d_gt(a: double, b: double):<> bool = g0float_gt_double(a, b)

fn rect(x: float, y: float, w: float, h: float):<> Rect = @{x = x, y = y, w = w, h = h}

// Isabet testinin panel genisligi (kayan) ve iz genisligi: 250 - 40 = 210 derleme zamaninda denetlenir.
fn panel_w():<> float = int2float_exact(PANEL_W_PX)

fn hit_track_w():<> int(210) = PANEL_W_PX - TRACK_MARGIN_PX

fn track_inner(sw: float):<> float = f_sub(sw, int2float_exact(TRACK_MARGIN_PX))

// ===================== Dikdortgenler =====================
// Tamsayi yerlesim (TEK kaynak): her dikdortgen panel kokeni ox, genislik sw ve (varsa) yukseklik sh ile tamsayi
// hesaplanir; isabet testi bunlari (ox = 0, sw = 250) kullanir. Cizim icin kayan dikdortgen ayni tamsayilardan turetilir:
// kok/genislik/yukseklige bagli alan `kok_kayan + i2f(tamsayi sapma)` (sapma tamsayi dikdortgenin ox = sw = sh = 0'daki
// alani), digeri `i2f(alan)`. Tamsayi sapmalar |v| < 2^24 oldugundan toplama eski ifadelerle bit bit aynidir.
typedef Anchor = [k:int | ~65536 <= k; k <= 65536] int(k)
typedef LPx = [k:int | ~262144 <= k; k <= 262144] int(k)

typedef IRect = @{
    x = LPx,
    y = LPx,
    w = LPx,
    h = LPx
}

fn irect(x: LPx, y: LPx, w: LPx, h: LPx):<> IRect = @{x = x, y = y, w = w, h = h}

// Kok / genislik / yukseklige bagli kayan alan: a + sapma (eski `a - c` ya da `a + c`, ayni deger).
fn fx(a: float, o: LPx):<> float = f_add(a, int2float_exact(o))

fn fy(o: LPx):<> float = int2float_exact(o)

fn swatch_irect{i:nat | i < 12}(ox: Anchor, i: int(i)):<> IRect =
    irect(ox + (75 + (i % 6) * 27), 55 + (i / 6) * 25, 22, 22)

fn collapse_irect(right: Anchor):<> IRect = irect(right - 38, 10, 28, 24)

// Sol dock'ta gizleme dugmesi en dista (dock'un sol kenarinda) durur.
fn collapse_irect_l(ox: Anchor):<> IRect = irect(ox + 10, 10, 28, 24)

fn hue_irect(ox: Anchor, sw: Anchor):<> IRect = irect(ox + 20, 115, sw - TRACK_MARGIN_PX, 16)

fn sv_irect(ox: Anchor, sw: Anchor):<> IRect = irect(ox + 20, 145, sw - TRACK_MARGIN_PX, SV_H_PX)

fn slider_row_iy{i:nat | i < 8}(i: int(i)):<> [k:int | k == 266 + 34 * i] int(k) = 266 + i * 34

fn slider_track_irect{i:nat | i < 8}(ox: Anchor, sw: Anchor, i: int(i)):<> IRect =
    irect(ox + 20, slider_row_iy(i) + 18, sw - TRACK_MARGIN_PX, 4)

fn brush_panel_irect(ox: Anchor, sw: Anchor, sh: Anchor):<> IRect =
    irect(ox + 12, 540, sw - 24, sh - (540 + 8))

fn reset_irect(ox: Anchor, sw: Anchor):<> IRect = irect(ox + (sw - 96), 542, 80, 24)

// Sekmeler dock genisligine gore esit genislikte dagilir (4 sutun: adim (sw - 28) / 4, sekme adim - 4 genislikte).
fn tab_pitch(sw: Anchor):<> [p:int | 16 <= p; p <= 16000] int(p) =
    if sw < 92 then
        16
    else let
        val q = (sw - 28) / 4
    in
        (* clamp: sekme adimi tasarim siniri (en cok 16000 piksel) *)
        if q > 16000 then 16000 else q
    end

fn tab_irect{t:nat | t < 8}(ox: Anchor, sw: Anchor, t: int(t)):<> IRect = let
    val p = tab_pitch(sw)
    val c = t % 4
    val off = (if c = 0 then 0 else if c = 1 then p else if c = 2 then p + p else p + p + p): [o:int | 0 <= o; o <= 51000] int(o)
in
    irect(ox + (16 + off), 568 + (t / 4) * 26, p - 4, 24)
end

// Ana renk onaltilik alani (SV kutusunun altinda).
fn hex_irect(ox: Anchor):<> IRect = irect(ox + 20, 226, 120, 24)

// Karo (sutun c < 16, satir r <= LIST_VISIBLE_MAX): ayni kok ve genislikten tamsayi yerlesim.
fn tile_irect{c:nat | c < 16}{r:nat | r <= 3609}(ox: Anchor, c: int(c), r: int(r)):<> IRect =
    irect(ox + (TILE_X0_PX + c * ROW_PITCH_PX), TILE_Y0_PX + r * ROW_PITCH_PX, TILE_PX, TILE_PX)

fn toggle_irect(win_w: Anchor):<> IRect = irect(win_w - 36, 10, 28, 24)

implement current_color_rect(ox) = rect(f_add(ox, 20.0f), 55.0f, 45.0f, 45.0f)

implement swatch_rect{i}(ox, i) = let
    val r = swatch_irect(0, i)
in
    rect(fx(ox, r.x), fy(r.y), fy(r.w), fy(r.h))
end

implement collapse_rect_l(ox) = let
    val r = collapse_irect_l(0)
in
    rect(fx(ox, r.x), fy(r.y), fy(r.w), fy(r.h))
end

implement collapse_rect(right) = let
    val r = collapse_irect(0)
in
    rect(fx(right, r.x), fy(r.y), fy(r.w), fy(r.h))
end

implement header_rule_rect(ox, sw) = rect(f_add(ox, 20.0f), 42.0f, track_inner(sw), 1.0f)

implement hue_rect(ox, sw) = let
    val r = hue_irect(0, 0)
in
    rect(fx(ox, r.x), fy(r.y), fx(sw, r.w), fy(r.h))
end

implement sv_rect(ox, sw) = let
    val r = sv_irect(0, 0)
in
    rect(fx(ox, r.x), fy(r.y), fx(sw, r.w), fy(r.h))
end

implement sv_rule_rect(ox, sw) = rect(f_add(ox, 20.0f), 258.0f, track_inner(sw), 1.0f)

implement slider_row_y{i}(i) = fy(slider_row_iy(i))

implement slider_track_rect{i}(ox, sw, i) = let
    val r = slider_track_irect(0, 0, i)
in
    rect(fx(ox, r.x), fy(r.y), fx(sw, r.w), fy(r.h))
end

implement slider_value_x(ox, sw) = f_sub(f_add(ox, sw), 76.0f)

implement brush_panel_rect(ox, sw, sh) = let
    val r = brush_panel_irect(0, 0, 0)
in
    rect(fx(ox, r.x), fy(r.y), fx(sw, r.w), fx(sh, r.h))
end

implement reset_rect(ox, sw) = let
    val r = reset_irect(0, 0)
in
    rect(fx(f_add(ox, sw), r.x), fy(r.y), fy(r.w), fy(r.h))
end

implement hex_rect(ox) = let
    val r = hex_irect(0)
in
    rect(fx(ox, r.x), fy(r.y), fy(r.w), fy(r.h))
end

implement tab_rect{t}(ox, sw, t) = let
    val r = tab_irect(0, sw, t)
in
    rect(fx(ox, r.x), fy(r.y), fy(r.w), fy(r.h))
end

implement brush_tile_rect{c}{r}(ox, c, r) = let
    val q = tile_irect(0, c, r)
in
    rect(fx(ox, q.x), fy(q.y), fy(q.w), fy(q.h))
end

implement toggle_rect(win_w) = let
    val r = toggle_irect(0)
in
    rect(fx(win_w, r.x), fy(r.y), fy(r.w), fy(r.h))
end

// Daire acisinin cos/sin tablolari: i. deger, GERCEK cos(2 pi i / 20) ve sin(2 pi i / 20) degerinin en yakina-cifte
// yuvarlanmis binary32'sidir (MPFR ile uretildi: 2 i / 20 ikili kesirken mpfr_cospi/mpfr_sinpi, kesin degerler 0, +-1;
// kalanlar irrasyonel, 600 bitte 2^-560 araliginda kararli yuvarlama denetimiyle). Ondalik metin en kisa gidis-donus
// yazimidir. Indeks tipte [0, 20]; libm cagrisi ve aci hesabi yoktur.
fn circle_cos{i:nat | i <= 20}(i: int(i)):<> float =
    case+ i of
    | 0 => 1.0f
    | 1 => 0.95105654f
    | 2 => 0.809017f
    | 3 => 0.58778524f
    | 4 => 0.309017f
    | 5 => 0.0f
    | 6 => ~0.309017f
    | 7 => ~0.58778524f
    | 8 => ~0.809017f
    | 9 => ~0.95105654f
    | 10 => ~1.0f
    | 11 => ~0.95105654f
    | 12 => ~0.809017f
    | 13 => ~0.58778524f
    | 14 => ~0.309017f
    | 15 => 0.0f
    | 16 => 0.309017f
    | 17 => 0.58778524f
    | 18 => 0.809017f
    | 19 => 0.95105654f
    | _i => 1.0f

fn circle_sin{i:nat | i <= 20}(i: int(i)):<> float =
    case+ i of
    | 0 => 0.0f
    | 1 => 0.309017f
    | 2 => 0.58778524f
    | 3 => 0.809017f
    | 4 => 0.95105654f
    | 5 => 1.0f
    | 6 => 0.95105654f
    | 7 => 0.809017f
    | 8 => 0.58778524f
    | 9 => 0.309017f
    | 10 => 0.0f
    | 11 => ~0.309017f
    | 12 => ~0.58778524f
    | 13 => ~0.809017f
    | 14 => ~0.95105654f
    | 15 => ~1.0f
    | 16 => ~0.95105654f
    | 17 => ~0.809017f
    | 18 => ~0.58778524f
    | 19 => ~0.309017f
    | _i => 0.0f

implement circle_vertex{i}(cx, cy, radius, i) =
    @(f_add(cx, f_mul(radius, circle_cos(i))), f_add(cy, f_mul(radius, circle_sin(i))))

// Panel yuksekligi tamsayidir: satir sayisi tamsayi bolmeyle bulunur, float donusumu yok. Bir satirlik yer yoksa
// (sh < ust + alt bosluk + satir adimi, eski `(sh - 578) / 18 < 1` dali) yerlesim politikasi geregi liste basligi
// altinda yine bir satir ayrilir. Bolunen dalda dogal, bolen sabit: bolum tipte [1, LIST_VISIBLE_MAX].
// Karo sutun sayisi: (sw - 28) / 54, [1, 16] (dock genisledikce 1 ya da daha cok karo yan yana).
implement tile_cols(sw) =
    if sw < 82 then
        1
    else let
        val q = (sw - 28) / ROW_PITCH_PX
    in
        (* clamp: sutun sayisi tasarim siniri (en cok 16 karo yan yana) *)
        if q > 16 then 16 else q
    end

implement list_visible(sh) =
    if sh >= LIST_TOP_PX + LIST_BOTTOM_PX + ROW_PITCH_PX then
        (sh - (LIST_TOP_PX + LIST_BOTTOM_PX)) / ROW_PITCH_PX
    else
        1

// min(satir * sutun, 36): ardisik toplama (dogrusal olmayan carpim yok; en cok 36 adim). 36 = BRUSH_GROUP_MAX
// (en buyuk grup): daha fazla yuva hic kullanilmaz, bu yuzden yuva sayisi tipte 36'ya doyar.
fun mul_cap{r:nat | r <= 65535}{c:pos | c <= 16}{t:nat | t <= 36} .<r>. (r: int(r), c: int(c), t: int(t)):<> [n:nat | n <= 36] int(n) =
    if r > 0 then let
        val nt = t + c
    in
        (* clamp: yuva tavani BRUSH_GROUP_MAX (36) *)
        if nt >= 36 then 36 else mul_cap(r - 1, c, nt)
    end else
        t

// Gorunen karo yuvasi sayisi: min(satir * sutun, 36), en az 1 (satir >= 1, sutun >= 1).
implement list_slots(sh, sw) = let
    val n = mul_cap(list_visible(sh), tile_cols(sw), 0)
in
    if n = 0 then 1 else n
end

// ===================== Isabet testleri (tamsayi) =====================

// Kapali dikdortgen [x - pl, x + w + pr] x [y - pt, y + h + pb] isabeti (pay: cizilen dugmeden genis tiklama bolgesi).
fn in_rect_pad(
    mx: LocalPx,
    my: ScreenPos,
    r: IRect,
    pl: natLte(8),
    pt: natLte(8),
    pr: natLte(8),
    pb: natLte(16)
):<> bool = (mx >= r.x - pl) * (mx <= r.x + r.w + pr) * (my >= r.y - pt) * (my <= r.y + r.h + pb)

fn in_rect(mx: LocalPx, my: ScreenPos, r: IRect):<> bool = in_rect_pad(mx, my, r, 0, 0, 0, 0)

// Dugme (28x24) her yana 2 piksel genis tiklanir.
implement hit_collapse_w(mx, my, sw, left) =
    if left then
        in_rect_pad(mx, my, collapse_irect_l(0), 2, 2, 2, 2)
    else
        in_rect_pad(mx, my, collapse_irect(sw), 2, 2, 2, 2)

implement hit_collapse(mx, my) = hit_collapse_w(mx, my, PANEL_W_PX, false)

// Ton cubugu (16 piksel) imlecle birlikte 4 piksel alta dogru genis tiklanir.
implement hit_hue_w(mx, my, sw) = in_rect_pad(mx, my, hue_irect(0, sw), 0, 0, 0, 4)

implement hit_hue(mx, my) = hit_hue_w(mx, my, PANEL_W_PX)

implement hit_sv_w(mx, my, sw) = in_rect(mx, my, sv_irect(0, sw))

implement hit_sv(mx, my) = hit_sv_w(mx, my, PANEL_W_PX)

implement hit_reset_w(mx, my, sw) = in_rect(mx, my, reset_irect(0, sw))

implement hit_reset(mx, my) = hit_reset_w(mx, my, PANEL_W_PX)

implement hit_swatch(mx, my) = let
    fun loop{i:nat | i <= 12} .<12-i>. (
        i: int(i)
    ):<> [b:bool][k:nat | k < 12; b || k == 0] @(bool(b), int(k)) =
        if i < 12 then
            if in_rect(mx, my, swatch_irect(0, i)) then
                @(true, i)
            else
                loop(i + 1)
        else
            @(false, 0)
in
    loop(0)
end

// Kaydirici satiri: iz (4 piksel) ve basparmak dahil, izin 5 piksel solu/sagi ve 4 piksel ustu/12 piksel alti.
implement hit_slider_w(mx, my, sw) = let
    fun loop{i:nat | i <= 8} .<8-i>. (i: int(i)):<> @(bool, SliderId) =
        if i < 8 then
            if in_rect_pad(mx, my, slider_track_irect(0, sw, i), 5, 4, 5, 12) then
                @(true, slider_id_at(i))
            else
                loop(i + 1)
        else
            @(false, SliderSize())
in
    loop(0)
end

implement hit_slider(mx, my) = hit_slider_w(mx, my, PANEL_W_PX)

implement hit_hex_w(mx, my, sw) = in_rect(mx, my, hex_irect(0))

implement hit_tab_w(mx, my, sw) = let
    fun loop{t:nat | t <= 8} .<8-t>. (t: int(t)):<> @(bool, BrushGroup) =
        if t < 8 then
            if in_rect(mx, my, tab_irect(0, sw, t)) then
                @(true, brush_group_at(t))
            else
                loop(t + 1)
        else
            @(false, GroupClassic())
in
    loop(0)
end

implement hit_tab(mx, my) = hit_tab_w(mx, my, PANEL_W_PX)

// Karo aramasi float->int donusumu yapmaz: tamsayi bolme ve mod ile sutun/satir bulunur; karonun icindeki (50 x 50) nokta
// isabet eder, 4 piksellik aralik bos. Yuva = satir * sutun + sutun (ix_try ile tipli, yuva sayisinin icinde),
// firca indeksi = kaydirma + yuva (sayiyi asarsa isabet yok).
implement hit_brush_row_w(mx, my, sw, ph, scroll, n) = let
    val cols = tile_cols(sw)
    val rows = list_visible(ph)
    val [v:int] vis = list_slots(ph, sw)
    val dx = mx - TILE_X0_PX
    val dy = my - TILE_Y0_PX
in
    if (dx < 0) + (dy < 0) then
        @(false, 0)
    else let
        val col = dx / ROW_PITCH_PX
        val row = dy / ROW_PITCH_PX
        val inside = ((dx % ROW_PITCH_PX) <= TILE_PX) * ((dy % ROW_PITCH_PX) <= TILE_PX) * (col < cols) * (row < rows)
    in
        if inside then let
            val @(ok, slot) = ix_try(mul_cap(row, cols, 0) + col, vis)
            val idx = scroll + slot
        in
            if ok * (idx < n) then @(true, idx) else @(false, 0)
        end else
            @(false, 0)
    end
end

implement hit_brush_row(mx, my, ph, scroll, n) = hit_brush_row_w(mx, my, PANEL_W_PX, ph, scroll, n)

// Liste penceresi (tekerlek): cizilen pencerenin 4 piksel solu/sagi, ustten pencere kenari, alttan panel sonu.
implement hit_brush_window_w(mx, my, sw, sh) = let
    val p = brush_panel_irect(0, sw, sh)
in
    (mx >= p.x - 4) * (mx <= p.x + p.w + 4) * (my >= p.y) * (my < sh)
end

implement hit_brush_window(mx, my, sh) = hit_brush_window_w(mx, my, PANEL_W_PX, sh)

implement hit_floating_toggle(mx, my, win_w) = in_rect(mx, my, toggle_irect(win_w))

// Kenar bolgesi: pencerenin sag 25 pikseli ya da yuzen dugmenin 3 piksel solu / 2 piksel ustu-alti genisletmesi.
implement hit_edge_zone(mx, my, win_w) = let
    val t = toggle_irect(win_w)
in
    (mx >= win_w - 25) || ((mx >= t.x - 3) * (my >= t.y - 2) * (my <= t.y + t.h + 2))
end

// Iz genisligi sw - 40 pozitif degilse (sw < 41; dock en az 250) oran 0.
implement track_ratio_w(mx, sw) = let
    val tw = sw - TRACK_MARGIN_PX
in
    if tw > 0 then
        nzf_div(f_sub(int2float_exact(mx), (hue_rect(0.0f, int2float_exact(sw))).x), posf_of_pos(tw))
    else
        0.0f
end

implement track_ratio(mx) = track_ratio_w(mx, PANEL_W_PX)

implement track_frac_w(mx, sw) = f_clamp(track_ratio_w(mx, sw), 0.0f, 1.0f)

implement track_frac(mx) = track_frac_w(mx, PANEL_W_PX)

implement sv_value_at(my) =
    f_clamp(
        f_sub(
            1.0f,
            nzf_div(f_sub(int2float_exact(my), (sv_rect(0.0f, panel_w())).y), posf_of_pos(SV_H_PX))
        ),
        0.0f,
        1.0f
    )

implement toggle_window_open(dt) = d_gte(dt, 0.0) && d_lte(dt, 1.0)

implement toggle_alpha(dt) =
    g0float2float_double_float(
        if d_gt(dt, 0.7) then
            dlit_div(d_sub(1.0, dt), FL_0_3())
        else
            1.0
    )

// ===================== Ayar dugmesi ve ayarlar penceresi =====================
#define SET_W_PX 560
#define SET_H_PX 300

fn gear_irect(gx: Anchor):<> IRect = irect(gx, 10, 28, 24)

implement gear_rect(gx) = let
    val r = gear_irect(0)
in
    rect(f_add(gx, int2float_exact(r.x)), fy(r.y), fy(r.w), fy(r.h))
end

implement hit_gear(mx, my, gx) = in_rect_pad(mx, my, gear_irect(gx), 2, 2, 2, 2)

implement settings_origin(ext, size) =
    if ext > size then
        (ext - size) / 2
    else
        0

// Ayarlar penceresi parcalari (pencere koklu). Tum duz dugmeler 80 x 24, liste satirlari 140 x 24, hex alani 110 x 24.
fn set_irect(p: SetPart, ox: Anchor, oy: Anchor):<> IRect =
    case+ p of
    | SpPanel() => irect(ox, oy, SET_W_PX, SET_H_PX)
    | SpClose() => irect(ox + 464, oy + 10, 80, 24)
    | SpNav0() => irect(ox + 16, oy + 56, 140, 24)
    | SpNav1() => irect(ox + 16, oy + 84, 140, 24)
    | SpRule() => irect(ox + 170, oy + 56, 1, 228)
    | SpDockL() => irect(ox + 366, oy + 64, 80, 24)
    | SpDockR() => irect(ox + 456, oy + 64, 80, 24)
    | SpHue() => irect(ox + 184, oy + 92, 350, 16)
    | SpSv() => irect(ox + 184, oy + 118, 240, 90)
    | SpPreview() => irect(ox + 440, oy + 118, 94, 50)
    | SpHex() => irect(ox + 184, oy + 220, 110, 24)

implement set_rect(p, ox, oy) = let
    val r = set_irect(p, 0, 0)
in
    rect(fx(ox, r.x), fx(oy, r.y), fy(r.w), fy(r.h))
end

implement settings_hit(mx, my, win_w, win_h, page) = let
    val ox = settings_origin(win_w, SET_W_PX)
    val oy = settings_origin(win_h, SET_H_PX)
in
    if in_rect(mx, my, set_irect(SpClose(), ox, oy)) then
        SetHitClose()
    else if in_rect(mx, my, set_irect(SpNav0(), ox, oy)) then
        SetHitNav0()
    else if in_rect(mx, my, set_irect(SpNav1(), ox, oy)) then
        SetHitNav1()
    else if page = 0 then (
        if in_rect(mx, my, set_irect(SpDockL(), ox, oy)) then
            SetHitDockL()
        else if in_rect(mx, my, set_irect(SpDockR(), ox, oy)) then
            SetHitDockR()
        else if in_rect(mx, my, set_irect(SpPanel(), ox, oy)) then
            SetHitPanel()
        else
            SetHitNone()
    ) else (
        if in_rect_pad(mx, my, set_irect(SpHue(), ox, oy), 0, 0, 0, 4) then
            SetHitHue()
        else if in_rect(mx, my, set_irect(SpSv(), ox, oy)) then
            SetHitSv()
        else if in_rect(mx, my, set_irect(SpHex(), ox, oy)) then
            SetHitHex()
        else if in_rect(mx, my, set_irect(SpPanel(), ox, oy)) then
            SetHitPanel()
        else
            SetHitNone()
    )
end

implement set_hue_frac(mx, win_w) = let
    val r = set_irect(SpHue(), settings_origin(win_w, SET_W_PX), 0)
in
    f_clamp(nzf_div(int2float_exact(mx - r.x), posf_of_pos(350)), 0.0f, 1.0f)
end

implement set_sv_s(mx, win_w) = let
    val r = set_irect(SpSv(), settings_origin(win_w, SET_W_PX), 0)
in
    f_clamp(nzf_div(int2float_exact(mx - r.x), posf_of_pos(240)), 0.0f, 1.0f)
end

implement set_sv_v(my, win_h) = let
    val r = set_irect(SpSv(), 0, settings_origin(win_h, SET_H_PX))
in
    f_clamp(f_sub(1.0f, nzf_div(int2float_exact(my - r.y), posf_of_pos(90))), 0.0f, 1.0f)
end
