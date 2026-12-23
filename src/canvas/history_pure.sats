// src/canvas/history_pure.sats
// SAF (etki kaniti yok, GL yok, log yok, saat yok; M008): geri al / yinele gecmisinin DEFTERI. Duz dogrusal gecmis:
// en cok HIST_CAP kayit (vurus), kayit = havuzdaki ardisik yama araligi; yama = 1024x1024 tile'in 64x64 blogu.
// Kabuk (sonraki dilimler) yamalari GPU havuzuna kaydeder ve geri/ileri alirken her yamayi tile ile TAKAS eder
// (takas kendi tersidir: ayni yama hem geri almaya hem yinelemeye yarar); bu dosya yalniz kimin hangi yuvada
// oldugunu, hangi kayitlarin geri alinabilir / yinelenebilir oldugunu tutar ve veriyi dondurur.
//
// Bellek: hist_new sabit dizileri ve ILK parcayi ayirir. Kayitlar isaretci degil indeks tasir; diziler ardisiktir.
//
// Kapasite parca parca buyur. Bir parca CHUNK_PATCHES yamadir: pikselleri canvas/past.sats kutusundadir (gfx/gfx.sats GfxUndo), isaret
// sayfasi buradadir (canvas/mark_pure.sats). Parca sayisi ck TIPTEDIR: 1 <= ck <= UNDO_CHUNKS, sayfa sayisi da ayni ck'dir;
// halka [0, ck * CHUNK_PATCHES) yuvalarinda doner. Kullanilan bolge halkanin sonuna dayaninca (hist_room want) kabuk yeni
// parca ister ve hist_grow ile verir. Parca gelmezse halka o anda basa sarar: yeni yama en eski kaydin yerine yazilir.
// Ilk parca acilista kuruldugundan saracak yer her zaman vardir. Buyume yalniz bolge sarmamisken olur, yani tutulan
// hicbir kaydin yuvasi degismez.
//
// Yama yuvasi = yama halkasi indeksi; GPU atlasi: atlas = yuva / 4096, ax = (yuva mod 64) * 64, ay = ((yuva / 64) mod 64) * 64
// (4 atlas x 64x64 yama x 64 piksel = 4096x4096 piksel). Blok koordinatlari tile'in FBO piksel uzayindadir
// (satir 0 = tile'in ALT kenari: tile ortografisi bottom = ty*1024 + 1024, top = ty*1024; canvas/tile_pure.dats
// tile_ortho_of): yamanin tile piksel kosesi (bx * 64, by * 64).
//
// Vurus protokolu: hist_begin, N x hist_claim (bir blok ilk kez DEGISMEDEN once; sonuc ClaimSlot ise kabuk blogu
// o yuvaya kaydeder), hist_commit. Vurus acikken (bir yama alinmisken) hist_undo / hist_redo NoEntry doner.
// Yineleme dali ilk GERCEK claim'de kesilir (yama almayan vurus gecmise dokunmaz). Havuz dolarsa en eski kayitlar
// atilir; hic kayit kalmadiysa vurus tasar (ClaimOverflow) ve hist_commit gecmisin TAMAMINI siler (vurus geri
// alinamaz). Gerceklemesi canvas/history_pure.dats.
staload "canvas/layer_box.sats"
staload "canvas/dab_pure.sats"
staload "canvas/mark_pure.sats"
staload "sys/units.sats"

#define HIST_CAP 1000
#define PATCH_CAP 16384
#define BLOCK 64
#define ATLAS_PATCHES 4096

typedef HistIx = natLt(HIST_CAP)
typedef HistCount = natLte(HIST_CAP)
typedef PatchIx = natLt(PATCH_CAP)
typedef PatchCount = natLte(PATCH_CAP)
typedef AtlasIx = natLt(4)
typedef AtlasPx = natLt(4096)
typedef TilePx = natLt(1024)

// Kayit halkasi girdisi: yama halkasinda pstart'tan baslayan pcount ardisik yama (halka sarar).
typedef HEntry = [s,c:int | 0 <= s; s < PATCH_CAP; 0 <= c; c <= PATCH_CAP] @{
    pstart = int(s),
    pcount = int(c)
}

// Yama halkasi girdisi: hangi tile'in hangi 64x64 blogu.
typedef HPatch = [t,x,y:int |
    0 <= t;
    t < TILE_ARR;
    0 <= x;
    x < BLOCKS_PER_SIDE;
    0 <= y;
    y < BLOCKS_PER_SIDE
] @{
    tile = int(t),
    bx = int(x),
    by = int(y)
}

// Kayit halkasi sayaclari: head = en eski kaydin halka indeksi, len = tutulan kayit, cursor = uygulanmis kayit
// (kayitlar [cursor, len) yinelenebilir).
typedef HistRing = [hd,ln,cu:int |
    0 <= hd;
    hd < HIST_CAP;
    0 <= ln;
    ln <= HIST_CAP;
    0 <= cu;
    cu <= ln
] @{
    head = int(hd),
    len = int(ln),
    cursor = int(cu)
}

// Yama halkasi sayaclari: ptail = en eski kullanilan yama, phead = sonraki bos yuva, pused = kullanilan yama
// (kayitlarin yamalari + acik vurusun yamalari), chunks = eldeki parca. Yuvalar eldeki parcalarin icindedir.
typedef HistPoolI(pt:int,ph:int,pu:int,ck:int) = @{
    ptail = int(pt),
    phead = int(ph),
    pused = int(pu),
    chunks = int(ck)
}
typedef HistPool(ck:int) = [pt,ph,pu:nat |
    pt < CHUNK_PATCHES * ck;
    ph < CHUNK_PATCHES * ck;
    pu <= CHUNK_PATCHES * ck
] HistPoolI(pt, ph, pu, ck)

// Acik vurus: first/count = vurusun ilk yamasi ve sayisi, overflow = havuz tasti.
typedef HistStroke = [cf,cc:int | 0 <= cf; cf < PATCH_CAP; 0 <= cc; cc <= PATCH_CAP] @{
    first = int(cf),
    count = int(cc),
    overflow = bool
}

vtypedef HistRec(ck:int) = @{
    entries = arrayptr(HEntry, HIST_CAP),
    patches = arrayptr(HPatch, PATCH_CAP),
    home = arrayptr(PatchIx, TILE_ARR),
    marks = Marks(ck),
    ring = HistRing,
    pool = HistPool(ck),
    stroke = HistStroke
}

// DEGISMEZ: kayit i (mantiksal, 0 <= i < len) halka yuvasi (head + i) mod HIST_CAP'tadir; kayitlarin yamalari
// ptail'den baslayarak kayit sirasiyla ardisiktir, ardindan acik vurusun yamalari gelir (phead = sonuncunun ardi).
// Acik vurusun bir tile'dan aldigi ILK yamanin yuvasi home[tile]'dir ve o yuvanin isaretleri (mark_pure) tile'in bu vurusta
// alinan bloklaridir. home[tile] ancak yuva acik vurusun araligindaysa (stroke_holds) ve yama o tile'inkiyse gecerlidir:
// vurus tile'dan bir sey almadiysa araliktaki hicbir yama onun degildir, yani eski bir deger gecerli gorunmez. Bir yuva bir
// vurusta en cok bir kez alinir (halka vurusun kendi yamasini ezmez, tasar), yani isaretleri baska tile ile paylasilmaz.
// Parca sayisi ck defterin tip indeksidir: pikselleri tutan havuz (gfx/gfx.sats GfxUndo) ona canvas/past.sats'ta baglanir.
datavtype Hist(int) =
    | {ck:int | 1 <= ck; ck <= UNDO_CHUNKS} HIST(ck) of (HistRec(ck))

fun hist_new():<!wrt> Hist(1) = "ext#hist_new"
fun hist_free{ck:int}(h: Hist(ck)):<!wrt> void = "ext#hist_free"

// Yeni vurus: sayac ve tasma bayragi sifirlanir. Onceki vurus commit edilmemis yama almissa o yamalar geri verilir (halka
// ardisikligi korunur). Yineleme dalini KESMEZ.
fun hist_begin{ck:int}(h: !Hist(ck)):<!wrt> void

// Bu blogun alinmasi yeni bir parca istiyor mu: kullanilan bolge halkanin sonuna dayandi ve parca tavanina ulasilmadi
// (tipte: want ise ck < UNDO_CHUNKS). need: buyuduktan sonraki parca sayisi. hist_claim'den ONCE sorulur; hayirsa hicbir sey
// degismez.
typedef RoomAsk(ck:int) = [b:bool | ~b || ck < UNDO_CHUNKS] @{
    want = bool(b),
    need = int(ck + 1)
}
fun hist_room{ck:int}(h: !Hist(ck), tile: TileIx, bx: BlockIx, by: BlockIx):<> RoomAsk(ck)
// Yeni parcanin sayfasi: en cok bir parca eklenir (tipte). Yalniz bolge halkanin sonuna dayaliyken ve tavan
// altinda; aksi halde sayfa birakilir ve hicbir sey degismez.
fun hist_grow{ck:int | ck < UNDO_CHUNKS}(
    h: !Hist(ck) >> Hist(i),
    p: MarkPage
):<!wrt> #[i:int | ck <= i; i <= ck + 1] void

datatype ClaimKind =
    | ClaimSkip
    | ClaimOverflow
    | ClaimSlot

// kind = ClaimSlot ise slot/atlas/ax/ay yamanin havuz yuvasi ve atlas konumudur; diger kiplerde hepsi 0'dir.
typedef ClaimResult = @{
    kind = ClaimKind,
    slot = PatchIx,
    atlas = AtlasIx,
    ax = AtlasPx,
    ay = AtlasPx
}

fun hist_claim{ck:int}(h: !Hist(ck), tile: TileIx, bx: BlockIx, by: BlockIx):<!wrt> ClaimResult

datatype CommitResult =
    | CommitNone
    | CommitEntry
    | CommitOverflow

fun hist_commit{ck:int}(h: !Hist(ck)):<!wrt> CommitResult

// Geri al / yinele: found = false ise kayit yoktur (pstart = pcount = 0); aksi halde kayit araligi (yama halkasinda
// pstart'tan pcount yama) ve imlec bir kayit hareket etmistir. Kabuk araligin her yamasini tile ile takas eder.
// Tipte: found = false ise pstart = pcount = 0 (b || ...).
typedef EntryRange = [b:bool][s:nat | s < PATCH_CAP][c:nat |
    c <= PATCH_CAP;
    b || (s == 0 && c == 0)
] @{
    found = bool(b),
    pstart = int(s),
    pcount = int(c)
}

fun hist_undo{ck:int}(h: !Hist(ck)):<!wrt> EntryRange
fun hist_redo{ck:int}(h: !Hist(ck)):<!wrt> EntryRange

// Araligin k. yamasi (k < pcount): halka yuvasi (tipte defterin ck parcasindan birinde), tile, blok, atlas konumu ve tile piksel kosesi (bx*64, by*64).
typedef PatchIn(ck:int) = @{
    slot = natLt(CHUNK_PATCHES * ck),
    tile = TileIx,
    bx = BlockIx,
    by = BlockIx,
    atlas = AtlasIx,
    ax = AtlasPx,
    ay = AtlasPx,
    px = TilePx,
    py = TilePx
}

fun hist_patch_at{ck:int}(h: !Hist(ck), pstart: PatchIx, k: PatchIx):<> PatchIn(ck)

// Sayaclar (okuma).
fun hist_len{ck:int}(h: !Hist(ck)):<> HistCount
fun hist_cursor{ck:int}(h: !Hist(ck)):<> HistCount
fun hist_pused{ck:int}(h: !Hist(ck)):<> PatchCount
fun hist_chunks{ck:int}(h: !Hist(ck)):<> int(ck)

// Yuva s acik vurusun yamalarindan biri mi: vurus cap yuvalik halkada first'ten baslayan count ardisik yuvadir.
fun stroke_holds{c:pos | c <= PATCH_CAP}{f,s:nat | f < c; s < c}(
    cap: int(c),
    first: int(f),
    count: PatchCount,
    s: int(s)
):<> bool = "ext#stroke_holds"

// --- Dab geometrisi: bir dab'in bir tile'da yazabilecegi bloklar ---
// Kapali blok araligi [bx0, bx1] x [by0, by1] (FBO piksel uzayi); any = false ise dab tile'a degmez (araliklar 0).
typedef BlockRange = @{
    any = bool,
    bx0 = BlockIx,
    bx1 = BlockIx,
    by0 = BlockIx,
    by1 = BlockIx
}

// Tile FBO pikseli c merkezli (FboPt: tile'in sol-alt kosesinden, y yukari; sys/units.sats) r yaricapli diskin (kenar
// payi DAB_BLOCK_MARGIN piksel dahil) degebildigi bloklar; [0, 15]'e kirpilir. NaN ya da disk disinda: any = false.
// Dunya noktasi (WorldPt) verilemez: once canvas/tile_pure.sats world_to_fbo.
fun disk_blocks(c: FboPt, r: float):<> BlockRange

// Dab komutunun (DabCmd) tile (tx, ty)'de yazabilecegi bloklar: dunya merkezi tile'in FBO uzayina tile ortografisiyle
// AYNI donusumle cevrilir (tile_pure.sats world_to_fbo(tile_frame(tx, ty), .): fy = ty*1024 + 1024 - y), yaricap
// yumusak ve (sert ise) sert yelpazenin buyugu ile olcegin >= 1 kismi carpimidir (silgi 4 katlari cmd'de zaten vardir:
// dab_pure mode_radius).
// Dab'in merkezden en uzak noktasinin ust siniri (dunya pikseli): dab_blocks'un ve CPU cekirdeginin yaricapi.
fun dab_reach(cmd: DabCmd):<> float
fun dab_blocks(cmd: DabCmd, tx: TileCoord, ty: TileCoord):<> BlockRange
