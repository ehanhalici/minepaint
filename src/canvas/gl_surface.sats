// src/canvas/gl_surface.sats
// Dab cizimi: kabuk surucusunun (canvas/dab_driver.dats) verdigi tek dab'i hedefe (MpTarget: katman + kip) GL ile basar; gerceklemesi canvas/gl_surface.dats.
staload "gl/gl_io.sats"
staload "canvas/surface_target.sats"
staload "canvas/layer_view.sats"

fun draw_dab_on(
    gio: !GL_IO | t: MpTarget,
    x: float,
    y: float,
    radius: float,
    r: float,
    g: float,
    b: float,
    opaque: float,
    hardness: float,
    aspect: float,
    angle: float,
    la: !LayerArena
): [r:nat | r <= 1] int(r) = "ext#draw_dab_on"
