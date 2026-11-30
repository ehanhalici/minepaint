// src/draw_engine/surface_target.sats
// Cizim hedefi SAF DEGERDIR (nesne, vtable, refcount, geri cagri yok): hangi katman ve hangi kip.
// Dab cizimi (draw_dab_on) canvas modulunun yuzundedir: canvas/gl_surface.sats (GL etkisi orada yasar).
staload "canvas/layer_box.sats"

datatype DrawMode =
      DrawPaint
    | DrawErase

typedef MpTarget = @{
    layer = MpLayer,
    mode = DrawMode
}
