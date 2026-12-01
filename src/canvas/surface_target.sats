// src/canvas/surface_target.sats
// Cizim hedefi SAF DEGERDIR (nesne, vtable, refcount, geri cagri yok): hangi katman ve hangi kip.
// Kabugun (canvas) kavramidir: firca motoru (draw_engine) hedefi bilmez, yalniz dab degeri uretir; dab'i hedefe
// canvas/dab_driver.dats suren ve canvas/gl_surface.dats GL ile basar (GL etkisi orada yasar).
staload "canvas/layer_box.sats"

datatype DrawMode =
      DrawPaint
    | DrawErase

typedef MpTarget = @{
    layer = MpLayer,
    mode = DrawMode
}
