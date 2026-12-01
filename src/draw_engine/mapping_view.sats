// src/draw_engine/mapping_view.sats
// Dinamik egri (mapping) icin dogrusal yetenek: MAP_LIVE(h) olmadan okuma/yazma yapilamaz.

#include "draw_engine/minepaint_types.hats"
staload "sys/capability.sats"

// Egri arenasi: BRUSH_CAP (8) firca x firca basina MINEPAINT_BRUSH_SETTINGS_COUNT (65) egri = 520. Eskiden 512'ydi
// ve 8. yasayan firca find_free_slot'ta olumcul duruyordu. Iliski brush.dats'taki brush_arenas_fit ile derleme
// zamaninda denetlenir (BRUSH_CAP * 65 <= MAPPING_CAPACITY; bozulursa derlenmez).
#define MAPPING_CAPACITY 520
#define CURVE_CAPACITY (MAPPING_CAPACITY * MAPPING_INPUTS)
#define POINT_CAPACITY (CURVE_CAPACITY * MAPPING_CURVE_POINTS)

// Egri arenasi dogrusal bir kayittir (G25: surec omurlu global yok): sahibi firca arenasidir (draw_engine/brush.dats
// BrushArena); mapping_arena_new kurar, mapping_arena_free serbest birakir, her islem `&` ile odunc alir. Kayit
// yalniz draw_engine icinde kullanilir (tek tuketici brush.dats).
vtypedef MapArena = @{
    g_alive = arrayptr(int, MAPPING_CAPACITY),
    g_claim = arrayptr(int, MAPPING_CAPACITY),
    g_base = arrayptr(float, MAPPING_CAPACITY),
    g_inputs = arrayptr(int, MAPPING_CAPACITY),
    g_used = arrayptr(int, MAPPING_CAPACITY),
    g_n = arrayptr(int, CURVE_CAPACITY),
    g_x = arrayptr(float, POINT_CAPACITY),
    g_y = arrayptr(float, POINT_CAPACITY)
}

fun mapping_arena_new(): MapArena = "ext#mapping_arena_new"
fun mapping_arena_free(ms: MapArena): void = "ext#mapping_arena_free"

stadef MAP_LIVE(h:int) = CAP(KIND_MAPPING, h)

// Egri tutamaci: SOYUT duz tip (C ABI'si int). Temsili (int(h)) yalniz sahibi draw_engine/mapping.dats'ta acik;
// baska turdeki tutamacla (BrushId, LayerId, CanvasId) karistirma ve tamsayi islemi tip hatasidir.
// MappingRef = kanitsiz saklanan tutamac (~1 = yok, mapping_none).
abst@ype MappingId(h:int) = int
typedef MappingRef = [h:int | h >= ~1] MappingId(h)

fun mapping_none(): MappingId(~1) = "ext#mapping_none"
fun mapping_is_some(m: MappingRef): bool = "ext#mapping_is_some"

// Girdi sayisi tipte [0, MAPPING_INPUTS] araligindadir (calisma zamani denetimi yok).
fun minepaint_mapping_new{i:nat | i <= MAPPING_INPUTS}(
    inputs: int(i),
    ms: &MapArena
): [h:nat | h < MAPPING_CAPACITY] (MAP_LIVE(h) | MappingId(h)) = "ext#minepaint_mapping_new"
fun minepaint_mapping_free{h:nat | h < MAPPING_CAPACITY}(
    pf: MAP_LIVE(h) | h: MappingId(h),
    ms: &MapArena
): void = "ext#minepaint_mapping_free"

fun minepaint_mapping_get_base_value{h:nat | h < MAPPING_CAPACITY}(
    pf: !MAP_LIVE(h) | h: MappingId(h),
    ms: &MapArena
): float = "ext#minepaint_mapping_get_base_value"
fun minepaint_mapping_set_base_value{h:nat | h < MAPPING_CAPACITY}(
    pf: !MAP_LIVE(h) | h: MappingId(h),
    value: float,
    ms: &MapArena
): void = "ext#minepaint_mapping_set_base_value"
fun minepaint_mapping_set_n{h:nat | h < MAPPING_CAPACITY}(
    pf: !MAP_LIVE(h) | h: MappingId(h),
    input: int,
    n: int,
    ms: &MapArena
): void = "ext#minepaint_mapping_set_n"
fun minepaint_mapping_get_n{h:nat | h < MAPPING_CAPACITY}(
    pf: !MAP_LIVE(h) | h: MappingId(h),
    input: int,
    ms: &MapArena
): [n:nat | n <= MAPPING_CURVE_POINTS] int(n) = "ext#minepaint_mapping_get_n"
fun minepaint_mapping_set_point{h:nat | h < MAPPING_CAPACITY}(
    pf: !MAP_LIVE(h) | h: MappingId(h),
    input: int,
    index: int,
    x: float,
    y: float,
    ms: &MapArena
): void = "ext#minepaint_mapping_set_point"
fun minepaint_mapping_get_point{h:nat | h < MAPPING_CAPACITY}(
    pf: !MAP_LIVE(h) | h: MappingId(h),
    input: int,
    index: int,
    x: &float? >> float,
    y: &float? >> float,
    ms: &MapArena
): void = "ext#minepaint_mapping_get_point"
fun minepaint_mapping_is_constant{h:nat | h < MAPPING_CAPACITY}(
    pf: !MAP_LIVE(h) | h: MappingId(h),
    ms: &MapArena
): bool = "ext#minepaint_mapping_is_constant"
fun minepaint_mapping_get_inputs_used_n{h:nat | h < MAPPING_CAPACITY}(
    pf: !MAP_LIVE(h) | h: MappingId(h),
    ms: &MapArena
): [k:nat | k <= MAPPING_INPUTS] int(k) = "ext#minepaint_mapping_get_inputs_used_n"
fun minepaint_mapping_calculate{h:nat | h < MAPPING_CAPACITY}(
    pf: !MAP_LIVE(h) | h: MappingId(h),
    data: &(@[float][MAPPING_INPUTS]),
    ms: &MapArena
): float = "ext#minepaint_mapping_calculate"
fun minepaint_mapping_calculate_single_input{h:nat | h < MAPPING_CAPACITY}(
    pf: !MAP_LIVE(h) | h: MappingId(h),
    input: float,
    ms: &MapArena
): float = "ext#minepaint_mapping_calculate_single_input"

fun minepaint_mapping_stash{h:nat | h < MAPPING_CAPACITY}(
    pf: MAP_LIVE(h) | h: MappingId(h),
    ms: &MapArena
): MappingId(h) = "ext#minepaint_mapping_stash"
fun minepaint_mapping_claim(
    raw: MappingRef,
    ms: &MapArena
): [ok:bool][h:nat | h < MAPPING_CAPACITY] (option_v(MAP_LIVE(h), ok) | bool(ok), MappingId(h)) = "ext#minepaint_mapping_claim"
