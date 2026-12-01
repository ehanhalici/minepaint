// src/draw_engine/brush_view.sats
// Firca motoru icin dogrusal yetenek: BRUSH_LIVE(b) olmadan firca islemi yapilamaz.
// Kanit minepaint_brush_new ile uretilir; kullanan modul minepaint_brush_claim ile odunc alir,
// minepaint_brush_stash ile geri verir.
// Firca tutamaci SOYUT duz tiptir (BrushId(b), C ABI'si int): temsili (int(b)) yalniz sahibi
// draw_engine/brush.dats'ta acik; CanvasId/LayerId/MappingId yerine verilmesi ve tamsayi islemi tip hatasidir.

staload "gl/gl_io.sats"
staload "sys/capability.sats"
staload "draw_engine/setting_id.sats"
staload "draw_engine/surface_target.sats"
staload "canvas/layer_view.sats"

#define BRUSH_CAP 8

stadef BRUSH_LIVE(b:int) = CAP(KIND_BRUSH, b)

abst@ype BrushId(b:int) = int
// Kanitsiz saklanan tutamac (canvas kaydi, katalog yukleme girisi); ~1 = yok (brush_none).
typedef BrushRef = [b:int | b >= ~1] BrushId(b)

fun brush_none(): BrushId(~1) = "ext#brush_none"

// Firca arenasi (fircalar + egri ve rng arenalari): dogrusal sahip (G25: surec omurlu global yok). Kabuk acilista
// brush_arena_new ile kurar, canvas arenasina devreder; kapanista brush_arena_free serbest birakir. Temsili yalniz
// draw_engine/brush.dats'ta acik (assume); her firca islemi arenayi `!` ile odunc alir.
absvtype BrushArena = ptr
fun brush_arena_new(): BrushArena = "ext#brush_arena_new"
fun brush_arena_free(ba: BrushArena): void = "ext#brush_arena_free"

fun minepaint_brush_new(ba: !BrushArena): [b:nat | b < BRUSH_CAP] (BRUSH_LIVE(b) | BrushId(b)) = "ext#minepaint_brush_new"

fun minepaint_brush_reset{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    ba: !BrushArena
): void = "ext#minepaint_brush_reset"
fun minepaint_brush_new_stroke{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    ba: !BrushArena
): void = "ext#minepaint_brush_new_stroke"
fun minepaint_brush_set_base_value{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    id: SettingId,
    v: float,
    ba: !BrushArena
): void = "ext#minepaint_brush_set_base_value"
fun minepaint_brush_get_base_value{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    id: SettingId,
    ba: !BrushArena
): float = "ext#minepaint_brush_get_base_value"
fun minepaint_brush_apply_startup{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b) | b: BrushId(b),
    ba: !BrushArena
): void = "ext#minepaint_brush_apply_startup"
// Donus: 1 = vurus yeniden baslatildi (ilk temas / uzun ara / reset; dab cizilmedi), 0 = hareket islendi.
fun minepaint_brush_stroke_to{b:nat | b < BRUSH_CAP}(
    pf: !BRUSH_LIVE(b), gio: !GL_IO | b: BrushId(b),
    tgt: MpTarget,
    x: float,
    y: float,
    pressure: float,
    xtilt: float,
    ytilt: float,
    dtime: double,
    viewzoom: float,
    viewrotation: float,
    barrel_rotation: float,
    linear: int,
    ba: !BrushArena,
    la: !LayerArena
): [r:nat | r <= 1] int(r) = "ext#minepaint_brush_stroke_to"

fun minepaint_brush_stash{b:nat | b < BRUSH_CAP}(
    pf: BRUSH_LIVE(b) | b: BrushId(b),
    ba: !BrushArena
): BrushId(b) = "ext#minepaint_brush_stash"
fun minepaint_brush_claim(
    raw: BrushRef,
    ba: !BrushArena
): [ok:bool][b:nat | b < BRUSH_CAP] (option_v(BRUSH_LIVE(b), ok) | bool(ok), BrushId(b)) = "ext#minepaint_brush_claim"
