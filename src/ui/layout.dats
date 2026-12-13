// src/ui/layout.dats
// Kenar cubugu yerlesimi ve isabet testleri (SAF: durum okumaz/yazmaz, GL cagirmaz; yuz ui/layout.sats).
// Yerlesim sabitleri yalniz bu dosyadadir. Kayan sabitler piksel tamsayilaridir; panel kokeni (sx), genisligi (sw)
// ve yuksekligi (sh) uygulamada tamsayidan (i2f) gelir ve |deger| < 2^24 oldugundan bu islevlerdeki toplama/cikarma
// tam (yuvarlamasiz) yapilir: isabet testinin panel yerel geometrisi cizimin geometrisiyle ayni islevden gelir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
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
#define LIST_TOP_PX 568
#define ROW_PITCH_PX 18
// Liste alti boslugu (list_visible: (sh - (LIST_TOP_PX + LIST_BOTTOM_PX)) / ROW_PITCH_PX).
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
fn panel_w():<> float = g0int2float(PANEL_W_PX)

fn hit_track_w():<> int(210) = PANEL_W_PX - TRACK_MARGIN_PX

fn track_inner(sw: float):<> float = f_sub(sw, g0int2float(TRACK_MARGIN_PX))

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
fn fx(a: float, o: LPx):<> float = f_add(a, g0int2float(o))

fn fy(o: LPx):<> float = g0int2float(o)

fn swatch_irect{i:nat | i < 12}(ox: Anchor, i: int(i)):<> IRect =
    irect(ox + (75 + (i % 6) * 27), 55 + (i / 6) * 25, 22, 20)

fn collapse_irect(right: Anchor):<> IRect = irect(right - 38, 10, 28, 24)

fn hue_irect(ox: Anchor, sw: Anchor):<> IRect = irect(ox + 20, 115, sw - TRACK_MARGIN_PX, 16)

fn sv_irect(ox: Anchor, sw: Anchor):<> IRect = irect(ox + 20, 145, sw - TRACK_MARGIN_PX, SV_H_PX)

fn slider_row_iy{i:nat | i < 8}(i: int(i)):<> [k:int | k == 242 + 30 * i] int(k) = 242 + i * 30

fn slider_track_irect{i:nat | i < 8}(ox: Anchor, sw: Anchor, i: int(i)):<> IRect =
    irect(ox + 20, slider_row_iy(i) + 12, sw - TRACK_MARGIN_PX, 4)

fn brush_panel_irect(ox: Anchor, sw: Anchor, sh: Anchor):<> IRect =
    irect(ox + 12, 488, sw - 24, sh - (488 + 8))

fn reset_irect(ox: Anchor):<> IRect = irect(ox + 168, 492, 66, 22)

fn tab_irect{t:nat | t < 8}(ox: Anchor, t: int(t)):<> IRect =
    irect(ox + (16 + (t % 4) * 54), 516 + (t / 4) * 26, 50, 22)

fn brush_row_irect{r:nat | r <= 3610}(ox: Anchor, row: int(r)):<> IRect =
    irect(ox + 16, LIST_TOP_PX + row * ROW_PITCH_PX, 218, 16)

fn toggle_irect(win_w: Anchor):<> IRect = irect(win_w - 42, 10, 34, 30)

implement current_color_rect(ox) = rect(f_add(ox, 20.0f), 55.0f, 45.0f, 45.0f)

implement swatch_rect{i}(ox, i) = let
    val r = swatch_irect(0, i)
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

implement sv_rule_rect(ox, sw) = rect(f_add(ox, 20.0f), 235.0f, track_inner(sw), 1.0f)

implement slider_row_y{i}(i) = fy(slider_row_iy(i))

implement slider_track_rect{i}(ox, sw, i) = let
    val r = slider_track_irect(0, 0, i)
in
    rect(fx(ox, r.x), fy(r.y), fx(sw, r.w), fy(r.h))
end

implement slider_value_x(ox, sw) = f_sub(f_add(ox, sw), 60.0f)

implement brush_panel_rect(ox, sw, sh) = let
    val r = brush_panel_irect(0, 0, 0)
in
    rect(fx(ox, r.x), fy(r.y), fx(sw, r.w), fx(sh, r.h))
end

implement reset_rect(ox) = let
    val r = reset_irect(0)
in
    rect(fx(ox, r.x), fy(r.y), fy(r.w), fy(r.h))
end

implement tab_rect{t}(ox, t) = let
    val r = tab_irect(0, t)
in
    rect(fx(ox, r.x), fy(r.y), fy(r.w), fy(r.h))
end

implement brush_row_rect{r}(ox, row) = let
    val q = brush_row_irect(0, row)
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
implement list_visible(sh) =
    if sh >= LIST_TOP_PX + LIST_BOTTOM_PX + ROW_PITCH_PX then
        (sh - (LIST_TOP_PX + LIST_BOTTOM_PX)) / ROW_PITCH_PX
    else
        1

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
implement hit_collapse(mx, my) = in_rect_pad(mx, my, collapse_irect(PANEL_W_PX), 2, 2, 2, 2)

// Ton cubugu (16 piksel) imlecle birlikte 4 piksel alta dogru genis tiklanir.
implement hit_hue(mx, my) = in_rect_pad(mx, my, hue_irect(0, PANEL_W_PX), 0, 0, 0, 4)

implement hit_sv(mx, my) = in_rect(mx, my, sv_irect(0, PANEL_W_PX))

implement hit_reset(mx, my) = in_rect(mx, my, reset_irect(0))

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
implement hit_slider(mx, my) = let
    fun loop{i:nat | i <= 8} .<8-i>. (i: int(i)):<> @(bool, SliderId) =
        if i < 8 then
            if in_rect_pad(mx, my, slider_track_irect(0, PANEL_W_PX, i), 5, 4, 5, 12) then
                @(true, slider_id_at(i))
            else
                loop(i + 1)
        else
            @(false, SliderSize())
in
    loop(0)
end

implement hit_tab(mx, my) = let
    fun loop{t:nat | t <= 8} .<8-t>. (t: int(t)):<> @(bool, BrushGroup) =
        if t < 8 then
            if in_rect(mx, my, tab_irect(0, t)) then
                @(true, brush_group_at(t))
            else
                loop(t + 1)
        else
            @(false, GroupClassic())
in
    loop(0)
end

// Satir arama float->int donusumu yapmaz: k, [0, vis) icinde my < ust + (k + 1) * adim olan en kucuk satirdir
// (tamsayi imleckle ayni dongu; satir adimi 18).
implement hit_brush_row(mx, my, ph, scroll, n) = let
    val first = brush_row_irect(0, 0)
    val panel = brush_panel_irect(0, PANEL_W_PX, ph)
    val [v:int] vis = list_visible(ph)

    fun row_at{k:nat | k <= v} .<v-k>. (
        k: int(k)
    ):<> [b:bool][r:nat | r < v; b || r == 0] @(bool(b), int(r)) =
        if k < vis then
            if my < (brush_row_irect(0, k + 1)).y then
                @(true, k)
            else
                row_at(k + 1)
        else
            @(false, 0)
in
    if not((mx >= first.x) * (mx <= first.x + first.w) * (my >= first.y) * (my < panel.y + panel.h))
    then
        @(false, 0)
    else let
        val @(found, k) = row_at(0)
        // kaydirma <= BRUSH_LIST_MAX ve k < LIST_VISIBLE_MAX: toplam tasmasiz (tipte kanitli)
        val idx = scroll + k
    in
        if found * (idx < n) then
            @(true, idx)
        else
            @(false, 0)
    end
end

// Liste penceresi (tekerlek): cizilen pencerenin 4 piksel solu/sagi, ustten pencere kenari, alttan panel sonu.
implement hit_brush_window(mx, my, sh) = let
    val p = brush_panel_irect(0, PANEL_W_PX, sh)
in
    (mx >= p.x - 4) * (mx <= p.x + p.w + 4) * (my >= p.y) * (my < sh)
end

implement hit_floating_toggle(mx, my, win_w) = in_rect(mx, my, toggle_irect(win_w))

// Kenar bolgesi: pencerenin sag 25 pikseli ya da yuzen dugmenin 3 piksel solu / 2 piksel ustu-alti genisletmesi.
implement hit_edge_zone(mx, my, win_w) = let
    val t = toggle_irect(win_w)
in
    (mx >= win_w - 25) || ((mx >= t.x - 3) * (my >= t.y - 2) * (my <= t.y + t.h + 2))
end

implement track_ratio(mx) =
    nzf_div(f_sub(g0int2float(mx), (hue_rect(0.0f, panel_w())).x), posf_of_pos(hit_track_w()))

implement track_frac(mx) = f_clamp(track_ratio(mx), 0.0f, 1.0f)

implement sv_value_at(my) =
    f_clamp(
        f_sub(
            1.0f,
            nzf_div(f_sub(g0int2float(my), (sv_rect(0.0f, panel_w())).y), posf_of_pos(SV_H_PX))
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
