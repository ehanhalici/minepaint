// tests/windows/gfx_dx_glue.dats
// modul: gfx
// Direct3D surucusunun (gfx_dx_main.c) pencere yarisi: GERCEK gfx/gfx_win.sats islevleri surulur. Kanitlar parametredir (C'de
// yoktur). rig_dev / rig_chain yalniz sinama icindir: pikseller hazirlama dokusuyla surucude okunur.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/log_io.sats"
staload "sys/mem_io.sats"
staload "win/win.sats"
staload "win_win32/win_state.sats"
staload "win_win32/hwnd.sats"
staload "gfx/gfx.sats"
staload "gfx/gfx_win.sats"
staload "gfx_dx/gfx_state.sats"
staload "gfx_dx/d3d.sats"
staload "gfx_dx/frame.sats"

vtypedef Rig = Option_vt(GfxWin)
extern fun rig_open(logio: !LOG_IO, cio: !CONN_IO | l: !WinLink, h: HwndTry): Rig = "ext#rig_open"
implement rig_open(logio, cio | l, h) = let
    val c = gfx_win_config(logio | l)
in
    case+ c of
    | ~Some_vt(cfg) => let
            val r = gfx_win_open(logio, cio | l, cfg, @{hwnd = h})
            val+ ~W32_CFG() = cfg
        in
            r
        end
    | ~None_vt() => None_vt()
end

extern fun rig_close(logio: !LOG_IO, cio: !CONN_IO | l: !WinLink, r: Rig): void = "ext#rig_close"
implement rig_close(logio, cio | l, r) =
    case+ r of
    | ~Some_vt(w) => gfx_win_close(logio, cio | l, w)
    | ~None_vt() => ()

extern fun rig_attach(gio: !GFX_IO | r: !Rig, g: !Gfx): void = "ext#rig_attach"
implement rig_attach(gio | r, g) =
    case+ r of
    | @Some_vt(w) => let
            val () = gfx_win_attach(gio | w, g)
            prval () = fold@(r)
        in
        end
    | None_vt() => ()

// 0 hazir, 1 ilk kez yetmedi, 2 hala yetmiyor, 3 yuzey yok, 4 aygit gitti.
extern fun rig_fit(
    mio: !MEM_IO, gio: !GFX_IO, cio: !CONN_IO, logio: !LOG_IO | c: !WinConn, r: !Rig, w: int, h: int, g: !Gfx
): int = "ext#rig_fit"
implement rig_fit(mio, gio, cio, logio | c, r, w, h, g) =
    case+ r of
    | @Some_vt(s) => let
            val f = gfx_win_fit(mio, gio, cio, logio | c, s, w, h, g)
            prval () = fold@(r)
        in
            case+ f of
            | SurfaceReady() => 0
            | SurfaceShort() => 1
            | SurfaceStillShort() => 2
            | SurfaceLost() => 4
        end
    | None_vt() => 3

extern fun rig_present(gio: !GFX_IO, cio: !CONN_IO | c: !WinConn, r: !Rig, g: !Gfx): void = "ext#rig_present"
implement rig_present(gio, cio | c, r, g) =
    case+ r of
    | @Some_vt(s) => let
            val () = gfx_win_present(gio, cio | c, s, g)
            prval () = fold@(r)
        in
        end
    | None_vt() => ()

extern fun rig_flush(gio: !GFX_IO | g: !Gfx): void = "ext#rig_flush"
implement rig_flush(gio | g) = let
    val+ @GFX_BOX(r) = g
    val () = frame_flush(gio | r)
    prval () = fold@(g)
in
end

extern fun rig_dev(g: !Gfx): ptr = "ext#rig_dev"
implement rig_dev(g) = let
    val+ @GFX_BOX(r) = g
    val p = (
        case+ r.gpu of
        | GPU_NONE() => the_null_ptr
        | GPU_ON(_, _, _ | d, _, _, _, _, _, _, _, _, _, _, _, _) => d
    ): ptr
    prval () = fold@(g)
in
    p
end

extern fun rig_chain(g: !Gfx): ptr = "ext#rig_chain"
implement rig_chain(g) = let
    val+ @GFX_BOX(r) = g
    val p = (
        case+ r.gpu of
        | GPU_NONE() => the_null_ptr
        | GPU_ON(_, _, _ | _, _, s, _, _, _, _, _, _, _, _, _, _) => s
    ): ptr
    prval () = fold@(g)
in
    p
end
