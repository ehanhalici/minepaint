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
staload "sys/libc.sats"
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

// Her yana d piksel genisletilmis dikdortgen (isabet bolgesi cizilen dugmeden genis).
fn inflate(r: Rect, d: float):<> Rect =
    rect(f_sub(r.x, d), f_sub(r.y, d), f_add(r.w, f_add(d, d)), f_add(r.h, f_add(d, d)))

// Isabet testinin panel genisligi (kayan) ve iz genisligi: 250 - 40 = 210 derleme zamaninda denetlenir.
fn panel_w():<> float = g0int2float(PANEL_W_PX)

fn hit_track_w():<> int(210) = PANEL_W_PX - TRACK_MARGIN_PX

fn track_inner(sw: float):<> float = f_sub(sw, g0int2float(TRACK_MARGIN_PX))

// ===================== Dikdortgenler =====================

implement current_color_rect(ox) = rect(f_add(ox, 20.0f), 55.0f, 45.0f, 45.0f)

implement swatch_rect{i}(ox, i) =
    rect(
        f_add(ox, f_add(75.0f, f_mul(g0int2float(i % 6), 27.0f))),
        f_add(55.0f, f_mul(g0int2float(i / 6), 25.0f)),
        22.0f,
        20.0f
    )

implement collapse_rect(right) = rect(f_sub(right, 38.0f), 10.0f, 28.0f, 24.0f)

implement header_rule_rect(ox, sw) = rect(f_add(ox, 20.0f), 42.0f, track_inner(sw), 1.0f)

implement hue_rect(ox, sw) = rect(f_add(ox, 20.0f), 115.0f, track_inner(sw), 16.0f)

implement sv_rect(ox, sw) = rect(f_add(ox, 20.0f), 145.0f, track_inner(sw), g0int2float(SV_H_PX))

implement sv_rule_rect(ox, sw) = rect(f_add(ox, 20.0f), 235.0f, track_inner(sw), 1.0f)

implement slider_row_y{i}(i) = f_add(242.0f, f_mul(g0int2float(i), 30.0f))

implement slider_track_rect{i}(ox, sw, i) =
    rect(f_add(ox, 20.0f), f_add(slider_row_y(i), 12.0f), track_inner(sw), 4.0f)

implement slider_value_x(ox, sw) = f_sub(f_add(ox, sw), 60.0f)

implement brush_panel_rect(ox, sw, sh) = let
    val y = 488.0f
in
    rect(f_add(ox, 12.0f), y, f_sub(sw, 24.0f), f_sub(sh, f_add(y, 8.0f)))
end

implement reset_rect(ox) = rect(f_add(ox, 168.0f), 492.0f, 66.0f, 22.0f)

implement tab_rect{t}(ox, t) =
    rect(
        f_add(ox, f_add(16.0f, f_mul(g0int2float(t % 4), 54.0f))),
        f_add(516.0f, f_mul(g0int2float(t / 4), 26.0f)),
        50.0f,
        22.0f
    )

implement brush_row_rect{r}(ox, row) =
    rect(
        f_add(ox, 16.0f),
        f_add(g0int2float(LIST_TOP_PX), f_mul(g0int2float(row), g0int2float(ROW_PITCH_PX))),
        218.0f,
        16.0f
    )

implement toggle_rect(win_w) = rect(f_sub(win_w, 42.0f), 10.0f, 34.0f, 30.0f)

implement circle_vertex{i}(cx, cy, radius, i) = let
    // Dilim sayisi derleme zamani sabitidir (int(20)); olcu tipten cikar, calisma zamani denetimi yok.
    val segs: int(20) = 20
    val PI = 3.14159265f
    val theta = nzf_div(f_mul(f_mul(2.0f, PI), g0int2float(i)), posf_of_pos(segs))
in
    @(f_add(cx, f_mul(radius, cosf(theta))), f_add(cy, f_mul(radius, sinf(theta))))
end

// Panel yuksekligi tamsayidir: satir sayisi tamsayi bolmeyle bulunur, float donusumu yok. Bir satirlik yer yoksa
// (sh < ust + alt bosluk + satir adimi, eski `(sh - 578) / 18 < 1` dali) yerlesim politikasi geregi liste basligi
// altinda yine bir satir ayrilir. Bolunen dalda dogal, bolen sabit: bolum tipte [1, LIST_VISIBLE_MAX].
implement list_visible(sh) =
    if sh >= LIST_TOP_PX + LIST_BOTTOM_PX + ROW_PITCH_PX then
        (sh - (LIST_TOP_PX + LIST_BOTTOM_PX)) / ROW_PITCH_PX
    else
        1

// ===================== Isabet testleri =====================

// Kapali dikdortgen [x, x+w] x [y, y+h] isabeti.
implement in_rect(mx, my, r) =
    (mx >= r.x) * (mx <= f_add(r.x, r.w)) * (my >= r.y) * (my <= f_add(r.y, r.h))

// Dugme (28x24) her yana 2 piksel genis tiklanir.
implement hit_collapse(mx, my) = in_rect(mx, my, inflate(collapse_rect(panel_w()), 2.0f))

// Ton cubugu (16 piksel) imlecle birlikte 4 piksel alta dogru genis tiklanir.
implement hit_hue(mx, my) = let
    val r = hue_rect(0.0f, panel_w())
in
    in_rect(mx, my, rect(r.x, r.y, r.w, f_add(r.h, 4.0f)))
end

implement hit_sv(mx, my) = in_rect(mx, my, sv_rect(0.0f, panel_w()))

implement hit_reset(mx, my) = in_rect(mx, my, reset_rect(0.0f))

implement hit_swatch(mx, my) = let
    fun loop{i:nat | i <= 12} .<12-i>. (i: int(i)):<> @(bool, [k:nat | k < 12] int(k)) =
        if i < 12 then
            if in_rect(mx, my, swatch_rect(0.0f, i)) then
                @(true, i)
            else
                loop(i + 1)
        else
            @(false, 0)
in
    loop(0)
end

// Kaydirici satiri: iz (4 piksel) ve basparmak dahil, izin 5 piksel solu/sagi ve 4 piksel ustu/12 piksel alti.
fn slider_hit_rect{i:nat | i < 8}(i: int(i)):<> Rect = let
    val t = slider_track_rect(0.0f, panel_w(), i)
in
    rect(f_sub(t.x, 5.0f), f_sub(t.y, 4.0f), f_add(t.w, 10.0f), 20.0f)
end

implement hit_slider(mx, my) = let
    fun loop{i:nat | i <= 8} .<8-i>. (i: int(i)):<> @(bool, SliderId) =
        if i < 8 then
            if in_rect(mx, my, slider_hit_rect(i)) then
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
            if in_rect(mx, my, tab_rect(0.0f, t)) then
                @(true, brush_group_at(t))
            else
                loop(t + 1)
        else
            @(false, GroupClassic())
in
    loop(0)
end

// Satir arama float->int donusumu yapmaz: k, [0, vis) icinde my < ust + (k + 1) * adim olan en kucuk satirdir
// (my >= ust iken trunc((my - ust) / adim) ile ayni; sonlu my icin bolme bir sonraki tamsayiya yuvarlanamaz).
implement hit_brush_row(mx, my, ph, scroll, n) = let
    val first = brush_row_rect(0.0f, 0)
    val panel = brush_panel_rect(0.0f, panel_w(), g0int2float(ph))
    val [v:int] vis = list_visible(ph)

    fun row_at{k:nat | k <= v} .<v-k>. (k: int(k)):<> @(bool, [r:nat | r < v] int(r)) =
        if k < vis then
            if f_lt(my, (brush_row_rect(0.0f, k + 1)).y) then
                @(true, k)
            else
                row_at(k + 1)
        else
            @(false, 0)
in
    if not((mx >= first.x)
        * (mx <= f_add(first.x, first.w))
        * (my >= first.y)
        * f_lt(my, f_add(panel.y, panel.h)))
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
    val p = brush_panel_rect(0.0f, panel_w(), sh)
in
    (mx >= f_sub(p.x, 4.0f)) * (mx <= f_add(f_add(p.x, p.w), 4.0f)) * (my >= p.y) * f_lt(my, sh)
end

implement hit_floating_toggle(mx, my, win_w) = in_rect(mx, my, toggle_rect(win_w))

// Kenar bolgesi: pencerenin sag 25 pikseli ya da yuzen dugmenin 3 piksel solu / 2 piksel ustu-alti genisletmesi.
implement hit_edge_zone(mx, my, win_w) = let
    val t = toggle_rect(win_w)
in
    f_gte(mx, f_sub(win_w, 25.0f))
        || ((mx >= f_sub(t.x, 3.0f))
            * (my >= f_sub(t.y, 2.0f))
            * (my <= f_add(f_add(t.y, t.h), 2.0f)))
end

implement track_ratio(mx) =
    nzf_div(f_sub(mx, (hue_rect(0.0f, panel_w())).x), posf_of_pos(hit_track_w()))

implement track_frac(mx) = f_clamp(track_ratio(mx), 0.0f, 1.0f)

implement sv_value_at(my) =
    f_clamp(
        f_sub(1.0f, nzf_div(f_sub(my, (sv_rect(0.0f, panel_w())).y), posf_of_pos(SV_H_PX))),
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
