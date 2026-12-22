// src/gfx_gl/gl_ui.dats
// OpenGL arka ucunun arayuz yorumlayicisi (yuz: gfx/gfx.sats): her DrawCmd sabit bir GL cagri dizisidir. Koordinatlar ve
// renkler komutta hazir gelir; burada aritmetik yoktur (M008).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gfx/draw_cmd.sats"
staload "gfx/gfx.sats"
staload "gfx_state.sats"
staload "gfx_gl/gl_io.sats"
staload "gfx_gl/gl_names_pure.sats"

// Fiziksel izdusum; arayuz gecisi mantiksal koordinatla cizer: modelview glScalef(q / 4) (q = 4'te birim olcek, cizim
// bit bit ayni). Tuval bir sonraki karede kendi modelview'unu yukler (gfx_canvas_begin glLoadIdentity).
implement gfx_ui_begin(gio | v, g) = let
    val () = glViewport(gio | 0, 0, v.w, v.h)
    val () = glMatrixMode(gio | GL_PROJECTION)
    val () = glLoadIdentity(gio | )
    val () = glOrtho(gio | 0.0, v.ortho_w, v.ortho_h, 0.0, ~1.0, 1.0)
    val () = glMatrixMode(gio | GL_MODELVIEW)
    val () = glLoadIdentity(gio | )
in
    glScalef(gio | v.scale, v.scale, 1.0f)
end

fn prim_code(p: Prim):<> int =
    case+ p of
    | PrimQuads() => GL_QUADS
    | PrimQuadStrip() => GL_QUAD_STRIP
    | PrimTriangleFan() => GL_TRIANGLE_FAN
    | PrimTriangles() => GL_TRIANGLES
    | PrimTriangleStrip() => GL_TRIANGLE_STRIP

// Dortgen (x0, y0)-(x1, y1): renk, ilkel, saat yonunde dort kose, son.
fn gl_quad(gio: !GFX_IO | mode: int, c: DrawCmd):<!exn,!ref,!wrt> void = let
    val () = glColor4f(gio | c.r, c.g, c.b, c.a)
    val () = glBegin(gio | mode)
    val () = glVertex2f(gio | c.x0, c.y0)
    val () = glVertex2f(gio | c.x1, c.y0)
    val () = glVertex2f(gio | c.x1, c.y1)
    val () = glVertex2f(gio | c.x0, c.y1)
in
    glEnd(gio | )
end

fn gl_state2d(gio: !GFX_IO | ):<!exn,!ref,!wrt> void = let
    val () = glDisable(gio | GL_DEPTH_TEST)
    val () = glDisable(gio | GL_TEXTURE_2D)
    val () = glEnable(gio | GL_BLEND)
in
    glBlendFunc(gio | GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA)
end

fn draw_cmd(gio: !GFX_IO | c: DrawCmd, dock_tex: uint):<!exn,!ref,!wrt> void =
    case+ c.tag of
    | CmdState2D() => gl_state2d(gio | )
    | CmdFill() => gl_quad(gio | GL_QUADS, c)
    | CmdFrame() => gl_quad(gio | GL_LINE_LOOP, c)
    | CmdBegin() => glBegin(gio | prim_code(c.prim))
    | CmdColor3() => glColor3f(gio | c.r, c.g, c.b)
    | CmdColor4() => glColor4f(gio | c.r, c.g, c.b, c.a)
    | CmdVertex() => glVertex2f(gio | c.x0, c.y0)
    | CmdVertexC() => (glColor4f(gio | c.r, c.g, c.b, c.a); glVertex2f(gio | c.x0, c.y0))
    | CmdEnd() => glEnd(gio | )
    | CmdTexOn() => (glEnable(gio | GL_TEXTURE_2D); glBindTexture(gio | GL_TEXTURE_2D, dock_tex))
    | CmdVertexT() => (glTexCoord2f(gio | c.r, c.g); glVertex2f(gio | c.x0, c.y0))

implement gfx_ui_cmd(gio | c, g) = let
    val+ @GFX_BOX(gs) = g
    val () = draw_cmd(gio | c, gs.dock_tex)
    prval () = fold@(g)
in
    ()
end

// Arka tamponun dock dikdortgenini dokuya kopyalar. Doku ilk kopyada bir kez uretilir; her kopyada dock'un fiziksel
// boyutuna yeniden tanimlanir. Ic bicim GL_RGB: orneklenen alfa 1 (dortgen karisimla da bit bit kopyadir); GL_NEAREST
// (texel = piksel). Doku TEXTURE_2D'ye bagli kalir: dokulu tum cizimler kendi dokusunu baglar.
implement gfx_dock_capture(gio | d, g) = let
    val+ @GFX_BOX(gs) = g
    val () = if gl_name_unset(gs.dock_tex) then gs.dock_tex := gl_gen_texture(gio | )
    val () = glBindTexture(gio | GL_TEXTURE_2D, gs.dock_tex)
    prval () = fold@(g)
    val () = glTexImage2D(gio | GL_TEXTURE_2D, 0, GL_RGB, d.pw, d.ph, 0, GL_RGBA, GL_UNSIGNED_BYTE, the_null_ptr)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST)
in
    glCopyTexSubImage2D(gio | GL_TEXTURE_2D, 0, 0, 0, d.px0, 0, d.pw, d.ph)
end
