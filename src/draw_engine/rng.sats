// src/draw_engine/rng.sats
// Knuth gecikmeli Fibonacci RNG yuzu; gerceklemesi draw_engine/rng.dats. Tutamac tipli arena indeksidir
// (RngH): aralik kaniti tipte, ic tarafta ayristirma ve "gecersiz tutamacta 0.0 / etkisiz" dali yoktur.

// Uretec arenasi: firca basina en cok bir uretec; brush.dats brush_arenas_fit BRUSH_CAP <= RNG_CAP'i kanitlar.
#define RNG_CAP 8

typedef RngH = [h:nat | h < RNG_CAP] int(h)

// Uretec arenasi: u durumu (RNG_CAP * KK), tampon (RNG_BUFS * QUALITY; son tampon tohumlama icin gecici).
#define RNG_U_SLOTS 80
#define RNG_BUF_SLOTS 171

// Arena dogrusal bir kayittir (G25: surec ömürlü global yok): sahibi firca arenasidir (draw_engine/brush.dats
// BrushArena), rng_arena_new ile kurulur, rng_arena_free ile serbest birakilir; her islem `&` ile odunc alir.
// Kayit yalniz draw_engine icinde gorulur (tek tuketici brush.dats).
vtypedef RngArena = @{
    g_alive = arrayptr(int, RNG_CAP),
    g_pos = arrayptr(int, RNG_CAP),
    g_u = arrayptr(double, RNG_U_SLOTS),
    g_buf = arrayptr(double, RNG_BUF_SLOTS)
}

fun rng_arena_new(): RngArena = "ext#rng_arena_new"
fun rng_arena_free(rs: RngArena): void = "ext#rng_arena_free"

// Yasayan uretecten sonraki sayi [0, 1). Olu uretec (serbest birakilmis yuva) tasarim ihlalidir (anth_die).
fun rng_double_next(h: RngH, rs: &RngArena): double = "ext#rng_double_next"
// Yeni uretec; yuva kalmazsa tasarim ihlali (anth_die).
fun rng_double_new(seed: lint, rs: &RngArena): RngH = "ext#rng_double_new"
// Yuvayi birakir; zaten olu yuvada etkisizdir (yinelenebilir birakma).
fun rng_double_free(h: RngH, rs: &RngArena): void = "ext#rng_double_free"
fun rand_gauss(h: RngH, rs: &RngArena): float = "ext#rand_gauss"
