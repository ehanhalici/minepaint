// src/sys/narrow.hats
// Daraltan sayisal donusumlerin sahibi; yuz ve belge sys/narrow.sats. Govdeler prelude donusumunu cagirir (C baglamasi
// yok); uretilen C'de donusumun kaynagi bu dosyadir, T007 (scripts/check_tailcall.py NARROW_OWNERS) yalniz burada izin
// verir. Bos argumanli sablonlar (`fun{}`): kullanan birimde orneklenir, cagri yerinde satir ici acilir.
#ifndef MINEPAINT_NARROW_HATS
#define MINEPAINT_NARROW_HATS

staload "sys/narrow.sats"
// airlock_* (g0 -> indeksli, G04): yalniz yuz; govdeleri sys/airlock.hats'tadir ve o dosya BU dosyayi icerir (patsopt
// karsilikli #include'u reddeder). *_try kullanan birim airlock.hats'i de icerir (sablon ornekleme biriminde cozulur).
staload "sys/airlock.sats"
#include "sys/bounded_uint.hats"

implement{} int2float_exact(i) = g0int2float_int_float(i)

implement{} int2float_round(i) = g0int2float_int_float(i)

implement{} double2float_round(x) = g0float2float_double_float(x)

implement{} lint2double_round(x) = g0int2float_lint_double(x)

implement{} int2double_exact(i) = g0int2float_int_double(i)

implement{} mul2double_exact(pf | x, y) = g0float_mul_double(int2double_exact(x), int2double_exact(y))

implement{} ulint2int_exact(u) = airlock_int(g0uint2int_uint_int(g0uint2uint_ulint_uint(u)))

implement{} uint2int_exact(u) = g1uint2int_uint_int(u)

implement{} ssize2int_exact(z) = g1int2int_ssize_int(z)

implement{} size2int_exact(z) = g1uint2int_size_int(z)

implement{} card32_to_double(u) = let
    val hi = ulint2int_exact(g1uint_div_ulint(u, 65536UL))
    val lo = ulint2int_exact(g1uint_mod_ulint(u, 65536UL))
in
    g0float_add_double(g0float_mul_double(int2double_exact(hi), 65536.0), int2double_exact(lo))
end

implement{} uchar_of_byte(b) = mp_proved_byte(b)

implement{} byte_or_bit(old, s) = int2uchar0(g0uint2int_uint_int(g0uint_lor_uint(uchar2uint0(old), bounded_ubit(s))))

implement{} byte_has_bit(b, s) = g0uint_land_uint(uchar2uint0(b), bounded_ubit(s)) > 0u

implement{} card32_try(u) = let
    val k = airlock_ulint(u)
in
    if k <= 4294967295UL then @(true, k) else @(false, 0UL)
end

// l >= 0 iken (unsigned long) l degeri korur; ust sinir card32_try'da.
implement{} atom_try(l) = if l >= 0L then card32_try(g0int2uint_lint_ulint(l)) else @(false, 0UL)

implement{} uint_int_try(u) = let
    val k = airlock_uint(u)
in
    if k <= 2147483647U then @(true, uint2int_exact(k)) else @(false, 0)
end

implement{} size_int_try(z, hi) = let
    val k = airlock_size(z)
in
    if k <= g1int2uint_int_size(hi) then @(true, size2int_exact(k)) else @(false, 0)
end

#endif
