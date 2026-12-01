// src/brushes/catalog.sats
// Firca katalogunun acik yuzu: grup/firca sayisi ve adlari, secili fircanin firca tutamacina (BrushRef) yuklenmesi.
staload "brushes/brush_group.sats"
staload "draw_engine/brush_view.sats"

fun brush_group_count(): int(8) = "ext#brush_group_count"
fun brush_group_name(g: BrushGroup): string = "ext#brush_group_name"
fun brush_count(g: BrushGroup): [n:nat] int(n) = "ext#brush_count"
fun brush_name(g: BrushGroup, i: int): string = "ext#brush_name"
// Ham firca tutamaci girisde BIR kez claim edilir (BRUSH_LIVE kaniti) ve tum yukleme o kanitla yapilir.
// true = firca yuklendi; false = tutamac olu / aralik disi / su an odunc (fircaya hicbir sey yazilmadi).
fun catalog_apply_brush(b: BrushRef, g: BrushGroup, i: int, ba: !BrushArena): bool = "ext#catalog_apply_brush"
