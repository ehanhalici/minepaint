// src/ui/render.dats
// ui modulunun TEK cizim kabugu: saf sahnenin (ui/scene.dats) komutlarini ceken ve cizim ara katmanina (gfx/gfx.sats
// gfx_ui_cmd) veren dongu ve cizim girisleri (ui.sats widgets_render*). ui'de `!GFX_IO` tutan tek dosya budur. Burada
// aritmetik yoktur (check_modules.py M008): imlec ilerlemesi saf sahnenin scene_next'idir, koordinatlar ve renkler
// komutta hazir gelir. Akis tahsissizdir (imlec ve komut duz kayit).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "gfx/gfx.sats"
staload "ui/ui.sats"
staload "ui/sidebar_state.sats"
staload "ui/scene.sats"

// Cekme dongusu: olcu m (scene.sats SceneCur) her komutta kesin azalir; m = 0 sahnenin sonudur. d imlecin yukudur
// (yiginda; sahne yerinde gunceller).
fun scene_pump{m:nat} .<m>. (
    gio: !GFX_IO | c: SceneCur(m),
    d: &SceneData,
    u: &UiState,
    gfx: !Gfx
):<!exn,!ref,!wrt> void =
    if scene_pending(c) then let
        val @(cmd, next) = scene_next(c, d, u)
        val () = gfx_ui_cmd(gio | cmd, gfx)
    in
        scene_pump(gio | next, d, u, gfx)
    end else
        ()

// Panel yuksekligi ayristirmasi ve kaydirma oturtmasi (saf durum guncellemesi: sidebar_state.sats panel_layout_try)
// cizimden once; aralik disi yukseklikte kenar cubugu o karede cizilmez (ret UiRejects'te).
implement widgets_render(gio | sx, sy, sw, sh, u, gfx) =
    if panel_layout_try(sh, u) then let
        var d: SceneData = scene_data_none()
        val c = scene_sidebar_begin(sx, sy, sw, d, u)
    in
        scene_pump(gio | c, d, u, gfx)
    end

// --- Dock onbellegi (karar saf: ui.sats widgets_dock_plan; burada yalniz cizim) ---
fn dock_reuse{a:int}(c: DockCache(a)):<> bool =
    case+ c of
    | DockReuse() => true
    | DockCreate() => false
    | DockRebuild() => false
    | DockDirect() => false

fn dock_capturing{a:int}(c: DockCache(a)):<> bool =
    case+ c of
    | DockCreate() => true
    | DockRebuild() => true
    | DockReuse() => false
    | DockDirect() => false

// Yeni cizilen dock'un fiziksel dikdortgenini onbellege kopyalar ve anahtari kaydeder.
fn dock_capture(gio: !GFX_IO | p: DockPlan, u: &UiState, gfx: !Gfx):<!exn,!ref,!wrt> void = let
    val () = gfx_dock_capture(gio | p.g.phys, gfx)
in
    widgets_dock_mark(p.g, u)
end

// DockReuse: dokudan tek dortgen (ui/scene.sats scene_dock_copy_begin). DockDirect: yalniz sahne. DockCreate /
// DockRebuild: sahne + kopya (yukseklik ScreenExtent: widgets_render'in ayristirmasi basarili, cizim tamdir).
implement widgets_render_dock(gio | p, u, gfx) =
    if dock_reuse(p.cache) then let
        var d: SceneData = scene_data_none()
        val c = scene_dock_copy_begin(p.g.log, d, u)
    in
        scene_pump(gio | c, d, u, gfx)
    end else let
        val () = widgets_render(gio | p.g.log.sx, 0.0f, p.g.log.sw, p.g.log.sh, u, gfx)
    in
        if dock_capturing(p.cache) then dock_capture(gio | p, u, gfx)
    end

implement widgets_render_floating_toggle(gio | win_w, cur_time, u, gfx) = let
    var d: SceneData = scene_data_none()
    val c = scene_toggle_begin(win_w, cur_time, d, u)
in
    scene_pump(gio | c, d, u, gfx)
end

implement widgets_render_gear(gio | gx, u, gfx) = let
    var d: SceneData = scene_data_none()
    val c = scene_gear_begin(gx, d, u)
in
    scene_pump(gio | c, d, u, gfx)
end

implement widgets_render_settings(gio | win_w, win_h, u, gfx) = let
    var d: SceneData = scene_data_none()
    val c = scene_settings_begin(win_w, win_h, d, u)
in
    scene_pump(gio | c, d, u, gfx)
end
