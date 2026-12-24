// src/surf_cpu_win32/surf_cpu_win32.dats
// CPU ciziminin Win32 pencere yarisi (yuz: gfx/gfx_win.sats): goruntunun degisen dikdortgenleri GDI ile gonderilir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/log_io.sats"
staload "win_win32/hwnd.sats"
staload "win/win.sats"
staload "win_state.sats"
staload "gfx/gfx.sats"
staload "gfx/gfx_win.sats"
staload "gfx_cpu/surf_pure.sats"
staload "gfx_cpu/scene_pure.sats"
staload "gfx_state.sats"
staload "surf_state.sats"
staload "surf_cpu_win32/gdi_pure.sats"
staload "surf_cpu_win32/gdi_send.sats"

implement gfx_win_config(logio | l) = Some_vt(W32_CFG())

implement gfx_win_open(logio, cio | l, cfg, id) =
    if hwnd_is_open(id.hwnd) then
        Some_vt(GDI_SURF(trail_new()))
    else let
        val () = log_error(
            logio |
            "{\"level\":\"error\",\"event\":\"cpu_surface\",\"status\":\"failed\",\"reason\":\"no_window\",\"fallback\":\"app_create_aborted\"}"
        )
    in
        None_vt()
    end

implement gfx_win_attach(gio | w, g) = gfx_init(gio | g)

fn trail_report(logio: !LOG_IO | s: !GfxSurface):<!exn,!ref,!wrt> void = let
    val+ @GDI_SURF(t) = s
    val () = (
        if trail_due(t) then let
            val () = log_error(logio | fate_line(t.last))
        in
            t := trail_told(t)
        end else
            ()
    ): void
    prval () = fold@(s)
in
end

implement gfx_win_close(logio, cio | l, w) = let
    val () = trail_report(logio | w)
    val+ ~GDI_SURF(_) = w
in
end

// Goruntu dogrudan gonderilir: pencereye bagli bellek yoktur. gfx_win_present LOG_IO almaz: onceki karenin hatasi burada loglanir.
implement gfx_win_fit(mio, gio, cio, logio | c, s, w, h, g) = let
    val () = trail_report(logio | s)
in
    gfx_resize(mio, gio | w, h, g)
end

implement gfx_win_present(gio, cio | c, w, g) = let
    val+ @W32_CONN(id, _) = c
    val+ @GDI_SURF(t) = w
    val+ @GFX_BOX(r) = g
    val @(a, b) = scene_send(r.sc)
    val+ @SURF(d, frame, _) = r.surf
    val f = gdi_send(cio | id.hwnd, frame, d, a, b)
    prval () = fold@(r.surf)
    val () = scene_sent(r, fate_shown(f))
    val () = t := trail_next(t, f)
    prval () = fold@(g)
    prval () = fold@(w)
    prval () = fold@(c)
in
end
