// src/ui/render_gl.dats
// ui modulunun TEK GL kabugu: saf sahnenin (ui/scene.dats) komutlarini ceken dongu, her komutu GL cagrilarina ceviren
// yorumlayici ve iki cizim girisi (ui.sats widgets_render, widgets_render_floating_toggle). ui'de `!GL_IO` tutan tek
// dosya budur. Burada aritmetik yoktur (check_modules.py M008): imlec ilerlemesi saf sahnenin scene_next'idir, her
// komut sabit bir GL cagri dizisidir, koordinatlar ve renkler komutta hazir gelir. Akis tahsissizdir (imlec ve komut
// duz kayit).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "gl/gl_io.sats"
staload "ui/ui.sats"
staload "ui/sidebar_state.sats"
staload "ui/scene.sats"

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

fn gl_cmd(gio: !GL_IO | c: DrawCmd):<!exn,!ref,!wrt> void =
    case+ c.tag of
    | CmdState2D() => gl_state2d(gio | )
    | CmdPointSize() => glPointSize(gio | c.x0)
    | CmdFill() => gl_quad(gio | GL_QUADS, c)
    | CmdFrame() => gl_quad(gio | GL_LINE_LOOP, c)
    | CmdBegin() => (
        // Nokta ilkelinde x0 nokta boyudur (metin: glif olcegi); diger ilkellerde 0 ve kullanilmaz.
        case+ c.prim of
        | PrimPoints() => (glPointSize(gio | c.x0); glBegin(gio | prim_code(c.prim)))
        | PrimQuads() => glBegin(gio | prim_code(c.prim))
        | PrimQuadStrip() => glBegin(gio | prim_code(c.prim))
        | PrimTriangleFan() => glBegin(gio | prim_code(c.prim))
    )
    | CmdColor3() => glColor3f(gio | c.r, c.g, c.b)
    | CmdColor4() => glColor4f(gio | c.r, c.g, c.b, c.a)
    | CmdVertex() => glVertex2f(gio | c.x0, c.y0)
    | CmdEnd() => glEnd(gio | )

// Cekme dongusu: olcu m (scene.sats SceneCur) her komutta kesin azalir; m = 0 sahnenin sonudur. d imlecin yukudur
// (yiginda; sahne yerinde gunceller).
fun scene_pump{m:nat} .<m>. (
    gio: !GL_IO | c: SceneCur(m),
    d: &SceneData,
    u: &UiState
):<!exn,!ref,!wrt> void =
    if scene_pending(c) then let
        val @(cmd, next) = scene_next(c, d, u)
        val () = gl_cmd(gio | cmd)
    in
        scene_pump(gio | next, d, u)
    end else
        ()

// Panel yuksekligi ayristirmasi ve kaydirma oturtmasi (saf durum guncellemesi: sidebar_state.sats panel_layout_try)
// cizimden once; aralik disi yukseklikte kenar cubugu o karede cizilmez (ret UiRejects'te).
implement widgets_render(gio | sx, sy, sw, sh, u) =
    if panel_layout_try(sh, u) then let
        var d: SceneData = scene_data_none()
        val c = scene_sidebar_begin(sx, sy, sw, d, u)
    in
        scene_pump(gio | c, d, u)
    end

implement widgets_render_floating_toggle(gio | win_w, cur_time, u) = let
    var d: SceneData = scene_data_none()
    val c = scene_toggle_begin(win_w, cur_time, d, u)
in
    scene_pump(gio | c, d, u)
end

implement widgets_render_gear(gio | gx, u) = let
    var d: SceneData = scene_data_none()
    val c = scene_gear_begin(gx, d, u)
in
    scene_pump(gio | c, d, u)
end

implement widgets_render_settings(gio | win_w, win_h, u) = let
    var d: SceneData = scene_data_none()
    val c = scene_settings_begin(win_w, win_h, d, u)
in
    scene_pump(gio | c, d, u)
end
