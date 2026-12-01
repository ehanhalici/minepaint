// src/ui/sidebar_state.sats
// Kenar cubugu durum islemleri (sekme, liste kaydirma, kaydiricilar, renk ornegi); ui icinde widgets.dats ve
// session.dats cagirir.
staload "canvas/canvas.sats"
staload "brushes/brush_group.sats"
staload "ui/slider_id.sats"
staload "ui/ui.sats"

fun tab_label(g: BrushGroup): string = "ext#tab_label"
// Panel yuksekligine sigan firca satiri sayisi; yer yoksa da en az 1 satir (yerlesim politikasi).
fun list_visible(sh: int): [n:pos] int(n) = "ext#list_visible"
// Kaydirma konumu [0, max(0, count - vis)] araligina oturtulur (pencere boyutu degisince liste tasmaz).
fun clamp_scroll(scroll: int, count: int, vis: int): [r:nat] int(r) = "ext#clamp_scroll"
fun slider_get_label(i: SliderId, u: &UiState): string = "ext#slider_get_label"
fun slider_get_val(i: SliderId, u: &UiState): float = "ext#slider_get_val"
fun slider_get_pct(i: SliderId, u: &UiState): float = "ext#slider_get_pct"
// Kaydiricinin gecerli araligi [alt, ust]; NaN dahil aralik disi deger false.
fun slider_accepts(i: SliderId, v: float, u: &UiState): bool = "ext#slider_accepts"
// Yalniz UI degerini yazar (firca ayari degismez); deger cagiranca slider_accepts ile dogrulanmis olmalidir.
fun slider_set_val(i: SliderId, v: float, u: &UiState): void = "ext#slider_set_val"
fun slider_update_from_pct(
    canvas_ptr: CanvasRef,
    i: SliderId,
    pct: float,
    ca: !CanvasArena,
    u: &UiState
): void = "ext#slider_update_from_pct"
fun sync_sliders(canvas_ptr: CanvasRef, ca: !CanvasArena, u: &UiState): void = "ext#sync_sliders"
fun commit_swatch(u: &UiState): void = "ext#commit_swatch"
fun do_reset(canvas_ptr: CanvasRef, ca: !CanvasArena, u: &UiState): void = "ext#do_reset"
