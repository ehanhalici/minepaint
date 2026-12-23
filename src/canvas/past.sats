// src/canvas/past.sats
// Geri al gecmisi: defter (canvas/history_pure.sats Hist(k)) ve yamalarinin pikselleri (gfx/gfx.sats GfxUndo(j)) TEK
// kutudadir. Baglari TIPTEDIR: k <= j, yani defterin verdigi her yuvanin pikselleri vardir; pikseli olmayan parcayla
// buyuyen defter ya da baska havuza yazilan yama derlenmez (tests/negative/past_no_pixels.dats).
staload "canvas/layer_box.sats"
staload "canvas/history_pure.sats"
staload "gfx/gfx.sats"

datavtype Past =
    | {k,j:int | 1 <= k; k <= j; j <= UNDO_CHUNKS} PAST of (Hist(k), GfxUndo(j))

fun past_new():<!wrt> Past = "ext#past_new"
fun past_free(p: Past):<!wrt> void
