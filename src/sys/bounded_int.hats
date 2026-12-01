// src/sys/bounded_int.hats
// Isaretli int aritmetiginin TASMAMASI tipte kanitlanir (G20'nin statik hali); yuz ve belge sys/bounded_int.sats.
// Uygulamanin her ATS birimi (cekirdek, canvas/ui, kabuk) bu dosyayi icine alir. Indekssiz (g0) int bu islemlere
// uymaz ve prelude'un g0 islemine gider; src/ altindaki hicbir birimin uretilen C'sinde prelude int islemi
// olmadigini check_tailcall.py T003 denetler.
// Govdeler kanitli C ilkellerini (sys/checked_int.cats mp_proved_*_int) cagirir: islem kosulu (sonuc
// [INT_MIN, INT_MAX] icinde; bolmede bolunen dogal, bolen pozitif) asagidaki baglama imzasindadir, yani her cagri
// yerinde cozucu tarafindan kanitlanir. Prelude'un int islemleri checked_int.cats'te tanimsiz simgelere
// yonlendirilir: kanitsiz bir islem baglamada hata verir (calisma zamani denetimi ve olumcul durus yoktur).
#ifndef MINEPAINT_BOUNDED_INT_HATS
#define MINEPAINT_BOUNDED_INT_HATS

staload "sys/airlock.sats"
staload "sys/screen_px.sats"
staload "sys/bounded_int.sats"

// Kanitli ilkeller: kosul imzadadir (bounded_int.sats ile ayni); C govdesi kosul altinda tasmaz ve sifira bolmez.
extern fun mp_proved_add_int{i,j:int | INT_MIN <= i + j; i + j <= INT_MAX}(
    x: int(i),
    y: int(j)
):<> int(i + j) = "mac#mp_proved_add_int"
extern fun mp_proved_sub_int{i,j:int | INT_MIN <= i - j; i - j <= INT_MAX}(
    x: int(i),
    y: int(j)
):<> int(i - j) = "mac#mp_proved_sub_int"
extern fun mp_proved_mul_int{i,j:int | INT_MIN <= i * j; i * j <= INT_MAX}(
    x: int(i),
    y: int(j)
):<> int(i * j) = "mac#mp_proved_mul_int"
extern fun mp_proved_neg_int{i:int | INT_MIN <= ~i; ~i <= INT_MAX}(
    x: int(i)
):<> int(~i) = "mac#mp_proved_neg_int"
extern fun mp_proved_div_int{i:nat}{j:pos}(
    x: int(i),
    y: int(j)
):<> int(i / j) = "mac#mp_proved_div_int"
extern fun mp_proved_nmod_int{i:nat}{j:pos}(
    x: int(i),
    y: int(j)
):<> [r:nat | r < j] int(r) = "mac#mp_proved_nmod_int"

implement{} bounded_add(x, y) = mp_proved_add_int(x, y)

implement{} bounded_sub(x, y) = mp_proved_sub_int(x, y)

implement{} bounded_mul(x, y) = mp_proved_mul_int(x, y)

implement{} bounded_neg(x) = mp_proved_neg_int(x)

implement{} bounded_div(x, y) = mp_proved_div_int(x, y)

implement{} bounded_nmod(x, y) = mp_proved_nmod_int(x, y)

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
