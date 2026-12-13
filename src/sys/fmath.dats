// src/sys/fmath.dats
// libm portlarinin gerceklemesi (yuz: sys/fmath.sats).
// fm_expf: ARM optimized-routines math/expf.c algoritmasindan tasinmistir
//   Copyright (c) 2017-2019, Arm Limited. SPDX-License-Identifier: MIT OR Apache-2.0 WITH LLVM-exception; MIT secildi
//   (tam metin: THIRD_PARTY_NOTICES).
// fm_floorf, fm_fabsf: arac zincirinden bagimsiz IEEE-754 aritmetigi (2^23 ekle-cikar yuvarlamasi), port degil.
// Bit kopyasi yoktur: ARM kodundaki asuint64(kd) tamsayi okumasi yerine k = kd - SHIFT (kesin tamsayi double) ve
// nzfloat'in tek float -> int sahibi (float_trunc_try) kullanilir; 2^(k/32) tablo carpimiyla (kesin) kurulur.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/nzfloat.sats"
staload "sys/fmath.sats"

// Derleyici yerlesigi: -mfma (cmake/c_sysflags.txt, zorunlu) altinda tek vfmadd komutu; libm'e dusmez, errno yazmaz.
extern fun mp_fma(a: double, b: double, c: double):<> double = "mac#__builtin_fma"
// Derleyici yerlesigi: -fno-math-errno (cmake/c_sysflags.txt) altinda libm geri donusu olmadan tek vsqrtss komutu.
extern fun mp_sqrtf(x: float):<> float = "mac#__builtin_sqrtf"
extern fun mp_sqrt(x: double):<> double = "mac#__builtin_sqrt"

implement fm_sqrtf(x) = mp_sqrtf(x)

implement fm_fabsf(x) = if x <= 0.0f then 0.0f - x else x

// |x| < 2^23 ve x != 0: x + 2^23 (ya da x - 2^23) [2^23, 2^24) araliginda, adim 1: en yakin tamsayiya yuvarlanir;
// geri cikarma kesindir. Yuvarlama yukari gittiyse 1 eksilt. Negatif sonuc en cok -1'dir (-0 uretilmez); (0, 1)
// araligi +0 verir. -0 / +0, |x| >= 2^23 ve +-inf oldugu gibi doner; NaN x + x ile sessizlesir (yuk ve isaret korunur).
implement fm_floorf(x) =
    if x != x then
        x + x
    else if x = 0.0f then
        x
    else if x >= 8388608.0f then
        x
    else if x <= ~8388608.0f then
        x
    else if x > 0.0f then let
        val t = (x + 8388608.0f) - 8388608.0f
    in
        if t > x then t - 1.0f else t
    end else let
        val t = (x - 8388608.0f) + 8388608.0f
    in
        if t > x then t - 1.0f else t
    end

// 2^(i/32), i < 32 (ARM __exp2f_data.tab[i] + (i << 47) bitlerinin degeri, %.17g ile gidis-donus kesin).
fn exp2_frac{i:nat | i < 32}(i: int(i)):<> double =
    case+ i of
    | 0 => 1.0
    | 1 => 1.0218971486541166
    | 2 => 1.0442737824274138
    | 3 => 1.0671404006768237
    | 4 => 1.0905077326652577
    | 5 => 1.1143867425958924
    | 6 => 1.1387886347566916
    | 7 => 1.1637248587775775
    | 8 => 1.189207115002721
    | 9 => 1.215247359980469
    | 10 => 1.241857812073484
    | 11 => 1.2690509571917332
    | 12 => 1.2968395546510096
    | 13 => 1.3252366431597413
    | 14 => 1.3542555469368927
    | 15 => 1.383909881963832
    | 16 => 1.4142135623730951
    | 17 => 1.4451808069770467
    | 18 => 1.4768261459394993
    | 19 => 1.5091644275934228
    | 20 => 1.5422108254079407
    | 21 => 1.5759808451078865
    | 22 => 1.6104903319492543
    | 23 => 1.6457554781539649
    | 24 => 1.681792830507429
    | 25 => 1.7186192981224779
    | 26 => 1.7562521603732995
    | 27 => 1.7947090750031072
    | 28 => 1.8340080864093424
    | 29 => 1.8741676341103
    | 30 => 1.9152065613971474
    | _i => 1.9571441241754002

// 2^(16 (j - 10)), j < 20 (kesin double).
fn pow2_16{j:nat | j < 20}(j: int(j)):<> double =
    case+ j of
    | 0 => 0.00000000000000000000000000000000000000000000000068422776578360209
    | 1 => 0.000000000000000000000000000000000000000000044841550858394146
    | 2 => 0.0000000000000000000000000000000000000029387358770557188
    | 3 => 0.00000000000000000000000000000000019259299443872359
    | 4 => 0.000000000000000000000000000012621774483536189
    | 5 => 0.00000000000000000000000082718061255302767
    | 6 => 0.000000000000000000054210108624275222
    | 7 => 0.0000000000000035527136788005009
    | 8 => 0.00000000023283064365386963
    | 9 => 0.0000152587890625
    | 10 => 1.0
    | 11 => 65536.0
    | 12 => 4294967296.0
    | 13 => 281474976710656.0
    | 14 => 18446744073709551616.0
    | 15 => 1208925819614629174706176.0
    | 16 => 79228162514264337593543950336.0
    | 17 => 5192296858534827628530496329220096.0
    | 18 => 340282366920938463463374607431768211456.0
    | _j => 22300745198530623141535718272648361505980416.0

// 2^b, b < 16 (kesin double).
fn pow2_lo{b:nat | b < 16}(b: int(b)):<> double =
    case+ b of
    | 0 => 1.0
    | 1 => 2.0
    | 2 => 4.0
    | 3 => 8.0
    | 4 => 16.0
    | 5 => 32.0
    | 6 => 64.0
    | 7 => 128.0
    | 8 => 256.0
    | 9 => 512.0
    | 10 => 1024.0
    | 11 => 2048.0
    | 12 => 4096.0
    | 13 => 8192.0
    | 14 => 16384.0
    | _b => 32768.0

// ARM expf cekirdegi (EXP2F_TABLE_BITS = 5, EXP2F_POLY_ORDER = 3), fma yerlesimi ARM/glibc FMA kolunun aynisi.
// Bu kola gelen x icin |k| <= 4800 (k = round(x * 32 / ln2), -103.98 < x < 88.73): kdm kesin tamsayi double'dir ve
// float'a donusumu kesindir; float_trunc_try(., 4831) her zaman kabul eder (ret kolu ulasilamaz, 0 dondurur).
fn expf_core(x: float):<> float = let
    val xd = g0float2float_float_double(x)
    val shift = 6755399441055744.0
    val kd = mp_fma(46.166241308446828, xd, shift)
    val kdm = kd - shift
    val r = mp_fma(46.166241308446828, xd, ~kdm)
    val @(ok, k) = float_trunc_try(g0float2float_double_float(kdm), 4831)
in
    if ok then let
        val kp = k + 4832
        // kp = 32 q + i, q = e + 151 (2^(k/32) = 2^(i/32) 2^e); ep = e + 160 = 16 a + b.
        val i = kp mod 32
        val q = kp / 32
        val ep = q + 9
        val a = ep / 16
        val b = ep mod 16
        val s = exp2_frac(i) * pow2_16(a) * pow2_lo(b)
        val z = mp_fma(0.0000016938359250920212, r, 0.00023459809789509004)
        val r2 = r * r
        val y0 = mp_fma(0.021660849396613134, r, 1.0)
        val y1 = mp_fma(z, r2, y0)
    in
        g0float2float_double_float(y1 * s)
    end else
        0.0f
end

// Ozel kollar ARM/glibc sirasiyla: |x| < 88 hizli kol; -inf -> 0; NaN -> x + x; tasma x + x * 1e38 (+inf, +inf icin
// +inf); x < -103.97 -> 0; alttan tasma sinirinda en kucuk alt normal; kalan [-103.28, 88.72] cekirdek.
implement fm_expf(x) =
    if (x < 88.0f) * (x > ~88.0f) then
        expf_core(x)
    else if x < ~340282347000000000000000000000000000000.0f then
        0.0f
    else if x != x then
        x + x
    else if x > 88.7228317f then
        x + x * 100000000000000000000000000000000000000.0f
    else if x < ~103.972076f then
        0.0f
    else if x < ~103.278923f then
        0.00000000000000000000000000000000000000000000140129846f
    else
        expf_core(x)

// ----------------------------------------------------------------------------------------------------------------
// fm_logf: ARM optimized-routines math/scalar/ha/logf.c (LOGF_TABLE_BITS = 4, LOGF_POLY_ORDER = 4), fma yerlesimi
// glibc 2.42 __logf_fma ile ayni (5 fma). Bit kopyasi yok: x = 2^k z (z in [OFF, 2 OFF), OFF = 0x3f330000 = 0.69921875)
// ayristirmasi double'da 2'nin kuvvetleriyle kesin olcekleme ve esik karsilastirmasiyla yapilir (ikili arama, 8 adim);
// alt normaller ayni yoldan normallesir. Tablo indeksi i (ARM: tmp >> 19 mod 16) z'den kesin float aritmetigiyle:
// z < 1 ise floor(32 z - 22.375), degilse floor(16 z - 6.375) (iki fark da binary32'de kesin; z 24 bitlik).

// ARM __logf_data.tab[i].invc
fn logf_invc{i:nat | i < 16}(i: int(i)):<> double =
    case+ i of
    | 0 => 1.398907162146528
    | 1 => 1.3403141896637998
    | 2 => 1.286432210124115
    | 3 => 1.2367150214269895
    | 4 => 1.1906977166711752
    | 5 => 1.1479821020556429
    | 6 => 1.1082251448272158
    | 7 => 1.0711297413057381
    | 8 => 1.036437278977283
    | 9 => 1.0
    | 10 => 0.9492859795739057
    | 11 => 0.8951049428609004
    | 12 => 0.8476821620351103
    | 13 => 0.8050314851692001
    | 14 => 0.7664671008843108
    | _i => 0.731428603316328

// ARM __logf_data.tab[i].logc
fn logf_logc{i:nat | i < 16}(i: int(i)):<> double =
    case+ i of
    | 0 => ~0.33569133332882284
    | 1 => ~0.2929040563774074
    | 2 => ~0.2518726580937369
    | 3 => ~0.21245868807117255
    | 4 => ~0.17453945183745634
    | 5 => ~0.1380057072319758
    | 6 => ~0.10275976698545139
    | 7 => ~0.06871392447020525
    | 8 => ~0.0357891387398228
    | 9 => 0.0
    | 10 => 0.05204517742929496
    | 11 => 0.11081431298787942
    | 12 => 0.1652495223695143
    | 13 => 0.21687389031699977
    | 14 => 0.2659635028121397
    | _i => 0.3127556664073557

// v.0 >= t ise v.0 * m (2^-s, kesin), k += s.
fn norm_up(v: @(double, double), t: double, m: double, s: double):<> @(double, double) =
    if v.0 >= t then @(v.0 * m, v.1 + s) else v

// v.0 < t ise v.0 * m (2^s, kesin), k -= s.
fn norm_dn(v: @(double, double), t: double, m: double, s: double):<> @(double, double) =
    if v.0 < t then @(v.0 * m, v.1 - s) else v

// x > 0 sonlu (x != 1). Esikler OFF * 2^s (yukari) ve OFF * 2^(1 - s) (asagi); sonucta OFF <= z < 2 OFF, z = x 2^-k.
fn logf_norm(xd: double):<> @(double, double) = let
    val v0 = @(xd, 0.0)
in
    if xd >= 0.69921875 then let
        val u0 = norm_up(
            v0,
            237931811245499941249781463790181679104.0,
            0.000000000000000000000000000000000000002938735877055719,
            128.0
        )
        val u1 = norm_up(u0, 12898309332789100544.0, 0.00000000000000000005421010862427522, 64.0)
        val u2 = norm_up(u1, 3003121664.0, 0.00000000023283064365386963, 32.0)
        val u3 = norm_up(u2, 45824.0, 0.0000152587890625, 16.0)
        val u4 = norm_up(u3, 179.0, 0.00390625, 8.0)
        val u5 = norm_up(u4, 11.1875, 0.0625, 4.0)
        val u6 = norm_up(u5, 2.796875, 0.25, 2.0)
        val u7 = norm_up(u6, 1.3984375, 0.5, 1.0)
    in
        u7
    end else let
        val w0 = norm_dn(
            v0,
            0.000000000000000000000000000000000000004109638453070107,
            340282366920938463463374607431768211456.0,
            128.0
        )
        val w1 = norm_dn(w0, 0.00000000000000000007580944877925988, 18446744073709551616.0, 64.0)
        val w2 = norm_dn(w1, 0.0000000003255991032347083, 4294967296.0, 32.0)
        val w3 = norm_dn(w2, 0.000021338462829589844, 65536.0, 16.0)
        val w4 = norm_dn(w3, 0.005462646484375, 256.0, 8.0)
        val w5 = norm_dn(w4, 0.08740234375, 16.0, 4.0)
        val w6 = norm_dn(w5, 0.349609375, 4.0, 2.0)
        val w7 = norm_dn(w6, 0.69921875, 2.0, 1.0)
    in
        w7
    end
end

fn logf_core(x: float):<> float = let
    val @(z, kd) = logf_norm(g0float2float_float_double(x))
    val zf = g0float2float_double_float(z)
    val tz =
        if zf < 1.0f then
            32.0f * zf - 22.375f
        else
            16.0f * zf - 6.375f
    val @(ok, i) = float_trunc_try(tz, 16)
in
    if ok then
        if (i >= 0) * (i < 16) then let
            val r = mp_fma(z, logf_invc(i), ~1.0)
            val y0 = mp_fma(kd, 0.6931471805599453, logf_logc(i))
            val r2 = r * r
            val ya = mp_fma(0.333456765744066, r, ~0.4999997485802103)
            val yb = mp_fma(~0.25089342214237154, r2, ya)
            val y = mp_fma(yb, r2, y0 + r)
        in
            g0float2float_double_float(y)
        end else
            0.0f
    else
        0.0f
end

// Alan disi (negatif) girdi tipte yok. NaN -> x + x (libm (x - x) / (x - x) ile ayni sessiz NaN); +-0 -> -inf; +inf -> x;
// 1 -> +0 (ARM WANT_ROUNDING kolu).
implement fm_logf{s}(x) = let
    val v = nzf_val(x)
in
    if v != v then
        v + v
    else if v = 0.0f then
        ~340282347000000000000000000000000000000.0f * 2.0f
    else if v > 340282347000000000000000000000000000000.0f then
        v
    else if v = 1.0f then
        0.0f
    else
        logf_core(v)
end

// ----------------------------------------------------------------------------------------------------------------
// fm_fmodf: kesin uzun bolme (double). t = y 2^j (kesin), 2 t > r olana dek yukari; sonra her adimda r >= t ise r - t
// (t <= r < 2 t: Sterbenz, kesin) ve t / 2 (0.5 ile carpim, kesin). Son r < y kesin fmod degeridir ve binary32'de
// temsil edilir. x <= 2^128, y >= 2^-149: j <= 277 < 300 (metrik siniri).
fun fmod_up{j:nat | j <= 300} .<300-j>. (
    r: double,
    t: double,
    j: int(j)
):<> [k:nat | k <= 300] @(double, int(k)) =
    if t + t <= r then
        if j < 300 then
            fmod_up(r, t + t, j + 1)
        else
            @(t, j)
    else
        @(t, j)

fun fmod_dn{j:nat | j <= 300} .<j>. (r: double, t: double, j: int(j)):<> double = let
    val r1 = if r >= t then r - t else r
in
    if j > 0 then fmod_dn(r1, t * 0.5, j - 1) else r1
end

// NaN: x NaN ise x + x, degilse y NaN ise y + y (libm x * y ile ayni sessiz NaN); x = +inf -> x - x (varsayilan NaN, libm
// (x * y) / (x * y) gibi); y = +inf -> x; x < y -> x (-0 dahil); kalan kesin uzun bolme.
implement fm_fmodf{s1,s2}(x, y) = let
    val xv = nzf_val(x)
    val yv = nzf_val(y)
in
    if xv != xv then
        xv + xv
    else if yv != yv then
        yv + yv
    else if xv > 340282347000000000000000000000000000000.0f then
        xv - xv
    else if yv > 340282347000000000000000000000000000000.0f then
        xv
    else if xv < yv then
        xv
    else let
        val xd = g0float2float_float_double(xv)
        val @(t, j) = fmod_up(xd, g0float2float_float_double(yv), 0)
    in
        g0float2float_double_float(fmod_dn(xd, t, j))
    end
end

// ----------------------------------------------------------------------------------------------------------------
// fm_hypotf: glibc 2.42 genel e_hypotf ile ayni hesap: (float) sqrt((double) x * x + (double) y * y) (fma yok,
// -ffp-contract=off); +-inf -> +inf (kabul edilen fark: diger arguman sinyal NaN olsa da +inf); kalan NaN x + y kurali.
implement fm_hypotf(x, y) = let
    val fmax = 340282347000000000000000000000000000000.0f
in
    if (x <= fmax) * (x >= ~fmax) * (y <= fmax) * (y >= ~fmax) then let
        val xd = g0float2float_float_double(x)
        val yd = g0float2float_float_double(y)
    in
        g0float2float_double_float(mp_sqrt(xd * xd + yd * yd))
    end else if (x > fmax) + (x < ~fmax) then
        fm_fabsf(x)
    else if (y > fmax) + (y < ~fmax) then
        fm_fabsf(y)
    else if x != x then
        x + x
    else
        y + y
end
