// tests/os/session.dats
// modul: window
// Gercek oturum yorumlayicisi (window/effects.dats) sahte isletim sistemi uzerinde: C surucusunun (session_main.c)
// cagirdigi ince sarmalayicilar.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "effect/need.sats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "sys/mem_io.sats"
staload "sys/effect_root.sats"
staload "canvas/canvas.sats"
staload "ui/ui.sats"
staload "window/effects.sats"

datavtype Box = BOX of (LOG_IO, CLOCK_IO, FS_IO, MEM_IO | @{ui = UiState, bufs = SessionBufs})

extern fun ostest_new(): Box = "ext#ostest_new"
implement ostest_new() = let
    val (a, b, c, d | ()) = env_open()
in
    BOX(a, b, c, d | @{ui = ui_state_new(), bufs = session_bufs_new()})
end

extern fun ostest_free(b: Box): void = "ext#ostest_free"
implement ostest_free(b) = let
    val+ ~BOX(x, y, z, w | r) = b
    val () = ui_state_free(r.ui)
    val () = session_bufs_free(r.bufs)
in
    env_close(x, y, z, w |)
end

extern fun ostest_color(b: !Box, c: float): void = "ext#ostest_color"
implement ostest_color(b, c) = let
    val+ @BOX(_, _, _, _ | r) = b
    val () = r.ui.cur_r := c
    prval () = fold@(b)
in
end

extern fun ostest_save(b: !Box): void = "ext#ostest_save"
implement ostest_save(b) = let
    val+ @BOX(l, _, f, _ | r) = b
    val () = session_save(f, l | r.bufs, r.ui)
    prval () = fold@(b)
in
end

// 0 = cikista kayit serbest, 1 = okuma hatasi, 2 = kesilmis okuma.
extern fun ostest_load{n,nb:int}(b: !Box, cr: CanvasIn(n), ca: !CanvasArena(n, nb)): int = "ext#ostest_load"
implement ostest_load(b, cr, ca) = let
    val+ @BOX(l, _, f, _ | r) = b
    val p = session_load(f, l | r.bufs, cr, ca, r.ui)
    prval () = fold@(b)
in
    case+ p of
    | SaveAllowed() => 0
    | SaveSuppressedLoadFailed() => 1
    | SaveSuppressedLoadTruncated() => 2
end
