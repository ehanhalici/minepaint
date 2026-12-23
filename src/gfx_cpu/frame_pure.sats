// src/gfx_cpu/frame_pure.sats
// SAF (`:<!wrt>`: yalniz odunc diziye yazar): pencere goruntusunun dikdortgenleri ve tuval birlestiricisi.
// Goruntu win/image_box.sats WinPixel dizisidir (y asagi); tile pikseli (TilePixel) ayri tiptir: biri otekinin yerine yazilamaz
// (tests/negative/cpu_tile_as_screen.dats).
staload "sys/nzfloat.sats"
staload "win/image_box.sats"
staload "canvas/tile_pure.sats"
staload "canvas/history_pure.sats"
staload "gfx/draw_cmd.sats"
staload "gfx_cpu/px.sats"

// --- Dikdortgenler: yari acik piksel araliklari, goruntu icinde ---
typedef EdgePx = natLte(IMAGE_SIDE)
typedef Clip = [x0,x1,y0,y1:nat | x0 <= x1; x1 <= IMAGE_SIDE; y0 <= y1; y1 <= IMAGE_SIDE] @{
    x0 = int(x0),
    x1 = int(x1),
    y0 = int(y0),
    y1 = int(y1)
}

// Bir kenarin (fiziksel piksel, float) ilk pikseli: merkezi (p + 1/2) kenardan sonra gelen en kucuk p, goruntuye
// kirpilir (tests/proofs/kern_gfx_cpu.c p_edge_px). TEK kenar kurali: ortak kenari bit bit ayni olan iki sekil (komsu tile'lar, komsu ucgenler) her
// pikseli tam bir kez boyar: bosluk ve cift karisim yoktur.
fun edge_px(x: float):<> EdgePx
fun px_of_int(i: int):<> EdgePx
fun clip_of(x0: EdgePx, x1: EdgePx, y0: EdgePx, y1: EdgePx):<> Clip
fun clip_none():<> Clip
fun clip_is_none(c: Clip):<> bool
// Kenarlarin bos olmayan dikdortgen verdigi TIPTE ogrenilir (gonderimin on kosulu).
fun edges_span{x0,x1,y0,y1:int}(x0: int(x0), x1: int(x1), y0: int(y0), y1: int(y1)):<> bool(x0 < x1 && y0 < y1)
fun clip_meet(a: Clip, b: Clip):<> Clip
// Ikisini de iceren en kucuk dikdortgen (bos olan yok sayilir).
fun clip_join(a: Clip, b: Clip):<> Clip
// a, b'nin icinde mi (bos dikdortgen her seyin icindedir).
fun clip_within(a: Clip, b: Clip):<> bool

// Dikdortgenin w x h goruntunun icinde kalan kismi: kenarlarin goruntude oldugu TIPTE ogrenilir.
typedef ClipIn(w:int,h:int) = [x0,x1,y0,y1:nat | x0 <= x1; x1 <= w; y0 <= y1; y1 <= h] @{
    x0 = int(x0),
    x1 = int(x1),
    y0 = int(y0),
    y1 = int(y1)
}
fun clip_in{w,h:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:int}(c: Clip, d: ImageDim(w, h, n)):<> ClipIn(w, h)

// --- Pikseller ---
// Satir y'nin ilk pikselinin indeksi o = y w; satirin tamami dizidedir (o + w <= n), goruntunun boy kanitindan.
fun{} row_at{w,h,n:nat | n <= IMAGE_N}{y:nat | y < h}(d: ImageDim(w, h, n), y: int(y)):<> [o:nat | o + w <= n] int(o)
fun xpixel_of(r: float, g: float, b: float):<> WinPixel
fun rect_fill{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}(fr: !ImagePx(n), d: ImageDim(w, h, n), c: Clip, p: WinPixel):<!wrt> void
// Iki goruntu ayni boyuttadir.
fun rect_copy{l:addr}{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}(
    dst: !arrayptr(WinPixel, l, n),
    src: !ImagePx(n),
    d: ImageDim(w, h, n),
    c: Clip
):<!wrt> void

// Boyutu degisen dock yedegi: k dikdortgeninin iki goruntude de bulunan kismi ayni yere kopyalanir.
fun image_carry{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}{v,g,m:nat |
    v <= IMAGE_SIDE;
    g <= IMAGE_SIDE;
    m <= IMAGE_N
}(dst: !ImagePx(n), d: ImageDim(w, h, n), src: !ImagePx(m), e: ImageDim(v, g, m), k: Clip):<!wrt> void

// --- Tuval birlestirme ---
// Ekran -> tile: ekrandaki x piksel merkezinin tile sutunu (x + 1/2 - xs) inv, tile'in ust kenarindan satiri (y + 1/2 - ys) inv.
typedef TileMap = @{xs = float, ys = float, inv = float, zoom = float}

fun view_clip(v: CanvasView):<> Clip
fun tile_map(v: CanvasView, x0: float, y0: float):<> TileMap
// Tile'in ekranda boyadigi pikseller (tuval bolgesine kirpik); komsu tile'lar kenari paylasir (edge_px).
fun tile_clip(v: CanvasView, q: TileQuad):<> Clip
// Tile'in br bloklari degistiginde rengi degisebilecek pikseller: cift dogrusal ornekleme bir komsu tekseli de okur.
// Tile sinirina kirpik DEGILDIR (kenar blogunda o yan aciktir): cagiran tile_clip ile keser.
fun dirty_clip(m: TileMap, br: BlockRange):<> Clip
fun blocks_none():<> BlockRange
fun blocks_join(a: BlockRange, b: BlockRange):<> BlockRange

// Tile'in c dikdortgenindeki pikselleri goruntuye bindirilir: GL_LINEAR gibi cift dogrusal ornekleme (8 bit agirlik,
// GL_CLAMP_TO_EDGE), sonra on-carpilmis bindirme  c' = c + d (255 - a) / 255  (en yakina). TIPTE: ornek on-carpilmis
// kalir (r, g, b <= a) ve sonuc [0, 255] icindedir.
// line: satir tamponu (icerigi cagrilar arasinda anlamsizdir).
vtypedef LinePx = arrayptr(TilePixel, LINE_N)
fun tile_onto{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}(
    fr: !ImagePx(n),
    d: ImageDim(w, h, n),
    line: !LinePx,
    px: !TilePx1024,
    m: TileMap,
    c: Clip
):<!wrt> void
