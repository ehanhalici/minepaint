// src/canvas/canvas_view.sats
// Canvas arenasinin kurulum yuzu (kabuk: app/ui.dats; C test suruculeri) ve canvas modulu ici tutamac okuyucusu.
// Canvas'lar yok edilmez ve yuvalar sirayla verilir: tutamac c yasiyor <=> c < n (CanvasArena(n, nb)) ve bu olgu
// STATIKTIR (canvas/canvas.sats CanvasIn). Claim/stash bayragi, CANVAS_LIVE kaniti ve cv_* basina calisma zamani
// tutamac denetimi yoktur (ozel erisim `!CanvasArena` dogrusal oduncunden gelir).
staload "canvas/canvas_id.sats"
staload "canvas/canvas.sats"
staload "draw_engine/brush_view.sats"

#define CANVAS_CAP 4

// Yeni canvas: arena n'den n+1'e gecer ve tutamac c = n'dir. Havuz dolulugu (n < CANVAS_CAP) ve firca tutamacinin
// arenada yasamasi (b < nb) statik on kosuldur: dolu havuzda ya da gecersiz firca ile cagri DERLENMEZ
// (tests/negative/canvas_create_pool_full.dats, handle_canvas_as_brush.dats). Ret yolu yoktur. C ABI'si int.
fun canvas_create{n,nb:nat | n < CANVAS_CAP}{b:nat | b < nb}(
    brush: BrushId(b),
    ca: !CanvasArena(n, nb) >> CanvasArena(n + 1, nb)
):<!wrt> CanvasId(n) = "ext#canvas_create"

// Tutamacin yuva indeksi (yalniz okuma; int'ten tutamac uretilemez). Katman yuvasi icin (canvas/layer.dats).
fun canvas_index{c:int}(c: CanvasId(c)):<> int(c)
