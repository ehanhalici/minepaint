// src/canvas/history_pure.sats
// SAF (etki kaniti yok, GL yok, log yok, saat yok; M008): geri al / yinele gecmisinin DEFTERI. Duz dogrusal gecmis:
// en cok HIST_CAP kayit (vurus), kayit = havuzdaki ardisik yama araligi; yama = 1024x1024 tile'in 64x64 blogu.
// Kabuk (sonraki dilimler) yamalari GPU havuzuna kaydeder ve geri/ileri alirken her yamayi tile ile TAKAS eder
// (takas kendi tersidir: ayni yama hem geri almaya hem yinelemeye yarar); bu dosya yalniz kimin hangi yuvada
// oldugunu, hangi kayitlarin geri alinabilir / yinelenebilir oldugunu tutar ve veriyi dondurur.
//
// Bellek: hist_new defteri BIR KEZ ayirir (kayit halkasi, yama halkasi, damga dizisi); sonra ne realloc ne free vardir
// (hist_free kapanista). Kayitlar isaretci degil indeks tasir; diziler ardisiktir. Halka dolunca en eski kayit atilir.
//
// Kapasite: yamalarin PIKSELLERI arka uctadir ve parca parca (CHUNK_PATCHES yama) gelir. Defter elindeki parca sayisini
// (chunks) tutar; halka [0, chunks * CHUNK_PATCHES) yuvalarinda doner. Kullanilan bolge halkanin sonuna dayaninca
// (hist_room want) kabuk yeni parca ister (gfx/gfx.sats gfx_undo_grow) ve sonucu hist_room_set ile yazar. Parca
// gelmezse halka eldeki yuvalarda sarar: gecmis kisalir, baska hicbir sey degismez. Buyume yalniz bolge sarmamisken
// olur, yani tutulan hicbir kaydin yuvasi degismez.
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
staload "sys/units.sats"

#define HIST_CAP 1000
#define PATCH_CAP 16384
// Piksel parcasi: 256 yama (bir tile kadar piksel); PATCH_CAP = UNDO_CHUNKS * CHUNK_PATCHES.
#define CHUNK_PATCHES 256
#define UNDO_CHUNKS 64
#define BLOCK 64
#define BLOCKS_PER_SIDE 16
#define ATLAS_PATCHES 4096
#define STAMP_CAP (TILE_ARR * 256)

typedef HistIx = natLt(HIST_CAP)
typedef HistCount = natLte(HIST_CAP)
typedef PatchIx = natLt(PATCH_CAP)
typedef PatchCount = natLte(PATCH_CAP)
typedef ChunkCount = natLte(UNDO_CHUNKS)
typedef BlockIx = natLt(BLOCKS_PER_SIDE)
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
// (kayitlarin yamalari + acik vurusun yamalari), chunks = eldeki piksel parcasi. Yuvalar eldeki parcalarin icindedir:
// kapasite sifirsa ikisi de 0'dir.
typedef HistPoolI(pt:int,ph:int,pu:int,ck:int) = @{
    ptail = int(pt),
    phead = int(ph),
    pused = int(pu),
    chunks = int(ck)
}
typedef HistPool = [pt,ph,pu,ck:int |
    0 <= ck;
    ck <= UNDO_CHUNKS;
    0 <= pt;
    pt == 0 || pt < CHUNK_PATCHES * ck;
    0 <= ph;
    ph == 0 || ph < CHUNK_PATCHES * ck;
    0 <= pu;
    pu <= CHUNK_PATCHES * ck
] HistPoolI(pt, ph, pu, ck)

// Acik vurus: serial = vurus seri numarasi (damga karsilastirmasi), first/count = vurusun ilk yamasi ve sayisi,
// overflow = havuz tasti.
typedef HistStroke = [sr,cf,cc:int | 0 <= sr; 0 <= cf; cf < PATCH_CAP; 0 <= cc; cc <= PATCH_CAP] @{
    serial = int(sr),
    first = int(cf),
    count = int(cc),
    overflow = bool
}

vtypedef HistRec = @{
    entries = arrayptr(HEntry, HIST_CAP),
    patches = arrayptr(HPatch, PATCH_CAP),
    stamps = arrayptr(int, STAMP_CAP),
    ring = HistRing,
    pool = HistPool,
    stroke = HistStroke
}

// DEGISMEZ: kayit i (mantiksal, 0 <= i < len) halka yuvasi (head + i) mod HIST_CAP'tadir; kayitlarin yamalari
// ptail'den baslayarak kayit sirasiyla ardisiktir, ardindan acik vurusun yamalari gelir (phead = sonuncunun ardi);
// stamps[tile*256 + by*16 + bx] = o blogu en son alan vurusun seri numarasi (0 = hic).
datavtype Hist =
    | HIST of (HistRec)

fun hist_new():<!wrt> Hist = "ext#hist_new"
fun hist_free(h: Hist):<!wrt> void = "ext#hist_free"

// Yeni vurus: seri numarasi artar (tasmada damgalar sifirlanir), sayac ve tasma bayragi sifirlanir. Onceki vurus
// commit edilmemis yama almissa o yamalar geri verilir (halka ardisikligi korunur). Yineleme dalini KESMEZ.
fun hist_begin(h: !Hist):<!wrt> void

// Bu blogun alinmasi yeni bir piksel parcasi istiyor mu: kullanilan bolge halkanin sonuna dayandi ve parca tavanina
// ulasilmadi (tipte: want ise have < UNDO_CHUNKS). hist_claim'den ONCE sorulur; hayirsa hicbir sey degismez.
typedef RoomAsk = [b:bool][k:nat | k <= UNDO_CHUNKS; ~b || k < UNDO_CHUNKS] @{
    want = bool(b),
    have = int(k)
}
fun hist_room(h: !Hist, tile: TileIx, bx: BlockIx, by: BlockIx):<> RoomAsk
// Eldeki parca sayisi k olur (yalniz buyur ve yalniz bolge halkanin sonuna dayaliyken; aksi halde degismez).
fun hist_room_set(h: !Hist, k: ChunkCount):<!wrt> void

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

fun hist_claim(h: !Hist, tile: TileIx, bx: BlockIx, by: BlockIx):<!wrt> ClaimResult

datatype CommitResult =
    | CommitNone
    | CommitEntry
    | CommitOverflow

fun hist_commit(h: !Hist):<!wrt> CommitResult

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

fun hist_undo(h: !Hist):<!wrt> EntryRange
fun hist_redo(h: !Hist):<!wrt> EntryRange

// Araligin k. yamasi (k < pcount): halka yuvasi, tile, blok, atlas konumu ve tile piksel kosesi (bx*64, by*64).
typedef PatchInfo = @{
    slot = PatchIx,
    tile = TileIx,
    bx = BlockIx,
    by = BlockIx,
    atlas = AtlasIx,
    ax = AtlasPx,
    ay = AtlasPx,
    px = TilePx,
    py = TilePx
}

fun hist_patch_at(h: !Hist, pstart: PatchIx, k: PatchIx):<> PatchInfo

// Sayaclar (okuma).
fun hist_len(h: !Hist):<> HistCount
fun hist_cursor(h: !Hist):<> HistCount
fun hist_pused(h: !Hist):<> PatchCount
fun hist_chunks(h: !Hist):<> ChunkCount
fun hist_serial(h: !Hist):<> [s:nat] int(s)

// Seri numarasini ileri atlatir (yalniz sayac tasmasini sinamak icin; n mevcut seriden buyuk degilse etkisizdir).
fun hist_serial_jump(h: !Hist, n: [s:nat] int(s)):<!wrt> void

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
