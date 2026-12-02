// src/draw_engine/rng.sats
// Knuth gecikmeli Fibonacci RNG yuzu; gerceklemesi draw_engine/rng.dats. Tutamac tipli arena indeksidir (RngH).
// Yuva atamasi STATIKTIR: firca yuvasi b'nin ureteci rng yuvasi b'dir (brush.dats; BRUSH_CAP <= RNG_CAP cagri
// yerinde cozucuyle kanitlanir). Bos yuva aramasi, "arena dolu" ve "olu uretecten okuma" durumu yoktur: olu yuva
// ilk okumada sabit tohumla (1) kurulur, bu eski "ilk kullanimda rng_double_new(1)" davranisinin aynisidir.

#define RNG_CAP 8
// Knuth ran_array parametresi KK (rng.dats ayni sabiti kullanir); okuma konumunun ust siniri.
#define RNG_KK 10

typedef RngH = [h:nat | h < RNG_CAP] int(h)
// Okuma konumu (libmypaint ran_arr_ptr): ~1 = tampon tuketildi / yeni tohumlandi (sonraki okuma yeni tur uretir);
// [0, KK]: tampondaki okuma konumu (KK'da ~1.0 nobetcisi durur, konum KK'yi asamaz). Tipte: bozuk konum temsil
// edilemez.
typedef RngPos = [p:int | p >= ~1; p <= RNG_KK] int(p)

// Uretec arenasi: u durumu (RNG_CAP * KK), tampon (RNG_BUFS * QUALITY; son tampon tohumlama icin gecici).
#define RNG_U_SLOTS 80
#define RNG_BUF_SLOTS 171

// Arena dogrusal bir kayittir (G25: surec omurlu global yok): sahibi firca arenasidir (draw_engine/brush.dats
// BrushArena), rng_arena_new ile kurulur, rng_arena_free ile serbest birakilir; her islem `&` ile odunc alir.
// Kayit yalniz draw_engine icinde gorulur (tek tuketici brush.dats).
vtypedef RngArena = @{
    g_alive = arrayptr(bool, RNG_CAP),
    g_pos = arrayptr(RngPos, RNG_CAP),
    g_u = arrayptr(double, RNG_U_SLOTS),
    g_buf = arrayptr(double, RNG_BUF_SLOTS)
}

fun rng_arena_new():<!wrt> RngArena = "ext#rng_arena_new"
fun rng_arena_free(rs: RngArena):<!wrt> void = "ext#rng_arena_free"

// Uretecten sonraki sayi [0, 1). Yuva olu ise once tohum 1 ile kurulur (ilk kullanim).
fun rng_double_next(h: RngH, rs: &RngArena):<!wrt> double = "ext#rng_double_next"
// Yuvayi birakir (sonraki okuma yeniden tohumlar); zaten olu yuvada etkisizdir (yinelenebilir birakma).
fun rng_double_free(h: RngH, rs: &RngArena):<!wrt> void = "ext#rng_double_free"
fun rand_gauss(h: RngH, rs: &RngArena):<!wrt> float = "ext#rand_gauss"
