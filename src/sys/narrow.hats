// src/sys/narrow.hats
// Daraltan sayisal donusumlerin sahibi; yuz ve belge sys/narrow.sats. Govdeler prelude donusumunu cagirir (C baglamasi
// yok); uretilen C'de donusumun kaynagi bu dosyadir, T007 (scripts/check_tailcall.py NARROW_OWNERS) yalniz burada izin
// verir. Bos argumanli sablonlar (`fun{}`): kullanan birimde orneklenir, cagri yerinde satir ici acilir.
#ifndef MINEPAINT_NARROW_HATS
#define MINEPAINT_NARROW_HATS

staload "sys/narrow.sats"

implement{} int2float_exact(i) = g0int2float_int_float(i)

implement{} int2float_round(i) = g0int2float_int_float(i)

implement{} double2float_round(x) = g0float2float_double_float(x)

#endif
