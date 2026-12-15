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
    | PrimTriangles() => GL_TRIANGLES
    | PrimTriangleStrip() => GL_TRIANGLE_STRIP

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

fn gl_cmd(gio: !GL_IO | c: DrawCmd, u: &UiState):<!exn,!ref,!wrt> void =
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
    | CmdTexOn() => (glEnable(gio | GL_TEXTURE_2D); glBindTexture(gio | GL_TEXTURE_2D, u.dock_tex))
    | CmdVertexT() => (glTexCoord2f(gio | c.r, c.g); glVertex2f(gio | c.x0, c.y0))

// Cekme dongusu: olcu m (scene.sats SceneCur) her komutta kesin azalir; m = 0 sahnenin sonudur. d imlecin yukudur
// (yiginda; sahne yerinde gunceller).
fun scene_pump{m:nat} .<m>. (
    gio: !GL_IO | c: SceneCur(m),
    d: &SceneData,
    u: &UiState
):<!exn,!ref,!wrt> void =
    if scene_pending(c) then let
        val @(cmd, next) = scene_next(c, d, u)
        val () = gl_cmd(gio | cmd, u)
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

// --- Dock onbellegi (karar saf: ui.sats widgets_dock_plan; burada yalniz GL) ---
fn dock_reuse(c: DockCache):<> bool =
    case+ c of
    | DockReuse() => true
    | DockCreate() => false
    | DockRebuild() => false
    | DockDirect() => false

fn dock_create(c: DockCache):<> bool =
    case+ c of
    | DockCreate() => true
    | DockRebuild() => false
    | DockReuse() => false
    | DockDirect() => false

fn dock_capturing(c: DockCache):<> bool =
    case+ c of
    | DockCreate() => true
    | DockRebuild() => true
    | DockReuse() => false
    | DockDirect() => false

// Yeni cizilen dock'u (pencerenin [px0, px1) x [0, ph) dikdortgeni, arka tampon) dokuya kopyalar ve anahtari kaydeder.
// Doku ilk kopyada (DockCreate) bir kez uretilir; her kopyada dock'un fiziksel boyutuna yeniden tanimlanir. Ic bicim
// GL_RGB: orneklenen alfa 1 (dortgen karisimla da bit bit kopyadir); GL_NEAREST (texel = piksel). Doku TEXTURE_2D'ye
// bagli kalir: dokulu tum cizimler (canvas/layer.dats, CmdTexOn) kendi dokusunu baglar.
fn dock_capture(gio: !GL_IO | p: DockPlan, u: &UiState):<!exn,!ref,!wrt> void = let
    val () = if dock_create(p.cache) then u.dock_tex := gl_gen_texture(gio | )
    val () = glBindTexture(gio | GL_TEXTURE_2D, u.dock_tex)
    val () = glTexImage2D(gio | GL_TEXTURE_2D, 0, GL_RGB, p.g.phys.pw, p.g.phys.ph, 0, GL_RGBA, GL_UNSIGNED_BYTE, the_null_ptr)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST)
    val () = glCopyTexSubImage2D(gio | GL_TEXTURE_2D, 0, 0, 0, p.g.phys.px0, 0, p.g.phys.pw, p.g.phys.ph)
in
    widgets_dock_mark(p.g, u)
end

// DockReuse: dokudan tek dortgen (ui/scene.sats scene_dock_copy_begin). DockDirect: yalniz sahne. DockCreate /
// DockRebuild: sahne + kopya (yukseklik ScreenExtent: widgets_render'in ayristirmasi basarili, cizim tamdir).
implement widgets_render_dock(gio | p, u) =
    if dock_reuse(p.cache) then let
        var d: SceneData = scene_data_none()
        val c = scene_dock_copy_begin(p.g.log, d, u)
    in
        scene_pump(gio | c, d, u)
    end else let
        val () = widgets_render(gio | p.g.log.sx, 0.0f, p.g.log.sw, p.g.log.sh, u)
    in
        if dock_capturing(p.cache) then dock_capture(gio | p, u)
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
