// src/draw_engine/rng.sats
// Knuth gecikmeli Fibonacci RNG yuzu: tutamac ham int (arena indeksi); gerceklemesi draw_engine/rng.dats.

fun rng_double_next(h: int): double = "ext#rng_double_next"
// Yeni uretecin tutamaci [0, 8) araligindadir (rng.dats RNG_CAP); yuva kalmazsa tasarim ihlali (anth_die).
fun rng_double_new(seed: lint): [h:nat | h < 8] int(h) = "ext#rng_double_new"
fun rng_double_free(h: int): void = "ext#rng_double_free"
fun rand_gauss(h: int): float = "ext#rand_gauss"
