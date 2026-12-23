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
vtypedef TilePx1024 = arrayptr(TilePixel, TILE_N)

// Fiziksel tile havuzu: bir katmanin butun tile'lari (MAX_TILES). Yuva SlotE = ~1 ise tile henuz kurulmamistir.
#define POOL_N 4096
typedef PoolIx = natLt(POOL_N)
typedef SlotE = [s:int | ~1 <= s; s < POOL_N] int(s)

// Geri al havuzu: PATCH_CAP (16384) yama x 64 x 64 piksel (canvas/history_pure.sats PatchInfo.slot sirasiyla).
#define PATCH_N 4096
#define UNDO_N 67108864

// Birlestiricinin satir tamponu: 4 x 8192 piksel (frame_pure.dats gather_row).
#define LINE_N 32768

// Karisim kaynagi: hedef renk (kanal x 128, [0, 32640]; ca = 32640 boya, ca = 0 silgi) ve kapsama s / 65536
// (dab_kern_pure). Tipte cr, cg, cb <= ca: karisim on-carpilmis degismezi korur.
#define CQ_MAX 32640
#define COVER_MAX 65536
typedef SrcI(ca:int, cr:int, cg:int, cb:int) = @{ca = int(ca), cr = int(cr), cg = int(cg), cb = int(cb)}
typedef Src = [ca,cr,cg,cb:nat | ca <= CQ_MAX; cr <= ca; cg <= ca; cb <= ca] SrcI(ca, cr, cg, cb)
typedef Cover = natLte(COVER_MAX)
