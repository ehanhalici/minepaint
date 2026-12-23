// src/gfx_cpu/px.sats
// SAF VERI YUZU: CPU arka ucunun piksel tipleri. Degismez TIPTEDIR (assume yok): kanallar indeksli bayttir ve tile
// pikselinde 0 <= r, g, b <= a <= 255 (on-carpilmis renk, canvas/layer_box.sats TILE_ENC) kayit tipinin kosuludur; bunu
// bozan bir piksel kurulamaz (tests/negative/cpu_pixel_not_premul.dats). Bellek duzeni alan sirasidir (b, g, r, a: dort bayt,
// dolgu yok), yani little-endian 0xAARRGGBB; paketleme/acma aritmetigi yoktur.
staload "canvas/layer_box.sats"

typedef TilePixelI(a:int, r:int, g:int, b:int) = @{
    pb = uchar(b),
    pg = uchar(g),
    pr = uchar(r),
    pa = uchar(a)
}
typedef TilePixel = [a,r,g,b:nat | a <= 255; r <= a; g <= a; b <= a] TilePixelI(a, r, g, b)

// Tile: 1024 x 1024 piksel, satir 0 = tile'in ALT kenari (FBO cercevesi, canvas/tile_pure.sats FboPt; GL arka ucu ile
// ayni): blok ve yama koordinatlari (canvas/history_pure.sats) iki arka ucta ayni pikseli gosterir.
#define TILE_SIDE 1024
#define TILE_N 1048576
vtypedef TilePx1024 = [l:agz] arrayptr(TilePixel, l, TILE_N)

// Tile'in yeri: pikselleri ya da (henuz ayrilmadiysa) NULL ve SIFIR oge. Dolu mu sorusu spare_pure.sats px_here'dir;
// sorulmadan piksele erisim tipten gecmez.
vtypedef TileCell = [l:agez][m:nat | (l > null && m == TILE_N) || (l == null && m == 0)] arrayptr(TilePixel, l, m)

// Geri al yamalari: yama = 64 x 64 = 4096 piksel; bir piksel parcasi (canvas/history_pure.sats CHUNK_PATCHES = 256 yama)
// tam bir tile dizisidir (256 * 4096 = TILE_N). UNDO_LIMIT: en cok kac parca istenir (1 parca = 4 MB; en cok
// UNDO_CHUNKS). Kucuk bellekli hedefte dusurulur: gecmis kisalir, baska bir sey degismez.
#define PATCH_N 4096
#define UNDO_LIMIT 64

// Birlestiricinin satir tamponu: 4 x 8192 piksel (frame_pure.dats gather_row).
#define LINE_N 32768

// Karisim kaynagi: hedef renk (kanal x 128, [0, 32640]; ca = 32640 boya, ca = 0 silgi) ve kapsama s / 65536
// (dab_kern_pure). Tipte cr, cg, cb <= ca: karisim on-carpilmis degismezi korur.
#define CQ_MAX 32640
#define COVER_MAX 65536
typedef SrcI(ca:int, cr:int, cg:int, cb:int) = @{ca = int(ca), cr = int(cr), cg = int(cg), cb = int(cb)}
typedef Src = [ca,cr,cg,cb:nat | ca <= CQ_MAX; cr <= ca; cg <= ca; cb <= ca] SrcI(ca, cr, cg, cb)
typedef Cover = natLte(COVER_MAX)
