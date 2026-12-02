// src/ui/render_gl.dats
// ui modulunun TEK GL kabugu: saf sahnenin (ui/scene.dats) komutlarini GL cagrilarina ceviren yorumlayici ve iki
// cizim girisi (ui.sats widgets_render, widgets_render_floating_toggle). ui'de `!GL_IO` tutan tek dosya budur.
// Burada aritmetik ve dongu yoktur (check_modules.py M008): her komut sabit bir GL cagri dizisidir, koordinatlar
// ve renkler komutta hazir gelir. Komut akisi tahsissizdir: sahne komutlari sirayla bu aliciya verir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "gl/gl_io.sats"
staload "ui/ui.sats"
staload "ui/sidebar_state.sats"
staload "ui/scene.sats"
staload _ = "ui/scene.dats"

fn prim_code(p: Prim):<> int =
    case+ p of
    | PrimQuads() => GL_QUADS
    | PrimQuadStrip() => GL_QUAD_STRIP
    | PrimTriangleFan() => GL_TRIANGLE_FAN
    | PrimPoints() => GL_POINTS

// Dortgen (x0, y0)-(x1, y1): renk, ilkel, saat yonunde dort kose, son.
fn gl_quad(gio: !GL_IO | mode: int, c: DrawCmd):<!exn,!ref,!wrt> void = let
    val () = glColor4f(gio | c.r, c.g, c.b, c.a)
    val () = glBegin(gio | mode)
    val () = glVertex2f(gio | c.x0, c.y0)
    val () = glVertex2f(gio | c.x1, c.y0)
    val () = glVertex2f(gio | c.x1, c.y1)
    val () = glVertex2f(gio | c.x0, c.y1)
in
    glEnd(gio | )
end

fn gl_state2d(gio: !GL_IO | ):<!exn,!ref,!wrt> void = let
    val () = glDisable(gio | GL_DEPTH_TEST)
    val () = glDisable(gio | GL_TEXTURE_2D)
    val () = glEnable(gio | GL_BLEND)
in
    glBlendFunc(gio | GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA)
end

implement scene$emit<GL_IO> (gio | c) =
    case+ c.tag of
    | CmdState2D() => gl_state2d(gio | )
    | CmdPointSize() => glPointSize(gio | c.x0)
    | CmdFill() => gl_quad(gio | GL_QUADS, c)
    | CmdFrame() => gl_quad(gio | GL_LINE_LOOP, c)
    | CmdBegin() => glBegin(gio | prim_code(c.prim))
    | CmdColor3() => glColor3f(gio | c.r, c.g, c.b)
    | CmdColor4() => glColor4f(gio | c.r, c.g, c.b, c.a)
    | CmdVertex() => glVertex2f(gio | c.x0, c.y0)
    | CmdEnd() => glEnd(gio | )

// Panel yuksekligi ayristirmasi ve kaydirma oturtmasi (saf durum guncellemesi: sidebar_state.sats panel_layout_try)
// cizimden once; aralik disi yukseklikte kenar cubugu o karede cizilmez (ret UiRejects'te). Sahne durumu yalniz okur.
implement widgets_render(gio | sx, sy, sw, sh, u) =
    if panel_layout_try(sh, u) then scene_sidebar<GL_IO>(gio | sx, sy, sw, u)

implement widgets_render_floating_toggle(gio | win_w, cur_time, u) =
    scene_toggle<GL_IO>(gio | win_w, cur_time, u)
