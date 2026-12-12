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
