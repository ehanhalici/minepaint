// src/sys/airlock.hats
// Hava kilidi sozlesmesini (sys/airlock.sats: airlock_int, airlock_cstr_len) getirir ve govdelerini verir. Olumcul
// cikis sablonu yoktur. `airlock_int`: prelude'un `g1ofg0`'u (ayristirilmamis int -> indeksli int, kisit yok); G04
// `g1ofg0*` adini yalniz bu dosyada izin verir (scripts/check_rules.py G04_ALLOWED). Indeksli degeri kullanan her
// yer ayni dosyada denetledigi kosula baglidir (`if`), yani yukseltme hicbir olgu iddia etmez.
#ifndef AIRLOCK_HATS
#define AIRLOCK_HATS

staload "sys/airlock.sats"

#define AIRLOCK_CAP 2000000

implement{} airlock_int(i) = g1ofg0(i)

implement{} airlock_uint(u) = g1ofg0(u)

implement{} airlock_ulint(u) = g1ofg0(u)

implement{} airlock_size(z) = g1ofg0(z)

implement{} airlock_string(s) = g1ofg0(s)
implement{} airlock_char(c) = g1ofg0(c)

// size_int_try (sys/narrow.hats, D4: strnlen sonucu dis kaynak)
#include "sys/narrow.hats"

implement{} airlock_cstr_len(s) = let
    val @(ok, n) = size_int_try(c_strnlen(s, i2sz(AIRLOCK_CAP)), AIRLOCK_CAP)
in
    // strnlen <= AIRLOCK_CAP < INT_MAX: ok her zaman dogrudur; `0` yalniz tipin (nat) gerektirdigi ulasilamaz kol
    if ok then n else 0
end

#endif
