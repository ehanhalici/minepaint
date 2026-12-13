// src/sys/nzfloat.dats
// NzF(s)'nin TEK gerceklemesi ve kurucularinin govdeleri (yuz ve degismez: sys/nzfloat.sats). Her govde, yerine
// gectigi cagri yeri ifadesinin aynisidir (ayni karsilastirma yonu, ayni islem sirasi, ayni literal); bu yuzden
// cikti bit bit ayni kalir (tests/engine, tests/canvas, tests/ui altin izleri).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/fmath.sats"
staload "sys/nzfloat.sats"

// NzF(s) = float. Degismez (x bu float): s >= 0 -> x != +-0 ya da NaN; s >= 1 -> ayrica ~(x <= 0);
// s >= 2 -> ayrica ~(x < 1). Asagidaki her kurucu degismezi yalniz kendi karsilastirmasi ve IEEE olgulari
// (nzfloat.sats (a)-(e)) ile kurar; literal degerlerinin isaret/sirasi FLit statik indeksindedir ve metin <-> indeks
// baglantisi kural kapisinca (G03f) denetlenir. s = ~1: 0 <= x <= 1 ya da NaN; s = ~2: x >= 0 ya da NaN.
// INDIRGENEMEZ: ATS statikleri kayan nokta degerlerini bilmez (float'in statik indeksi yoktur); bir float olgusunu
// tipe yazmanin tek yolu, olguyu kuran karsilastirmayi tek sahipte yapan soyut bir tiptir ve soyut tip ATS'te
// yalniz assume ile gerceklenir. Olgularin dogrulugu IEEE-754 binary32 anlamina (nzfloat.sats (a)-(e)) dayanir.
assume NzF(s:int) = float

implement flit_val(l) =
    case+ l of
    | FL_m2() => ~2.0f
    | FL_m1_8() => ~1.8f
    | FL_0() => 0.0f
    | FL_1e_6() => 0.000001f
    | FL_1e_5() => 0.00001f
    | FL_1e_4() => 0.0001f
    | FL_0_001() => 0.001f
    | FL_0_01() => 0.01f
    | FL_0_02() => 0.02f
    | FL_0_2() => 0.2f
    | FL_0_3() => 0.3f
    | FL_1() => 1.0f
    | FL_1_8() => 1.8f
    | FL_2() => 2.0f
    | FL_3_14159265() => 3.14159265f
    | FL_6() => 6.0f
    | FL_10() => 10.0f
    | FL_16() => 16.0f
    | FL_25() => 25.0f
    | FL_36() => 36.0f
    | FL_45() => 45.0f
    | FL_50() => 50.0f
    | FL_360() => 360.0f
    | FL_1000() => 1000.0f
    | FL_1024() => 1024.0f
    | FL_1000000() => 1000000.0f

// Ayni tablonun double literalleri: her kolun metni flit_val kolunun `f` soneksiz halidir (G03f).
fn flit_dval{n,d:int}(l: FLit(n, d)):<> double =
    case+ l of
    | FL_m2() => ~2.0
    | FL_m1_8() => ~1.8
    | FL_0() => 0.0
    | FL_1e_6() => 0.000001
    | FL_1e_5() => 0.00001
    | FL_1e_4() => 0.0001
    | FL_0_001() => 0.001
    | FL_0_01() => 0.01
    | FL_0_02() => 0.02
    | FL_0_2() => 0.2
    | FL_0_3() => 0.3
    | FL_1() => 1.0
    | FL_1_8() => 1.8
    | FL_2() => 2.0
    | FL_3_14159265() => 3.14159265
    | FL_6() => 6.0
    | FL_10() => 10.0
    | FL_16() => 16.0
    | FL_25() => 25.0
    | FL_36() => 36.0
    | FL_45() => 45.0
    | FL_50() => 50.0
    | FL_360() => 360.0
    | FL_1000() => 1000.0
    | FL_1024() => 1024.0
    | FL_1000000() => 1000000.0

// Kayan bolmenin kanitli ilkelleri prelude'un `atspre_g0float_div_*` C islevlerine DOGRUDAN baglanir. Bu dosyanin
// disinda uretilen C'de kayan bolme olmadigini scripts/check_tailcall.py T004 denetler (baglama kapisi yoktur).
// Kosul (bolen sifir degil) C'de denetlenmez; bu dosyadaki her cagri yeri onu tipte (NzF(s), s >= 0; FLit(n, d), n > 0)
// ya da hemen onceki karsilastirmada kurar.
extern fun mp_nzf_div_float(a: float, b: float):<> float = "mac#atspre_g0float_div_float"
extern fun mp_nzf_div_double(a: double, b: double):<> double = "mac#atspre_g0float_div_double"

implement nzf_val(x) = x

// Bolen NzF: sifir degil (tipin degismezi).
implement nzf_div{s}(a, b) = let
    val dv: NzF(s) = b
in
    mp_nzf_div_float(a, dv)
end

// Bolen pozitif literal (n > 0, metin G03f'te).
implement dlit_div(a, l) = mp_nzf_div_double(a, flit_dval(l))

// Uc kol: range <= 0 (bolen 1.0), range > 0 (bolen range), ikisi de yanlis (NaN: bolen range, NaN != 0).
implement dbl_range_div(num, range) =
    if g0float_lte(range, 0.0) then
        @(RangeNonPos(), mp_nzf_div_double(num, flit_dval(FL_1())))
    else if g0float_gt(range, 0.0) then
        @(RangePos(), mp_nzf_div_double(num, range))
    else
        @(RangeNaN(), mp_nzf_div_double(num, range))

implement posf_lit(l) = flit_val(l)

// 1 <= n <= 2^24: binary32 donusumu kesin, sonuc n >= 1.
implement posf_of_pos(n) = g0int2float_int_float(n)

// x < lo -> lo (> 0); degilse x >= lo > 0 ya da NaN.
implement posf_floor(x, lo) = let
    val k = flit_val(lo)
in
    (* clamp: tip kurucusu; cagiranin bugunku alt siniri (floor_f / wheel_zoom), ret anlami yok *)
    if x < k then k else x
end

// x < 1 -> 1; degilse x >= 1 ya da NaN.
implement geone_floor(x) = let
    val k = flit_val(FL_1())
in
    (* clamp: tip kurucusu; opaque_linearized'in dabs_per_pixel >= 1 alt siniri *)
    if x < k then k else x
end

// x > hi -> hi (> 0); degilse x zaten pozitif ya da NaN.
implement posf_cap(x, hi) = let
    val k = flit_val(hi)
in
    (* clamp: tip kurucusu; wheel_zoom ust siniri *)
    if x > k then k else x
end

// x < lo -> lo; x > hi -> hi; degilse x >= lo > 0 ya da NaN.
implement posf_clamp(x, lo, hi) = let
    val kl = flit_val(lo)
in
    (* clamp: tip kurucusu; libmypaint ACTUAL_RADIUS_MIN *)
    if x < kl then
        kl
    else let
        val kh = flit_val(hi)
    in
        (* clamp: tip kurucusu; libmypaint ACTUAL_RADIUS_MAX *)
        if x > kh then kh else x
    end
end

// lo < hi (statik) ve binary32 sirasi korunur (G03f) -> hi - lo > 0 (olgu (b)).
implement posf_span(lo, hi) = g0float_sub(flit_val(hi), flit_val(lo))

// x < 0 -> +0; x > 1 -> 1; degilse 0 <= x <= 1 (karsilastirmalar yanlis: -0 ya da [0, 1]) ya da NaN.
implement unitf_clamp(x) = let
    val lo = flit_val(FL_0())
    val hi = flit_val(FL_1())
in
    (* clamp: tip kurucusu; libmypaint birim kirpmasi (sertlik, opaklik, renk doygunlugu/parlakligi, palet kanali) *)
    if x < lo then lo else if x > hi then hi else x
end

// x < 0 -> +0; degilse ~(x < 0): x >= 0 (-0 dahil) ya da NaN.
implement nnf_floor0(x) = let
    val lo = flit_val(FL_0())
in
    (* clamp: tip kurucusu; libmypaint negatif olmayan nicelik kirpmasi *)
    if x < lo then lo else x
end

// 0 <= h <= 1 -> 0 <= 1 - h <= 1 ya da NaN.
implement unitf_compl(h) = g0float_sub(flit_val(FL_1()), h)

// d >= 1 -> 0 <= 1 / d <= 1 ya da NaN; bolen sifir degil.
implement unitf_recip(d) = mp_nzf_div_float(flit_val(FL_1()), d)

// den >= 1: bolen sifir degil; aksi kolda bolen 1.0.
implement dbl_div_ge1(num, den) =
    if den >= 1.0 then
        mp_nzf_div_double(num, den)
    else
        mp_nzf_div_double(num, 1.0)

// x <= 0 -> 0 - x >= +0; degilse x > 0 ya da NaN (fm_fabsf govdesi, sys/fmath.dats).
implement nnf_abs(x) = fm_fabsf(x)

// l > 0, x >= 0 ya da NaN -> l + x >= l > 0 ya da NaN.
implement posf_lit_plus(l, x) = g0float_add(flit_val(l), x)

// a > 0, b > 0 (ya da NaN) -> a / b >= +0 ya da NaN; bolen sifir degil.
implement posf_ratio(a, b) = mp_nzf_div_float(a, b)

// 0 <= h <= 1 -> 0 <= 1 - h <= 1 (olgu (c), uc noktalar kesin); y = ((1 - h) * r) / 2 <= yuvarla(r / 2) < r
// (olgu (c); r > 0); r - y > 0 (olgu (b)). r ya da h NaN (ya da r = +inf, h = 1: 0 * inf) -> NaN.
implement posf_aa_opt(r, h) =
    g0float_sub(r, mp_nzf_div_float(g0float_mul(g0float_sub(1.0f, h), r), flit_val(FL_2())))

// m > 0 -> m / 2 >= +0 (olgu (c)); a > 0 -> a + m / 2 >= a > 0 (olgu (c)) ya da NaN.
implement posf_plus_half(a, m) = let
    val half = mp_nzf_div_float(m, flit_val(FL_2()))
in
    @(half, g0float_add(a, half))
end

// x >= 1 -> x - 1 >= +0 (olgu (c)); a > 0 -> a * (x - 1) >= +0 ya da NaN (olgu (d)); 1 + o >= 1 (olgu (e)).
implement geone_affine(a, x) = g0float_add(1.0f, g0float_mul(a, g0float_sub(x, 1.0f)))

// Kayan -> tamsayi (nzfloat.sats): float korumasi dogruysa x sonludur ve tamsayi araligindadir, C donusumu tanimlidir
// (kesme sifira dogru). Donusumun sonucu C'den tipsiz int olarak gelir; aralik tipine airlock_int + ayni sinir
// karsilastirmasiyla yukseltilir (float korumasi altinda bu karsilastirma her zaman dogrudur; yanlis kolu ret/doyurma
// degerini dondurur, uydurma deger yoktur).
implement float_trunc_try{m}(x, m) = let
    val lim = g0int2float_int_float(m)
in
    if (x >= ~lim) * (x <= lim) then let
        val k = airlock_int(g0float2int_float_int(x))
    in
        if (k >= ~m) * (k <= m) then
            @(true, k)
        else
            @(false, 0)
    end else
        @(false, 0)
end

// Taban: fm_floorf(x) sonlu ve [-m, m] float araligindaysa C donusumu tanimlidir (m <= 2^30 + 1024: lim <= 2^30 + 1024, int'e sigar);
// NaN iki karsilastirmayi da yanlis yapar, +-inf aralik disidir. Sonuc yine airlock_int + ayni int sinir karsilastirmasiyla
// tipe yukseltilir (lim yuvarlandiysa k sinirin disinda olabilir: yanlis kol ret verir).
implement float_floor_try{m}(x, m) = let
    val lim = g0int2float_int_float(m)
    val fl = fm_floorf(x)
in
    if (fl >= ~lim) * (fl <= lim) then let
        val k = airlock_int(g0float2int_float_int(fl))
    in
        if (k >= ~m) * (k <= m) then
            @(true, k)
        else
            @(false, 0)
    end else
        @(false, 0)
end

// Doyurmali taban: fm_floorf(x) float araligindaysa donusum (kesin deger, yuvarlanan lim icin int sinir karsilastirmasi doyurur);
// aralik disi kollar doyma degeridir; kalan (iki karsilastirma da yanlis) yalniz NaN'dir.
implement float_floor_sat{m}(x, m) = let
    val lim = g0int2float_int_float(m)
    val fl = fm_floorf(x)
in
    if (fl >= ~lim) * (fl <= lim) then let
        val k = airlock_int(g0float2int_float_int(fl))
    in
        if k < ~m then
            @(true, ~m)
        else if k > m then
            @(true, m)
        else
            @(true, k)
    end else if fl < ~lim then
        @(true, ~m)
    else if fl > lim then
        @(true, m)
    else
        @(false, 0)
end

// Kollar: 0 <= x < hi (donusum), x >= hi (doyma: hi), x < 0 ya da NaN (doyma: 0). Eski ic ice bicimle ayni sonuc.
implement float_trunc_sat{hi}(x, hi) =
    if (x >= 0.0f) * (x < g0int2float_int_float(hi)) then let
        val k = airlock_int(g0float2int_float_int(x))
    in
        if (k >= 0) * (k <= hi) then k else hi
    end else if x >= 0.0f then
        hi
    else
        0

implement posf_gt_test(x, k) = let
    val kv = flit_val(k)
in
    if x > kv then
        @(true, x)
    else
        @(false, flit_val(FL_1()))
end

implement posf_le_test(x, k) = let
    val kv = flit_val(k)
in
    if x <= kv then
        @(true, flit_val(FL_1()))
    else
        @(false, x)
end

implement posf_lt_test(x, k) = let
    val kv = flit_val(k)
in
    if x < kv then
        @(true, flit_val(FL_1()))
    else
        @(false, x)
end

implement nzf_eq0_test(x) =
    if x = 0.0f then
        @(true, flit_val(FL_1()))
    else
        @(false, x)

implement nzf_diff_test(x1, x0) =
    if x0 = x1 then
        @(true, flit_val(FL_1()))
    else
        @(false, g0float_sub(x1, x0))
