// src/win_wl/wl_link.dats
// Wayland arka ucunun yasam dongusu ve olay yarisi (yuz: win/win.sats): baglanti, pencere, olcek, olay okuma. Butun kararlar saf
// yuzdedir (win_wl/wl_pure.sats); burada kutu acilir, saf adim cagrilir, kutu kapanir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/log_io.sats"
staload "sys/buf.sats"
staload "sys/mem_io.sats"
staload "sys/ret.sats"
staload "sys/time_units.sats"
staload "window/input.sats"
staload "ui/ui.sats"
staload "win/win_event_pure.sats"
staload "win/win.sats"
staload "win_wl/posix.sats"
staload "win_wl/sock.sats"
staload "win_wl/shm.sats"
staload "win_wl/wire_pure.sats"
staload "win_wl/wl_pure.sats"
staload "win_wl/link_pure.sats"
staload "win_wl/pump.sats"
staload "win_state.sats"

implement win_link_open(logio, fsio | ) =
    case+ sock_open(logio, fsio | ) of
    | ~None_vt() => None_vt()
    | ~Some_vt(f) => Some_vt(WL_LINK(f, fdq_new(), wl_rec_new()))

implement win_link_close(logio, cio | l) = let
    val+ ~WL_LINK(f, q, r) = l
    val () = fd_drop(f)
    val () = fdq_free(q)
in
    wl_rec_free(r)
end

implement win_cfg_free(logio, cio | c) = let
    val+ ~WL_CFG() = c
in
end

// --- Pencere ---
fn open_registry(l: !WinLink):<!wrt> bool = let
    val+ @WL_LINK(_, _, r) = l
    val ok = wl_open_registry(r)
    prval () = fold@(l)
in
    ok
end

fn open_window(l: !WinLink, title: WinTitle):<!wrt> OpenFate = let
    val+ @WL_LINK(_, _, r) = l
    val o = wl_open_window(r, title)
    prval () = fold@(l)
in
    o
end

fn open_failed(logio: !LOG_IO | line: string):<!exn,!ref,!wrt> bool = let
    val () = log_error(logio | line)
in
    false
end

fn settle_or_fail(logio: !LOG_IO, cio: !CONN_IO | l: !WinLink, g: Goal, line: string):<!exn,!ref,!wrt> bool =
    if link_settle(logio, cio | l, g) then true else open_failed(logio | line)

fn open_role(logio: !LOG_IO, cio: !CONN_IO | l: !WinLink, title: WinTitle):<!exn,!ref,!wrt> bool =
    case+ open_window(l, title) of
    | OpenSent() => settle_or_fail(
            logio, cio | l, GoalConfigured(),
            "{\"level\":\"error\",\"event\":\"wl_connect\",\"status\":\"failed\",\"reason\":\"no_configure\",\"fallback\":\"app_create_aborted\"}"
        )
    | OpenMissing() => open_failed(
            logio |
            "{\"level\":\"error\",\"event\":\"wl_globals\",\"status\":\"failed\",\"reason\":\"required_interface_missing\",\"fallback\":\"app_create_aborted\"}"
        )
    | OpenFull() => open_failed(
            logio |
            "{\"level\":\"error\",\"event\":\"wl_globals\",\"status\":\"failed\",\"reason\":\"output_buffer_full\",\"fallback\":\"app_create_aborted\"}"
        )

fn open_all(logio: !LOG_IO, cio: !CONN_IO | l: !WinLink, title: WinTitle):<!exn,!ref,!wrt> bool =
    if open_registry(l) then (
        if settle_or_fail(
            logio, cio | l, GoalSynced(),
            "{\"level\":\"error\",\"event\":\"wl_connect\",\"status\":\"failed\",\"reason\":\"no_globals\",\"fallback\":\"app_create_aborted\"}"
        ) then
            open_role(logio, cio | l, title)
        else
            false
    ) else
        open_failed(
            logio |
            "{\"level\":\"error\",\"event\":\"wl_globals\",\"status\":\"failed\",\"reason\":\"registry_not_sent\",\"fallback\":\"app_create_aborted\"}"
        )

// Olcek ilk configure'la birlikte bellidir ve oturum boyunca degismez (X11 ile ayni karar).
fn window_sized(l: !WinLink, w: int, h: int):<!wrt> ScaleChoice = let
    val+ @WL_LINK(_, _, r) = l
    val c = wl_open_scale(r)
    val () = wl_open_done(r, c.q, extent_of(w), extent_of(h), ui_min_window_w(c.q))
    prval () = fold@(l)
in
    c
end

fn scale_read(logio: !LOG_IO | c: ScaleChoice):<!exn,!ref,!wrt> ScaleRead = let
    val () =
        if c.ok then () else log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"wl_scale\",\"status\":\"rejected\",\"reason\":\"out_of_range\",\"fallback\":\"nearest_supported\"}"
        )
in
    @{q = c.q, verdict = ScaleAccepted()}
end

implement win_window_open(logio, cio | l, cfg, w, h, title) = let
    val ok = open_all(logio, cio | l, title)
    val sr = scale_read(logio | window_sized(l, w, h))
in
    @{ok = ok, id = @{shown = ok}, scale = sr}
end

// Yuzeyler ve roller baglantiyla birlikte bilesimcide yok olur.
implement win_window_close(logio, cio | l, id) = ()

// --- Imlec: kendi arti imlecimiz (tema kutuphanesi yok) ---
fn cursor_px(l: !WinLink):<> [c:nat | 24 <= c; c <= 72] int(c) = let
    val+ @WL_LINK(_, _, r) = l
    val c = cursor_side(r)
    prval () = fold@(l)
in
    c
end

fn cursor_paint{lm:addr}(pf: !array_v(Byte, lm, CURSOR_BYTES) | p: ptr(lm), c: [c:nat | 24 <= c; c <= 72] int(c)):<!wrt> void = let
    val (pfn | a) = arrayptr_objectify(pf | p)
    val () = cursor_draw(a, c)
    val (pf1 | _) = arrayptr_unobjectify(pfn | a)
    prval () = pf := pf1
in
end

fn cursor_send{j:nat}(cio: !CONN_IO | l: !WinLink, g: !FdAt(j)):<!exn,!ref,!wrt> bool = let
    val+ @WL_LINK(f, _, r) = l
    val asked = wl_cursor_buffer(r)
    val sent = (if asked then sock_send_fd(cio | f, g, r) else IoLost()): IoFate
    prval () = fold@(l)
in
    case+ sent of
    | IoMoved() => true
    | IoNone() => false
    | IoLost() => false
end

fn cursor_fill{j:nat}(has: FILE_SIZE(j, 0, CURSOR_BYTES), cio: !CONN_IO | l: !WinLink, g: !FdAt(j)):<!exn,!ref,!wrt> bool = let
    val z = i2sz(CURSOR_BYTES)
    val (pf | p) = c_mmap(has, cio | the_null_ptr, z, MAP_RW, MAP_BOTH, g, 0L)
in
    if eq_ptr1_ptr1(p, MAP_FAILED) then let
        prval None_v() = pf
    in
        false
    end else let
        prval Some_v(@(pa, pu)) = pf
        val () = cursor_paint(pa | p, cursor_px(l))
        val () = if ret_zero(c_munmap(cio, @(pa, pu) | p, z)) then () else ()
    in
        cursor_send(cio | l, g)
    end
end

fn cursor_open(mio: !MEM_IO, cio: !CONN_IO | l: !WinLink):<!exn,!ref,!wrt> bool = let
    val name = text_new(SHM_NAME_CAP)
    val (has | g) = shm_object(mio, cio | name, 20736L)
    val () = text_free(name)
in
    if fd_ok(g) then let
        prval HasBytes(ps) = has
        val ok = cursor_fill(ps, cio | l, g)
        val () = fd_drop(g)
    in
        ok
    end else let
        val () = fd_drop(g)
    in
        false
    end
end

implement win_start(mio, logio, cio | l, id) = let
    val () =
        if cursor_open(mio, cio | l) then () else log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"wl_buffer\",\"status\":\"failed\",\"reason\":\"cursor_image\",\"fallback\":\"compositor_cursor\"}"
        )
in
    l
end

implement win_stop(logio, cio | c) = @(c, @{shown = true})

// --- Olaylar ---
implement win_tick(c, now) = let
    val+ @WL_LINK(_, _, r) = c
    val () = wl_repeat(r, now)
    prval () = fold@(c)
in
end

fn queued(c: !WinConn):<!wrt> PendingCount = let
    val+ @WL_LINK(_, _, r) = c
    val n = wl_queued(r)
    prval () = fold@(c)
in
    @(true, n)
end

implement win_pending(cio, logio | c) = let
    val () = if link_pump(logio, cio | c, 0) then () else ()
in
    queued(c)
end

implement win_next(cio, logio | c, ev) = let
    val+ @WL_LINK(_, _, r) = c
    val () = wl_pop(r)
    val () = ev := 0
    prval () = fold@(c)
in
end

fn current(c: !WinConn):<> WlEv = let
    val+ @WL_LINK(_, _, r) = c
    val e = wl_cur(r)
    prval () = fold@(c)
in
    e
end

implement win_decode(c, ev, now) = ev_input(current(c), now)

implement win_peek(cio, logio | c, ev) = let
    val+ @WL_LINK(_, _, r) = c
    val p = wl_peek(r)
    prval () = fold@(c)
in
    p
end

implement win_pen_sample(cio, logio | c, ev, now, inp) = let
    val e = current(c)
    val p = pen_pressure(e.pen)
in
    case+ e.tip of
    | TipNib() => input_set_stylus_pressure(p, now, inp)
    | TipEraser() => input_set_eraser_pressure(p, now, inp)
end
