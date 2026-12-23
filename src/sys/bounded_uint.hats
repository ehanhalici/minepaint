// src/sys/bounded_uint.hats
// Isaretsiz aritmetigin TASMAMASI tipte kanitlanir; yuz ve belge sys/bounded_uint.sats.
// Govdeler prelude'un sabit genislikli C ilkellerine DOGRUDAN baglanir: uint -> `atspre_g0uint_*_uint32` (uint32_t
// LP64'te `unsigned int`), size_t -> `atspre_g0uint_*_uintptr` (uintptr_t LP64'te size_t ile ayni tur); iki tur
// esitligi scripts/check_c_bindings.py B007'de derleme zamaninda denetlenir. Islem kosulu baglama imzasindadir.
// Bu adlarin kaynagi bu dosya olmayan her cagrisi (ve her kanitsiz prelude isaretsiz islemi) check_tailcall.py
// T003u'dur.
#ifndef MINEPAINT_BOUNDED_UINT_HATS
#define MINEPAINT_BOUNDED_UINT_HATS

staload "sys/bounded_uint.sats"

// Bayt: 0 <= b <= 255 imzada, deger indekste korunur (tek cagiran sys/narrow.hats uchar_of_byte).
extern fun mp_proved_byte{b:nat | b <= 255}(b: int(b)):<> uchar(b) = "mac#atspre_int2uchar0"

extern fun mp_proved_uadd_uint{i,j:nat | i + j <= UINT_MAX}(
    x: uint(i),
    y: uint(j)
):<> uint(i + j) = "mac#atspre_g0uint_add_uint32"
extern fun mp_proved_umul_uint{i,j:nat | i * j <= UINT_MAX}(
    x: uint(i),
    y: uint(j)
):<> uint(i * j) = "mac#atspre_g0uint_mul_uint32"
extern fun mp_proved_ulsl_uint{s:nat | s < 32}(
    one: uint(1),
    s: int(s)
):<> [r:pos] uint(r) = "mac#atspre_g0uint_lsl_uint32"
extern fun mp_proved_zsucc_size{i:nat | i + 1 <= SIZE_MAX}(
    x: size_t(i)
):<> size_t(i + 1) = "mac#atspre_g0uint_succ_uintptr"

implement{} bounded_uadd(x, y) = mp_proved_uadd_uint(x, y)

implement{} bounded_umul(x, y) = mp_proved_umul_uint(x, y)

implement{} bounded_ubit(s) = mp_proved_ulsl_uint(1u, s)

implement{} bounded_zsucc(x) = mp_proved_zsucc_size(x)

#endif
