// src/win_win32/win32_window.dats
// Win32 arka ucunun yasam dongusu (yuz: win/win.sats): DPI kipi, pencere sinifi, pencere, olcek. Olay yarisi:
// win_win32/win32_events.dats; pencere islevi: win_win32/proc.dats.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/ret.sats"
staload "sys/log_io.sats"
staload "ui/ui.sats"
staload "win/win.sats"
staload "win_win32/hwnd.sats"
staload "win_win32/msg_pure.sats"
staload "win_win32/w32_pure.sats"
staload "win_win32/open_pure.sats"
staload "win_win32/win32.sats"
staload "win_win32/conn_state.sats"
staload "win_state.sats"

#define CLASS_NAME "MinePaintWindow"

// Beklenen donusu vermeyen, sonucu degistirmeyen cagri: tek satir.
fn warn_unless(logio: !LOG_IO | ok: bool, line: string):<!exn,!ref,!wrt> void = if ok then () else log_error(logio | line)

// --- Baglanti ---
// Fiziksel piksel: olcekleme Windows'a birakilmaz (bulanik olurdu). Once her ekranin kendi olcegi (Windows 10 1703+), olmazsa sistem
// olcegi; ikisi de olmazsa Windows pencereyi kendisi buyutur, program calisir.
fn dpi_aware():<!exn,!ref,!wrt> bool =
    if ret_nonzero(SetProcessDpiAwarenessContext(DPI_PER_MONITOR)) then true
    else ret_nonzero(SetProcessDpiAwarenessContext(DPI_SYSTEM))

implement win_link_open(logio, fsio | ) = let
    val () = warn_unless(
        logio | dpi_aware(),
        "{\"level\":\"warn\",\"event\":\"win32_dpi\",\"status\":\"failed\",\"reason\":\"awareness_not_set\",\"fallback\":\"system_scaling\"}"
    )
in
    Some_vt(W32_LINK(@{inst = GetModuleHandleW(the_null_ptr)}))
end

implement win_link_close(logio, cio | l) = let
    val+ ~W32_LINK(_) = l
in
end

implement win_cfg_free(logio, cio | c) = let
    val+ ~W32_CFG() = c
in
end

// --- Pencere ---
fn class_register(cio: !CONN_IO | inst: ptr):<!exn,!ref,!wrt> bool = let
    var name = @[usint][TITLE_CAP](WIDE_ZERO)
    val n = MultiByteToWideChar(view@ name | UTF8, 0UL, CLASS_NAME, ~1, addr@ name, TITLE_CAP)
    // Windows LPARAM'i tamsayi yazar, islevimiz isaretci okur: x64 cagri kuralinda ikisi de ayni yazmactaki 64 bittir.
    var proc: WndProcFn = w32_wndproc
    var c: WndClass
    val () = c.cbSize := WNDCLASS_BYTES
    val () = c.style := 0u
    val () = c.lpfnWndProc := proc
    val () = c.cbClsExtra := 0
    val () = c.cbWndExtra := EXTRA_BYTES
    val () = c.hInstance := inst
    val () = c.hIcon := the_null_ptr
    val () = c.hCursor := LoadCursorW(cio | the_null_ptr, CURSOR_CROSS)
    val () = c.hbrBackground := the_null_ptr
    val () = c.lpszMenuName := the_null_ptr
    val () = c.lpszClassName := addr@ name
    val () = c.hIconSm := the_null_ptr
    val a = RegisterClassExW(cio | c)
in
    ret_both(ret_nonzero(n), atom_ok(a))
end

fn class_drop(cio: !CONN_IO | inst: ptr):<!exn,!ref,!wrt> bool = let
    var name = @[usint][TITLE_CAP](WIDE_ZERO)
    val () = drop_int(MultiByteToWideChar(view@ name | UTF8, 0UL, CLASS_NAME, ~1, addr@ name, TITLE_CAP))
in
    ret_nonzero(UnregisterClassW(cio, view@ name | addr@ name, inst))
end

fn window_create(logio: !LOG_IO, cio: !CONN_IO | inst: ptr, w: int, h: int, title: string):<!exn,!ref,!wrt> HwndTry = let
    var name = @[usint][TITLE_CAP](WIDE_ZERO)
    val () = drop_int(MultiByteToWideChar(view@ name | UTF8, 0UL, CLASS_NAME, ~1, addr@ name, TITLE_CAP))
    var text = @[usint][TITLE_CAP](WIDE_ZERO)
    val () = warn_unless(
        logio | ret_nonzero(MultiByteToWideChar(view@ text | UTF8, 0UL, title, ~1, addr@ text, TITLE_CAP)),
        "{\"level\":\"warn\",\"event\":\"win32_title\",\"status\":\"rejected\",\"reason\":\"not_converted\",\"fallback\":\"empty_title\"}"
    )
in
    CreateWindowExW(
        cio, view@ name, view@ text |
        0UL, addr@ name, addr@ text, WINDOW_STYLE, USE_DEFAULT, USE_DEFAULT, w, h, the_null_ptr, the_null_ptr, inst, the_null_ptr
    )
end

fn scale_read(c: DpiScale):<> ScaleRead =
    case+ c.seen of
    | DpiOk() => @{q = c.q, verdict = ScaleAccepted()}
    | DpiMissing() => ui_scale_missing()
    | DpiOdd() => @{q = c.q, verdict = ScaleOutOfRange()}

fn lint_of(v: int):<> lint = g0int2int_int_lint(v)

// Olcek pencerenin acildigi ekranindir ve oturum boyunca degismez. Istenen boyut istemci alanidir: pencere gizliyken duzeltilir, en
// kucuk boyut gosterilmeden once BIR kez yazilir.
fn window_settle{w,h:pos}(logio: !LOG_IO, cio: !CONN_IO | win: Hwnd, w: int(w), h: int(h)):<!exn,!ref,!wrt> ScaleRead = let
    val dpi = GetDpiForWindow(cio | win)
    val sr = scale_read(dpi_scale(dpi))
    val () = drop_lint(SetWindowLongW(cio | win, EXTRA_MIN_W, lint_of(ui_min_window_w(sr.q))))
    val () = drop_lint(SetWindowLongW(cio | win, EXTRA_MIN_H, lint_of(MIN_CLIENT_H)))
    val o = outer_size(cio | @{w = w32_extent_of(w), h = w32_extent_of(h)}, dpi)
    val () = warn_unless(
        logio | ret_nonzero(SetWindowPos(cio | win, the_null_ptr, 0, 0, o.w, o.h, POS_RESIZE)),
        "{\"level\":\"warn\",\"event\":\"win32_size\",\"status\":\"failed\",\"reason\":\"set_window_pos\",\"fallback\":\"default_size\"}"
    )
    val () = drop_int(ShowWindow(cio | win, SHOW_DEFAULT))
in
    sr
end

fn window_failed(logio: !LOG_IO | win: HwndTry, line: string):<!exn,!ref,!wrt> WinOpened = let
    val () = log_error(logio | line)
in
    @{ok = false, id = @{hwnd = win}, scale = ui_scale_missing()}
end

implement win_window_open(logio, cio | l, cfg, w, h, title) = let
    val+ @W32_LINK(r) = l
    val inst = r.inst
    prval () = fold@(l)
    val named = class_register(cio | inst)
    val win = window_create(logio, cio | inst, w, h, title)
in
    if hwnd_is_open(win) then
        @{ok = true, id = @{hwnd = win}, scale = window_settle(logio, cio | win, w, h)}
    else if named then
        window_failed(
            logio | win,
            "{\"level\":\"error\",\"event\":\"win32_window\",\"status\":\"failed\",\"reason\":\"create_window\",\"fallback\":\"app_create_aborted\"}"
        )
    else
        window_failed(
            logio | win,
            "{\"level\":\"error\",\"event\":\"win32_window\",\"status\":\"failed\",\"reason\":\"register_class\",\"fallback\":\"app_create_aborted\"}"
        )
end

fn window_destroy(logio: !LOG_IO, cio: !CONN_IO | win: HwndTry):<!exn,!ref,!wrt> void =
    if hwnd_is_open(win) then
        warn_unless(
            logio | ret_nonzero(DestroyWindow(cio | win)),
            "{\"level\":\"warn\",\"event\":\"win32_destroy\",\"status\":\"failed\",\"reason\":\"destroy_window\",\"fallback\":\"ignored\"}"
        )
    else
        ()

implement win_window_close(logio, cio | l, id) = let
    val+ @W32_LINK(r) = l
    val inst = r.inst
    prval () = fold@(l)
    val () = window_destroy(logio, cio | id.hwnd)
in
    warn_unless(
        logio | class_drop(cio | inst),
        "{\"level\":\"warn\",\"event\":\"win32_class\",\"status\":\"failed\",\"reason\":\"unregister_class\",\"fallback\":\"ignored\"}"
    )
end

// --- Olay durumu ---
fn no_pen(p: &PenInfo? >> PenInfo):<!wrt> void = let
    val () = p.pointerInfo.pointerFlags := 0u
    val () = p.pointerInfo.ptPixelLocation.x := 0
    val () = p.pointerInfo.ptPixelLocation.y := 0
    val () = p.pointerInfo.dwTime := 0u
    val () = p.pointerInfo.historyCount := 0u
    val () = p.penFlags := 0u
    val () = p.penMask := 0u
in
    p.pressure := 0u
end

implement win_start(mio, logio, cio | l, id) = let
    val+ ~W32_LINK(r) = l
    var z: PenInfo
    val () = no_pen(z)
in
    W32_CONN(id, @{inst = r.inst, st = rec_new(), one = z, hist = arrayptr_make_elt<PenInfo>(i2sz(PEN_HIST), z)})
end

implement win_stop(logio, cio | c) = let
    val+ ~W32_CONN(id, r) = c
    val () = rec_free(r.st)
    val () = arrayptr_free(r.hist)
in
    @(W32_LINK(@{inst = r.inst}), id)
end
