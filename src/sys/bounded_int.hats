// src/sys/bounded_int.hats
// Isaretli int aritmetiginin TASMAMASI tipte kanitlanir (G20'nin statik hali); yuz ve belge sys/bounded_int.sats.
// Uygulamanin her ATS birimi (cekirdek, canvas/ui, kabuk) bu dosyayi icine alir. Indekssiz (g0) int bu islemlere
// uymaz ve prelude'un g0 islemine gider; src/ altindaki hicbir birimin uretilen C'sinde prelude int islemi
// olmadigini check_tailcall.py T003 denetler.
// Govdeler prelude'un int32 C ilkellerine DOGRUDAN baglanir (`atspre_g0int_*_int32`; int32_t LP64'te `int`'tir,
// sizeof(int) == 4 scripts/check_c_bindings.py'de derleme zamaninda denetlenir): islem kosulu (sonuc
// [INT_MIN, INT_MAX] icinde; bolmede bolunen dogal, bolen pozitif) asagidaki baglama imzasindadir, yani her cagri
// yerinde cozucu tarafindan kanitlanir. Kanitsiz prelude islemi (`atspre_g0int_*_int`, lint, llint, ...) bu
// dosyanin disinda uretilen C'de bulunamaz: tek kapi scripts/check_tailcall.py T003'tur (baglama kapisi yoktur).
#ifndef MINEPAINT_BOUNDED_INT_HATS
#define MINEPAINT_BOUNDED_INT_HATS

#include "sys/airlock.hats"
staload "sys/screen_px.sats"
staload "sys/bounded_int.sats"

// Kanitli ilkeller: kosul imzadadir (bounded_int.sats ile ayni); prelude govdesi kosul altinda tasmaz ve sifira bolmez.
extern fun mp_proved_add_int{i,j:int | INT_MIN <= i + j; i + j <= INT_MAX}(
    x: int(i),
    y: int(j)
):<> int(i + j) = "mac#atspre_g0int_add_int32"
extern fun mp_proved_sub_int{i,j:int | INT_MIN <= i - j; i - j <= INT_MAX}(
    x: int(i),
    y: int(j)
):<> int(i - j) = "mac#atspre_g0int_sub_int32"
extern fun mp_proved_mul_int{i,j:int | INT_MIN <= i * j; i * j <= INT_MAX}(
    x: int(i),
    y: int(j)
):<> int(i * j) = "mac#atspre_g0int_mul_int32"
extern fun mp_proved_neg_int{i:int | INT_MIN <= ~i; ~i <= INT_MAX}(
    x: int(i)
):<> int(~i) = "mac#atspre_g0int_neg_int32"
extern fun mp_proved_div_int{i:nat}{j:pos}(
    x: int(i),
    y: int(j)
):<> int(i / j) = "mac#atspre_g0int_div_int32"
extern fun mp_proved_nmod_int{i:nat}{j:pos}(
    x: int(i),
    y: int(j)
):<> [r:nat | r < j] int(r) = "mac#atspre_g0int_nmod_int32"

// 64 bit: long LP64'te 64 bittir (sizeof scripts/check_c_bindings.py'de derleme zamaninda denetlenir).
extern fun mp_proved_mul_lint{i,j,p:int | ~WIDE_MAX <= p; p <= WIDE_MAX}(
    pf: MUL(i, j, p) | x: lint(i),
    y: lint(j)
):<> lint(p) = "mac#atspre_g0int_mul_lint"
extern fun mp_proved_sub_lint{p,q:int | ~WIDE_MAX <= p - q; p - q <= WIDE_MAX}(
    x: lint(p),
    y: lint(q)
):<> lint(p - q) = "mac#atspre_g0int_sub_lint"

implement{} bounded_add(x, y) = mp_proved_add_int(x, y)

implement{} bounded_sub(x, y) = mp_proved_sub_int(x, y)

implement{} bounded_mul(x, y) = mp_proved_mul_int(x, y)

implement{} bounded_neg(x) = mp_proved_neg_int(x)

implement{} bounded_div(x, y) = mp_proved_div_int(x, y)

implement{} bounded_nmod(x, y) = mp_proved_nmod_int(x, y)

implement{} wide_mul(pf | x, y) = mp_proved_mul_lint(pf | g1int2int_int_lint(x), g1int2int_int_lint(y))

implement{} wide_sub(x, y) = mp_proved_sub_lint(x, y)

// Taban bolmesi: x >= 0 -> x / d; x < 0 -> -((-x - 1) / d) - 1 (-x - 1 = ~(x + 1) <= INT_MAX: INT_MIN dahil tasmaz).
implement{} bounded_fdiv64(x) =
    if x >= 0 then
        bounded_div(x, 64)
    else
        bounded_sub(bounded_neg(bounded_div(bounded_neg(bounded_add(x, 1)), 64)), 1)

implement{} bounded_fdiv1024(x) =
    if x >= 0 then
        bounded_div(x, 1024)
    else
        bounded_sub(bounded_neg(bounded_div(bounded_neg(bounded_add(x, 1)), 1024)), 1)

implement{} bounded_clamp(x, lo, hi) =
    (* clamp: tip kurucusu; cagiranin belirttigi [lo, hi] araligina oturtur, ret anlami yok *)
    if x <= lo then lo else if x >= hi then hi else x

implement{} bounded_min(x, y) = if x <= y then x else y

implement{} bounded_max(x, y) = if x >= y then x else y

// Negatif sinirlar bounded_neg ile hesaplanir (tasmasi kanitli; T003).
implement{} screen_extent_try(i) = let
    val k = airlock_int(i)
in
    if (k >= 0) * (k <= SCREEN_PX_MAX) then
        @(true, k)
    else
        @(false, 0)
end

implement{} screen_pos_try(i) = let
    val k = airlock_int(i)
in
    if (k >= bounded_neg(SCREEN_PX_MAX)) * (k <= SCREEN_PX_MAX) then
        @(true, k)
    else
        @(false, 0)
end

implement{} wheel_step_try(i) = let
    val k = airlock_int(i)
in
    if (k >= bounded_neg(1)) * (k <= 1) then
        @(true, k)
    else
        @(false, 0)
end

#endif
