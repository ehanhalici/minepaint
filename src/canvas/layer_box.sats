// src/canvas/layer_box.sats
// SAF VERI YUZU (etki kaniti ve GL yok; canvas'in saf dosyalari, *_pure.sats/dats, bunu ice alabilir).
// Katman yuvasi: yuva c, canvas c'nin katmanidir (sabit atama; katman yok edilmez ve olusturma adimi yoktur, her yuva
// arena kurulurken bos katmandir). Ayri bir katman tutamac turu YOKTUR: katman islemleri canvas tutamacini
// (canvas/canvas_id.sats CanvasId; soyut, yalniz canvas_create uretir) alir, bu yuzden katman tutamaci tamsayidan
// uydurulamaz ve firca tutamaciyla karistirilamaz. Gecerlilik statik indekstir (l < LAYER_CAP); calisma zamani
// "yasiyor" denetimi yoktur. Katman havuzu, tile siniri, tile koordinati (TileCoord) ve tile tutamaci (TileIx) da
// buradadir (saf tile aritmetigi canvas/tile_pure.sats onlari kullanir).
staload "canvas/canvas_id.sats"
staload "sys/units.sats"

// Tile dokusunun renk kodlamasi: ON-CARPILMIS (dab'lar BlendEq(ENC_PREMUL, TILE_ENC) ile yazilir, tile'lar
// BlendEq(TILE_ENC, d) ile birlestirilir; sys/units.sats). Kodlamaya uymayan karisim tip hatasidir.
stadef TILE_ENC = ENC_PREMUL

// Katman havuzu (canvas basina bir katman, yuva = canvas indeksi: LAYER_CAP >= CANVAS_CAP derleme zamaninda,
// canvas/canvas.dats canvas_layers_fit) ve katman basina tile siniri.
#define LAYER_CAP 4
#define MAX_TILES 4096
#define TILE_ARR (LAYER_CAP * MAX_TILES)
// Tile 16 x 16 bloktur (64 x 64 piksel); geri al parcasi 256 yama (bir tile kadar piksel), en cok 64 parca.
#define BLOCKS_PER_SIDE 16
#define CHUNK_PATCHES 256
#define UNDO_CHUNKS 64

// Tile koordinati (1024 piksellik tile birimi) araligi: |t| <= 2^20, yani dunya koordinati yaklasik
// +-1.07e9 piksel. Sinir float->int donusumunun tanimli kalmasini (NaN / sonsuz / int disi deger reddedilir),
// tile ortografisindeki `t * 1024` float carpiminin tam kalmasini (2^30 < 2^24 * 2^10) ve tile karmasinin int
// tasmamasini saglar.
#define TILE_COORD_MAX 1048576
typedef TileCoord = [c:int | ~TILE_COORD_MAX <= c; c <= TILE_COORD_MAX] int(c)

// Tile tutamaci: tile arenasina kanitli indeks. Arama/olusturma sonucu @(bulundu_mu, tile)'dir: bulunamadiysa
// @(false, 0) ve tile kullanilmamalidir (cagiran `bulundu_mu`yu denetler).
typedef TileIx = [t:nat | t < TILE_ARR] int(t)

// Gecerli katman tutamaci (her yuva vardir).
typedef LayerSlot = [l:nat | l < LAYER_CAP] CanvasId(l)
