// src/ui/palette.sats
// Palet erisimi (gerceklemesi ui/palette.dats): satir i < 12, kanal c < 3 tipte; erisim 3*i + c < 36 statik kanitli.
staload "ui/ui.sats"

fun pal_get{i,c:nat | i < 12; c < 3}(i: int(i), c: int(c), u: &UiState):<> float = "ext#pal_get"

fun pal_get_color{i:nat | i < 12}(
    i: int(i),
    u: &UiState
):<> @(float, float, float) = "ext#pal_get_color"

fun pal_set{i,c:nat | i < 12; c < 3}(
    i: int(i),
    c: int(c),
    v: float,
    u: &UiState
):<!wrt> void = "ext#pal_set"

// Dock onbellegi (ui.sats DockKey): paletin kaydedilen kopyayla (UiState.dock_pal) ayni olmasi ve kopyalanmasi.
// Esitlik kayan `=`: NaN hic esit degildir (o zaman dock her kare yeniden kurulur; yanlis "ayni" yok).
fun pal_snapshot_same(u: &UiState):<> bool = "ext#pal_snapshot_same"
fun pal_snapshot_take(u: &UiState):<!wrt> void = "ext#pal_snapshot_take"
