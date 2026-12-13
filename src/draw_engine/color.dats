#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
staload "draw_engine/color.sats"
staload "sys/nzfloat.sats"

// --- Renk Uzayı Dönüşümleri (RGB <-> HSV) (Pür ATS2) ---

fn f_add(a: float, b: float):<> float = g0float_add_float(a, b)

fn f_sub(a: float, b: float):<> float = g0float_sub_float(a, b)

fn f_mul(a: float, b: float):<> float = g0float_mul_float(a, b)

fn f_lt(a: float, b: float):<> bool = g0float_lt_float(a, b)

fn f_gt(a: float, b: float):<> bool = g0float_gt_float(a, b)

fn f_gte(a: float, b: float):<> bool = g0float_gte_float(a, b)

// HSV sektoru (renk carki 6 dilim); i = floor(6h) (hue_floor, tipte [0, 6)) bu tabloya cevrilir.
datatype Sector =
      Sec0
    | Sec1
    | Sec2
    | Sec3
    | Sec4
    | Sec5

// Ters tablo (indeks -> varyant) dosya duzeyinde degil yigin dizisidir: tahsis yok (G25), her cagrida kurulur.
fn sector_tab_at(k: natLt(6)):<> Sector = let
    var tab = @[@{v = Sector}][6] (
        @{v = Sec0()},
        @{v = Sec1()},
        @{v = Sec2()},
        @{v = Sec3()},
        @{v = Sec4()},
        @{v = Sec5()}
    )
    val e = tab[k]
in
    e.v
end

fn sector_rgb(k: Sector, v: float, p: float, q: float, t: float):<> @(float, float, float) =
    case+ k of
    | Sec0() => @(v, t, p)
    | Sec1() => @(q, v, p)
    | Sec2() => @(p, v, t)
    | Sec3() => @(p, q, v)
    | Sec4() => @(t, p, v)
    | Sec5() => @(v, p, q)

// Ton altiligi: tipte [0, 6) olan toplam bir fonksiyondur; float->int donusumu ve olumcul "aralik disi" dali yoktur.
// Sozlesme h in [0, 1] (motor: helpers.dats engine_hsv_to_rgb tonu [0, 1)'e indirger; arayuz kaydiricilari [0, 1]
// verir) ve hh >= 6 asagida 0'a doner, yani hh in [0, 6): orada sonuc floor(hh)'dir (eski g0float2int ile bit bit
// ayni). Sozlesme disi girdinin toplam uzantisi: h < 0 dilim 0'a, NaN dilim 5'e duser; NaN'da ff = NaN oldugundan
// sonuc NaN'dir (tanimsiz C donusumu yok, NaN yayilir).
fn hue_floor(hh: float):<> [i:nat | i < 6] int(i) =
    if hh < 1.0f then
        0
    else if hh < 2.0f then
        1
    else if hh < 3.0f then
        2
    else if hh < 4.0f then
        3
    else if hh < 5.0f then
        4
    else
        5

// HSV -> RGB Donusumu (h, s, v in [0,1])
implement hsv_to_rgb(h, s, v) =
    if s <= 0.0f then
        @(v, v, v)
    else let
        val hh_raw = f_mul(h, 6.0f)
        val hh = if hh_raw >= 6.0f then 0.0f else hh_raw
        val i = hue_floor(hh)
        val ff = f_sub(hh, int2float_exact(i))
        val p = f_mul(v, f_sub(1.0f, s))
        val q = f_mul(v, f_sub(1.0f, f_mul(s, ff)))
        val t = f_mul(v, f_sub(1.0f, f_mul(s, f_sub(1.0f, ff))))
    in
        sector_rgb(sector_tab_at(i), v, p, q, t)
    end

// RGB -> HSV Dönüşümü
// delta >= 0.00001 (ya da NaN): tipte (rgb_to_hsv'nin `delta < 0.00001` korumasi posf_lt_test ile kurar).
fn hue_sextant(r: float, g: float, b: float, max_val: float, delta: NzF(1)):<> float =
    if f_gte(r, max_val) then
        nzf_div(f_sub(g, b), delta)
    else if f_gte(g, max_val) then
        f_add(2.0f, nzf_div(f_sub(b, r), delta))
    else
        f_add(4.0f, nzf_div(f_sub(r, g), delta))

fn hue_unit(r: float, g: float, b: float, max_val: float, delta: NzF(1)):<> float = let
    val h_deg = f_mul(hue_sextant(r, g, b, max_val, delta), 60.0f)
    val h_norm =
        if f_lt(h_deg, 0.0f) then
            f_add(h_deg, 360.0f)
        else
            h_deg
in
    nzf_div(h_norm, posf_lit(FL_360()))
end

implement rgb_to_hsv(r, g, b) = let
    val max_rg = if f_gt(r, g) then r else g
    val max_val = if f_gt(max_rg, b) then max_rg else b
    val min_rg = if f_lt(r, g) then r else g
    val min_val = if f_lt(min_rg, b) then min_rg else b
    val delta = f_sub(max_val, min_val)
    val v = max_val
    val @(grey, delta_p) = posf_lt_test(delta, FL_1e_5())
in
    if grey then
        @(0.0f, 0.0f, v)
    else let
        val @(lit, max_p) = posf_gt_test(max_val, FL_0())
        val s = if lit then nzf_div(delta, max_p) else 0.0f
        val h = hue_unit(r, g, b, max_val, delta_p)
    in
        @(h, s, v)
    end
end
