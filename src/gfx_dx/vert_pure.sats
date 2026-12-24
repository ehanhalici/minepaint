// src/gfx_dx/vert_pure.sats
// SAF (`:<!wrt>`: yalniz odunc diziye yazar): cizim komutlarinin ucgen listesine cevrilmesi. Direct3D 11'de dortgen, dortgen
// seridi, yelpaze ve cizgi halkasi yoktur; hepsi burada bagimsiz ucgenlere bolunur (GL ve CPU arka ucuyla ayni bolme ve
// ayni sira). Donusumler de burada, koselere uygulanir: golgelendirici koseyi oldugu gibi gecirir, sabit tampon yoktur.
//
// Koseler once cagiranin dizisine (Verts, BATCH_N yer) yazilir; kabuk (dx_store.dats) dolu kismi GPU halkasina kopyalar ve tek
// cagriyla cizer. Her islevin yazdigi kose sayisi TIPTEDIR: dizi disina yazan ya da yer birakmayan cagri derlenmez.
staload "gfx/draw_cmd.sats"
staload "canvas/layer_box.sats"
staload "canvas/dab_pure.sats"
staload "canvas/tile_pure.sats"

// Kose: kirpma uzayi konumu (x saga, y yukari, [-1, 1]), doku koordinati (v = 0: dokunun 0. satiri), renk. Bellek duzeni alan
// sirasidir (8 float, dolgu yok); giris duzeni (gfx_dx/gpu.dats layout_make) ayni ofsetleri okur: dx.vert_layout ispati.
#define VERT_BYTES 32u
#define VERT_UV_AT 8u
#define VERT_COLOR_AT 16u
typedef Vert = @{x = float, y = float, u = float, v = float, r = float, g = float, b = float, a = float}

// Komut basina en cok kose: cerceve (4 dortgen).
#define CMD_VERTS 24
#define DAB_VERTS 96
#define BATCH_N 3072
vtypedef Verts = arrayptr(Vert, BATCH_N)
fun verts_new():<!wrt> Verts = "ext#dx_verts_new"

// Hedef pikseli (x saga, y satir sirasinda: 0. satirin ust kenari 0) -> kirpma uzayi: X = ax x - 1, Y = 1 - ay y. Satir 0 her
// hedefte dokunun ilk satiridir: tile'da ALT kenar (canvas/tile_pure.sats FboPt), pencerede ust kenar.
typedef Proj = @{ax = float, ay = float}
fun proj_tile():<> Proj
// Pencere bolgesi; bos boyutta 0 (hicbir piksel).
fun proj_of(w: int, h: int):<> Proj
fun proj_x(p: Proj, x: float):<> float
fun proj_y(p: Proj, y: float):<> float

// D3D11_VIEWPORT'un sayilari.
typedef PortF = @{x = float, y = float, w = float, h = float}
fun port_tile():<> PortF
fun port_window(w: int, h: int):<> PortF
fun port_canvas(v: CanvasView):<> PortF

// --- Dab: iki yelpaze (once sert cekirdek), on-carpilmis renk ---
fun dab_verts(
    vs: !Verts, cmd: DabCmd,
    tx: TileCoord,
    ty: TileCoord
):<!wrt> [n:pos | n <= DAB_VERTS] int(n)

// --- Tile dortgeni: konum cam + zoom d, renk 1 ---
fun tile_verts(vs: !Verts, v: CanvasView, q: TileQuad):<!wrt> int(6)

// --- Arayuz yorumlayicisi ---
// Dock yedeginin (pencere boyunda doku) doku koordinatlari: s -> u0 + s du, t -> (1 - t) dv (komutlarda t = 0 alttadir).
typedef DockMap = @{u0 = float, du = float, dv = float}
fun dock_map_none():<> DockMap
fun dock_map(d: DockPhys, w: int, h: int):<> DockMap

// Yorumlayicinin durumu: n acik ilkelin bekleyen kosesi (3'te doyar), p0..p2 onlar, gecerli renk, tex: dock dokusu acik.
typedef UiPen = @{
    scale = float,
    proj = Proj,
    prim = Prim,
    n = natLte(3),
    p0 = Vert,
    p1 = Vert,
    p2 = Vert,
    cr = float,
    cg = float,
    cb = float,
    ca = float,
    tex = bool,
    dock = DockMap
}
fun tri_none():<> UiPen
fun tri_begin(v: UiView, dock: DockMap):<> UiPen

// Tek komut: dizideki n bekleyen koseye en cok CMD_VERTS eklenir (m). Koseler birikir: liste sirasi cizim sirasidir, yani
// ayni durumdaki ilkeller tek cagriyla cizilse de sonuc aynidir. draw: m kose simdi, doku kipi tex ile cizilir ve dizi
// bosalir (doku kipi degisti ya da yer azaldi); draw = false iken bir komutluk yer daha vardir (tipte).
typedef Pending = [n:nat | n <= BATCH_N - CMD_VERTS] int(n)
typedef PenStep(n:int) = [b:bool][m:int | n <= m; m <= n + CMD_VERTS; b || m <= BATCH_N - CMD_VERTS] @{
    draw = bool(b),
    tex = bool,
    m = int(m)
}
fun tri_cmd{n:nat | n <= BATCH_N - CMD_VERTS}(p: &UiPen, vs: !Verts, n: int(n), c: DrawCmd):<!wrt> PenStep(n)

fun verts_any(n: int):<> bool
// Dizinin ilk n kosesi eslenmis bellege.
fun verts_copy{l:addr}{n:nat | n <= BATCH_N}(
    pf: !array_v(Vert?, l, n) >> array_v(Vert, l, n) | vs: !Verts, p: ptr(l), n: int(n)
):<!wrt> void

// --- Kose halkasi (GPU tamponu) ---
// u: son yenilemeden beri yazilmis kose. Siradaki n kose v'den baslar: yer varsa v = u (eski koselere dokunulmaz, ekran
// karti onlari okuyor olabilir: MAP_KEEP), yoksa halka yenilenir ve v = 0 (surucu yeni bellek verir: MAP_FRESH).
#define RING_N 65536
#define RING_BYTES 2097152u
#define MAP_FRESH 4
#define MAP_KEEP 5
stadef map_from(mode:int, u:int, v:int): bool = (mode == MAP_KEEP && v == u) || (mode == MAP_FRESH && v == 0)
fun ring_plan{u,n:nat | u <= RING_N; n <= RING_N}(
    u: int(u), n: int(n)
):<> [mode,v:int | map_from(mode, u, v); v >= 0; v + n <= RING_N] @(int(mode), int(v))
fun ring_after{v,n:nat | v + n <= RING_N}(v: int(v), n: int(n)):<> int(v + n)
