// src/draw_engine/mapping_view.sats
// Dinamik egri (mapping) arenasinin ic yuzu; tek tuketicisi draw_engine/brush.dats (firca arenasinin parcasi).
//
// Yuva atamasi STATIKTIR: firca yuvasi b'nin ayari i'nin egrisi her zaman yuva bv_slot(b, i) = b * 65 + i'dir
// (brush.dats). Yuva indeksi tipte [0, MAPPING_CAPACITY) araligindadir (MAPPING_CAPACITY = BRUSH_CAP * 65; iliski
// bv_slot'un donus tipiyle her cagri yerinde cozucuye kanitlatilir). Bu yuzden bos yuva aramasi, "arena dolu"
// durumu, tutamac, claim/stash ve "olu/odunc egri" dali YOKTUR: egriyi yalniz sahibi olan firca yuvasi adresler.
// Saklanan sayaclar tiplidir (CurveN, UsedN): bozuk sayac temsil edilemez, okuma yeniden denetlemez.

#include "draw_engine/minepaint_types.hats"

#define MAPPING_CAPACITY 520
#define CURVE_CAPACITY (MAPPING_CAPACITY * MAPPING_INPUTS)
#define POINT_CAPACITY (CURVE_CAPACITY * MAPPING_CURVE_POINTS)

typedef MapIx = [h:nat | h < MAPPING_CAPACITY] int(h)
typedef InIx = [j:nat | j < MAPPING_INPUTS] int(j)
// Egrisi bos olmayan girdi sayisi.
typedef UsedN = [u:nat | u <= MAPPING_INPUTS] int(u)

// Egri arenasi dogrusal bir kayittir (G25: surec omurlu global yok): sahibi firca arenasidir (BrushArena);
// mapping_arena_new kurar, mapping_arena_free serbest birakir, her islem `&` ile odunc alir.
vtypedef MapArena = @{
    g_base = arrayptr(float, MAPPING_CAPACITY),
    g_used = arrayptr(UsedN, MAPPING_CAPACITY),
    g_n = arrayptr(CurveN, CURVE_CAPACITY),
    g_x = arrayptr(float, POINT_CAPACITY),
    g_y = arrayptr(float, POINT_CAPACITY)
}

fun mapping_arena_new():<!wrt> MapArena = "ext#mapping_arena_new"
fun mapping_arena_free(ms: MapArena):<!wrt> void = "ext#mapping_arena_free"

// Yuvayi yeni egri durumuna getirir: taban 0, tum egriler bos, tum noktalar 0 (malloc+memset esdegeri).
fun minepaint_mapping_init(h: MapIx, ms: &MapArena):<!wrt> void = "ext#minepaint_mapping_init"
fun minepaint_mapping_set_base_value(
    h: MapIx,
    value: float,
    ms: &MapArena
):<!wrt> void = "ext#minepaint_mapping_set_base_value"
// Girdi j'nin egrisinin nokta sayisi (0 = egri yok).
fun minepaint_mapping_set_n(
    h: MapIx,
    j: InIx,
    n: CurveN,
    ms: &MapArena
):<!wrt> void = "ext#minepaint_mapping_set_n"
// Nokta k'yi yazar. k tipte < MAPPING_CURVE_POINTS; degerlendirme yalniz k < n noktalarini okur (find_seg).
fun minepaint_mapping_set_point(
    h: MapIx,
    j: InIx,
    k: PointIx,
    x: float,
    y: float,
    ms: &MapArena
):<!wrt> void = "ext#minepaint_mapping_set_point"
// taban + her bos olmayan girdi egrisinin data[j]'deki degeri.
fun minepaint_mapping_calculate(
    h: MapIx,
    data: &(@[float][MAPPING_INPUTS]),
    ms: &MapArena
):<> float = "ext#minepaint_mapping_calculate"
