// src/brushes/catalog.sats
// Firca katalogunun acik yuzu: grup/firca sayisi ve adlari, secili fircanin firca tutamacina (BrushId) yuklenmesi.
staload "brushes/brush_group.sats"
staload "draw_engine/brush_view.sats"

// Bir gruptaki en cok firca sayisi (en buyuk set: deevad, 36). Tavan TIPTEDIR: brushes/brush_group.sats BrushGroup
// (n <= 36) ve catalog.dats group_get_count her setin sayisini (brush_sets.sats X_N) grubun statik indeksine esitler;
// bir set buyurse derlenmez. Tuketici (ui) sayiyi ayristirmaz: liste araligi (ui.sats BRUSH_LIST_MAX) icinde oldugu
// cozucuye kanitlidir.
#define BRUSH_GROUP_MAX 36

fun brush_count{n:int}(g: BrushGroupN(n)):<> int(n) = "ext#brush_count"
// Firca adi: indeks tipte grubun icinde (i < n); toplam, ret yolu yok.
fun brush_name{n:int}(g: BrushGroupN(n), i: natLt(n)):<> string = "ext#brush_name"
// Tutamac tipte yasayan firca (b < nb), indeks tipte grubun icinde (i < n): yukleme toplamdir, sonucu yoktur.
fun catalog_apply_brush{b,nb:nat | b < nb}{n:int}(
    b: BrushId(b),
    g: BrushGroupN(n),
    i: natLt(n),
    ba: !BrushArena(nb)
):<!wrt> void = "ext#catalog_apply_brush"
