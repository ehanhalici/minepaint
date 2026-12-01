// src/canvas/layer_view.sats
// Katman tutamaci icin dogrusal yetenek: LAYER_LIVE(l) olmadan tile islemi yapilamaz.
// Kanit layer_new ile uretilir, layer_destroy ile tuketilir; canvas durum kaydi tutamaci
// layer_stash ile birakir, kullanan modul layer_claim ile odunc alip layer_stash ile geri verir.
// Kanitli katman tutamaci aralik kanitini da tasir (l < LAYER_CAP): ic tarafta yeniden ayristirma yoktur.

staload "gl/gl_io.sats"
staload "canvas/layer_box.sats"

staload "sys/capability.sats"

// Katman havuzu (canvas basina bir katman: CANVAS_CAP ile ayni) ve katman basina tile siniri.
#define LAYER_CAP 4
#define MAX_TILES 4096
#define TILE_ARR (LAYER_CAP * MAX_TILES)

// Tile koordinati (1024 piksellik tile birimi) araligi: |t| <= 2^20, yani dunya koordinati yaklasik
// +-1.07e9 piksel. Sinir float->int donusumunun tanimli kalmasini (NaN / sonsuz / int disi deger reddedilir),
// tile_ortho'daki `t * 1024` float carpiminin tam kalmasini (2^30 < 2^24 * 2^10) ve tile karmasinin int
// tasmamasini saglar.
#define TILE_COORD_MAX 1048576
typedef TileCoord = [c:int | ~TILE_COORD_MAX <= c; c <= TILE_COORD_MAX] int(c)

// Tile tutamaci: tile arenasina kanitli indeks. Arama/olusturma sonucu @(bulundu_mu, tile)'dir: bulunamadiysa
// @(false, 0) ve tile kullanilmamalidir (cagiran `bulundu_mu`yu denetler).
typedef TileIx = [t:nat | t < TILE_ARR] int(t)

stadef LAYER_LIVE(l:int) = CAP(KIND_LAYER, l)

// Katman arenasi (katman kayitlari + tile tablolari): dogrusal sahip (G25: surec omurlu global yok); canvas arenasi
// tutar, kapanista layer_arena_free serbest birakir. Temsili yalniz canvas/layer.dats'ta acik (assume).
absvtype LayerArena = ptr
fun layer_arena_new(): LayerArena = "ext#layer_arena_new"
fun layer_arena_free(la: LayerArena): void = "ext#layer_arena_free"

fun layer_new(la: !LayerArena): [l:nat | l < LAYER_CAP] (LAYER_LIVE(l) | LayerId(l)) = "ext#layer_new"

fun layer_find_tile{l:nat | l < LAYER_CAP}(
    pf: !LAYER_LIVE(l) | l: LayerId(l),
    tx: TileCoord,
    ty: TileCoord,
    la: !LayerArena
): @(bool, TileIx) = "ext#layer_find_tile"
// Katman dolu (MAX_TILES) ise @(false, 0): tile olusturulmaz.
fun layer_get_or_create_tile{l:nat | l < LAYER_CAP}(
    pf: !LAYER_LIVE(l), gio: !GL_IO | l: LayerId(l),
    tx: TileCoord,
    ty: TileCoord,
    la: !LayerArena
): @(bool, TileIx) = "ext#layer_get_or_create_tile"
fun layer_draw_tiles{l:nat | l < LAYER_CAP}(
    pf: !LAYER_LIVE(l), gio: !GL_IO | l: LayerId(l),
    view_l: float,
    view_t: float,
    view_r: float,
    view_b: float,
    zoom: float,
    la: !LayerArena
): void = "ext#layer_draw_tiles"
fun layer_clear{l:nat | l < LAYER_CAP}(pf: !LAYER_LIVE(l), gio: !GL_IO | l: LayerId(l), la: !LayerArena): void = "ext#layer_clear"
fun layer_destroy{l:nat | l < LAYER_CAP}(pf: LAYER_LIVE(l), gio: !GL_IO | l: LayerId(l), la: !LayerArena): void = "ext#layer_destroy"

fun layer_stash{l:nat | l < LAYER_CAP}(pf: LAYER_LIVE(l) | l: LayerId(l), la: !LayerArena): LayerId(l) = "ext#layer_stash"
fun layer_claim(
    layer: MpLayer,
    la: !LayerArena
): [ok:bool][l:nat | l < LAYER_CAP] (option_v(LAYER_LIVE(l), ok) | bool(ok), LayerId(l)) = "ext#layer_claim"

// Tile tabanli islemler katmana ihtiyac duymaz.
fun layer_bind_tile(gio: !GL_IO | tile: TileIx, la: !LayerArena): void = "ext#layer_bind_tile"
fun layer_unbind_tile(gio: !GL_IO | ): void = "ext#layer_unbind_tile"
