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

implement{} airlock_cstr_len(s) = let
    val n = airlock_int(g0uint2int_size_int(c_strnlen(s, i2sz(AIRLOCK_CAP))))
in
    // strnlen <= AIRLOCK_CAP < INT_MAX: n >= 0 her zaman dogrudur; `0` yalniz tipin (nat) gerektirdigi ulasilamaz kol
    if n >= 0 then n else 0
end

#endif
