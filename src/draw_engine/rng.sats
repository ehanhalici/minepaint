// src/draw_engine/rng.sats
// Knuth gecikmeli Fibonacci RNG yuzu; gerceklemesi draw_engine/rng.dats. Tutamac tipli arena indeksidir
// (RngH): aralik kaniti tipte, ic tarafta ayristirma ve "gecersiz tutamacta 0.0 / etkisiz" dali yoktur.

// Uretec arenasi: firca basina en cok bir uretec; brush.dats brush_arenas_fit BRUSH_CAP <= RNG_CAP'i kanitlar.
#define RNG_CAP 8

typedef RngH = [h:nat | h < RNG_CAP] int(h)

// Yasayan uretecten sonraki sayi [0, 1). Olu uretec (serbest birakilmis yuva) tasarim ihlalidir (anth_die).
fun rng_double_next(h: RngH): double = "ext#rng_double_next"
// Yeni uretec; yuva kalmazsa tasarim ihlali (anth_die).
fun rng_double_new(seed: lint): RngH = "ext#rng_double_new"
// Yuvayi birakir; zaten olu yuvada etkisizdir (yinelenebilir birakma).
fun rng_double_free(h: RngH): void = "ext#rng_double_free"
fun rand_gauss(h: RngH): float = "ext#rand_gauss"
