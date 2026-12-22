// src/canvas/surface_target.sats
// Cizim hedefi SAF DEGERDIR (nesne, vtable, refcount, geri cagri yok): hangi katman ve hangi kip.
// Kabugun (canvas) kavramidir: firca motoru (draw_engine) hedefi bilmez, yalniz dab degeri uretir; dab'i hedefe
// canvas/dab_driver.dats suren ve canvas/dab_surface.dats GL ile basar (GL etkisi orada yasar).
staload "canvas/layer_box.sats"

datatype DrawMode =
      DrawPaint
    | DrawErase

// layer: canvas'in katman yuvasi (her zaman gecerli tutamac); ready: katman canvas'in ilk ciziminde etkinlesir
// (eski tembel katman olusturma ile ayni an); etkin degilse dab cizilmez (DabNoop), motor yine de adim atar.
typedef MpTarget = @{
    layer = LayerSlot,
    ready = bool,
    mode = DrawMode
}
