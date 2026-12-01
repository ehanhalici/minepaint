// src/ui/draw2d.sats
// ui modulu ici 2B GL cizim ilkelleri (draw2d.dats uygular, widgets.dats kullanir): renkli dikdortgen, cerceve, daire.
// Koordinatlar ve renk bilesenleri kayan sayidir (piksel / [0,1]); GL etkisi !GL_IO kanitiyla.
staload "gl/gl_io.sats"

fun gl_draw_rect(
    gio: !GL_IO | x: float,
    y: float,
    w: float,
    h: float,
    r: float,
    g: float,
    b: float,
    a: float
): void = "ext#gl_draw_rect"
fun gl_draw_rect_outline(
    gio: !GL_IO | x: float,
    y: float,
    w: float,
    h: float,
    r: float,
    g: float,
    b: float,
    a: float
): void = "ext#gl_draw_rect_outline"
fun gl_draw_circle(
    gio: !GL_IO | cx: float,
    cy: float,
    radius: float,
    r: float,
    g: float,
    b: float,
    a: float
): void = "ext#gl_draw_circle"
