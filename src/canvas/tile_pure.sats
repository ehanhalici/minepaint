// src/canvas/tile_pure.sats
// SAF (etki kaniti yok, GL yok; M008): katman tile tablosunun indeks/karma/yoklama aritmetigi, tile olusturma
// karari ve tile cizim geometrisi (ortografi, gorunurluk, tile dortgeni). GL kabugu (canvas/layer.dats) bu
// fonksiyonlarin urettigi duz kayitlari GL cagrilarina cevirir; kendisi hesap yapmaz. Arena dizileri (karma tablosu,
// tile koordinatlari) cagirandan `!` ile odunc gelir: saf fonksiyonlar diziyi okur ya da tek yuvaya yazar, etki
// yapmaz. Gerceklemesi canvas/tile_pure.dats.
staload "canvas/layer_box.sats"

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
fun tile_commit_slot(table: !arrayptr(Entry, TABLE_ARR), l: LIx, s: SlotIx, e: TileIx):<!wrt> void

// --- Cizim geometrisi ---

// Tile FBO'su icin ortografi (glOrtho argumanlari: sol, sag, alt, ust; yakin/uzak sabit).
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
typedef TileQuad = @{
    x0 = float,
    y0 = float,
    x1 = float,
    y1 = float
}

// @(gorunur_mu, dortgen): gorunmeyen tile cizilmez.
fun tile_draw_plan(tx: TileCoord, ty: TileCoord, view: ViewRect):<> @(bool, TileQuad)
