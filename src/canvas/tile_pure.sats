// src/canvas/tile_pure.sats
// SAF (etki kaniti yok, GL yok; M008): katman tile tablosunun indeks/karma/yoklama aritmetigi, tile olusturma
// karari ve tile cizim geometrisi (ortografi, gorunurluk, tile dortgeni). GL kabugu (canvas/layer.dats) bu
// fonksiyonlarin urettigi duz kayitlari GL cagrilarina cevirir; kendisi hesap yapmaz. Arena dizileri (karma tablosu,
// tile koordinatlari) cagirandan `!` ile odunc gelir: saf fonksiyonlar diziyi okur ya da tek yuvaya yazar, etki
// yapmaz. Gerceklemesi canvas/tile_pure.dats.
staload "canvas/layer_box.sats"
staload "sys/units.sats"

// Acik adreslemeli karma tablosu: katman basina TABLE_SIZE yuva (> MAX_TILES: bos yuva her zaman bulunur).
#define TABLE_SIZE 8192
#define NO_ENTRY (~1)
#define TABLE_ARR (LAYER_CAP * TABLE_SIZE)

typedef LIx = natLt(LAYER_CAP)
typedef SlotIx = natLt(TABLE_SIZE)
// Tablo girdisi: NO_ENTRY (~1) ya da tile.
typedef Entry = [e:int | e >= ~1; e < TILE_ARR] int(e)
// Katmandaki tile sayisi: tipte [0, MAX_TILES] araligindadir.
typedef TileCount = [n:nat | n <= MAX_TILES] int(n)

// (katman, katman ici sira) -> tile tutamaci.
fun tile_idx{l:nat | l < LAYER_CAP}{i:nat | i < MAX_TILES}(l: int(l), i: int(i)):<> TileIx
// Cizim sirasi: en yeni tile once (i. sirada n - 1 - i. tile; eski bagli liste sirasi).
fun tile_newest{n:nat | n <= MAX_TILES}{i:nat | i < n}(l: LIx, n: int(n), i: int(i)):<> TileIx

// Tile arama: @(bulundu_mu, tile). Olcu TABLE_SIZE - i (yakit yok).
fun tile_lookup(
    table: !arrayptr(Entry, TABLE_ARR),
    txs: !arrayptr(TileCoord, TILE_ARR),
    tys: !arrayptr(TileCoord, TILE_ARR),
    l: LIx,
    tx: TileCoord,
    ty: TileCoord
):<> [b:bool][t:nat | t < TILE_ARR; b || t == 0] @(bool(b), int(t))

// Tile olusturma karari (GL'den ONCE): katman dolu degilse (n < MAX_TILES) ve tabloda bos yuva varsa
// ok = true, yeni tile tutamaci, yazilacak yuva ve yeni sayac. Aksi halde ok = false (tipli ret: tile olusturulmaz,
// dab o tile'a cizilmez; eskiden tablo dolulugu olumcul duruyordu). Kabuk ok iken GL dokusunu/FBO'sunu
// kurar, sonra tile_commit_slot ile tabloya yazar ve sayaci next_count yapar.
// Tipte: ok = false ise slot = 0 (tile ve next_count ret kolunda bos degil: tile = tile_idx(l, n), next_count = n).
typedef TileCreatePlan = [b:bool][s:nat | s < TABLE_SIZE; b || s == 0] @{
    ok = bool(b),
    tile = TileIx,
    slot = int(s),
    next_count = TileCount
}

fun tile_create_plan(
    table: !arrayptr(Entry, TABLE_ARR),
    l: LIx,
    n: TileCount,
    tx: TileCoord,
    ty: TileCoord
):<> TileCreatePlan
// --- Yedek halka: calisilan kare ve sekiz komsusu ---
// Odak: gorunumun ortasindaki tile (canvas/view_pure.sats view_focus). known = false: odak yok (kamera sayi degil), halka
// bostur. DEGISMEZ (canvas/layer.dats): arka ucun elindeki bos tile sayisi >= odagin halkasinda henuz kurulmamis tile
// sayisi. Bu yuzden halkanin icine cizmek yeni bellek istemez ve reddedilemez; bellek yalniz odak degisirken ve halkanin
// disina cizerken istenir.
typedef Focus = @{known = bool, l = LIx, fx = TileCoord, fy = TileCoord}
#define RING_N 9
#define TILE_NEED_MAX 10
typedef RingCount = natLte(RING_N)
// Bir tile kurulurken elde olmasi gereken bos tile sayisi: kurulacak olan dahil.
typedef TileNeed = [n:pos | n <= TILE_NEED_MAX] int(n)

fun focus_none():<> Focus
fun focus_same(a: Focus, b: Focus):<> bool
// Halkada henuz kurulmamis tile sayisi (koordinat araligi disi yer sayilmaz: orada tile kurulamaz).
fun ring_missing(
    table: !arrayptr(Entry, TABLE_ARR),
    txs: !arrayptr(TileCoord, TILE_ARR),
    tys: !arrayptr(TileCoord, TILE_ARR),
    f: Focus
):<> RingCount
// (l, tx, ty) odagin halkasinda mi.
fun ring_has(f: Focus, l: LIx, tx: TileCoord, ty: TileCoord):<> bool
// Katman l'de henuz kurulmamis (tx, ty) kurulurken gereken bos tile (kurulacak olan dahil). Halkanin icindeyse o zaten
// eksiklerden biridir: gereken ring_missing'dir (>= 1; tam sayim: tests/gfx_cpu/cam_main.c) ve degismez onu saglar.
// Disindaysa bir fazlasi gerekir: kurulduktan sonra halkanin yedegi yine tamdir.
fun ring_need(
    table: !arrayptr(Entry, TABLE_ARR),
    txs: !arrayptr(TileCoord, TILE_ARR),
    tys: !arrayptr(TileCoord, TILE_ARR),
    f: Focus,
    l: LIx,
    tx: TileCoord,
    ty: TileCoord
):<> TileNeed

fun tile_commit_slot(table: !arrayptr(Entry, TABLE_ARR), l: LIx, s: SlotIx, e: TileIx):<!wrt> void

// --- Cizim geometrisi: uc cerceve (sys/units.sats) ---
// Dunya (WorldPt: y asagi), tile FBO pikseli (FboPt: tile'in sol-alt kosesinden, y yukari) ve doku koordinati
// (TexCoord: [0, 1]^2). Aralarindaki tek donusum tile cercevesidir (TileFrame): tile ortografisi (tile_ortho_of, FBO'ya
// cizerken dunya -> FBO), dab'in tile'da yazdigi bloklar (history_pure.sats dab_blocks) ve tile dortgeninin doku
// koordinatlari (tile_draw_plan) AYNI tile_frame / world_to_fbo / fbo_to_tex'ten gelir; eskiden ayni ifade uc yerde
// elle tutuluyordu. Bir dunya noktasini FBO noktasi yerine (or. disk_blocks'a) vermek tip hatasidir
// (tests/negative/dab_blocks_world_y.dats).

// Tile cercevesi: tile'in FBO kokunun (sol-ALT kose) dunya koordinati: ox = tx*1024, oy = ty*1024 + 1024. |t| <= 2^20
// oldugundan ikisi de float'ta kesindir.
typedef TileFrame = @{ox = float, oy = float}

fun tile_frame(tx: TileCoord, ty: TileCoord):<> TileFrame
// Dunya -> FBO pikseli: fx = wx - ox, fy = oy - wy (y ters doner).
fun world_to_fbo(f: TileFrame, p: WorldPt):<> FboPt
// FBO pikseli -> doku koordinati: ts = fx / 1024, tt = fy / 1024 (2^-10 ile carpim, kesin).
fun fbo_to_tex(q: FboPt):<> TexCoord

// Tile FBO'su icin ortografi (glOrtho argumanlari: sol, sag, alt, ust; yakin/uzak sabit). world_to_fbo'nun GL esidir:
// sol = ox, alt = oy (FBO satir 0), ust = oy - 1024, sag = ox + 1024.
typedef TileOrtho = @{
    left = double,
    right = double,
    bottom = double,
    top = double
}

fun tile_ortho_of(tx: TileCoord, ty: TileCoord):<> TileOrtho

// Gorunen dunya dikdortgeni (kamera + pencere boyutundan, canvas/view_pure.sats view_rect).
typedef ViewRect = @{
    l = float,
    t = float,
    r = float,
    b = float
}

// Tile'in ekrana cizilen dortgeni: tile'in tam dunya dikdortgeni [tx*1024, tx*1024 + 1024] (doku koordinatlari
// [0, 1], kabuk render_tile_quad). Komsu tile'larin ortak kenari bit bit aynidir (|t| * 1024 <= 2^30 float'ta kesin),
// yani GL tarama kurali her ekran pikselini tam bir tile'a verir: bosluk ve cift karisim yoktur. Tasirma (eski
// 0.5 / zoom "bleed") ortak kenarda 1 ekran piksellik seridi iki kez karistiriyordu (yari saydam boyada dikis).
// Doku koordinatlari kose (x0, y0) icin tex0, (x1, y1) icin tex1'dir (fbo_to_tex(world_to_fbo(...)): tex0 = (0, 1),
// tex1 = (1, 0)); diger iki kose bilesenleri karistirir.
typedef TileQuad = @{
    x0 = float,
    y0 = float,
    x1 = float,
    y1 = float,
    tex0 = TexCoord,
    tex1 = TexCoord
}

// @(gorunur_mu, dortgen): gorunmeyen tile cizilmez.
fun tile_draw_plan(tx: TileCoord, ty: TileCoord, view: ViewRect):<> @(bool, TileQuad)
