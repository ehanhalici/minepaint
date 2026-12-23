// src/win_wl/wl_pure.dats
// SAF: Wayland durum makinesi (yuz: win_wl/wl_pure.sats): kurulus, tek mesajin adimi, soket tamponlari, olay kuyrugu, tekrar.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
staload "sys/nzfloat.sats"
staload "sys/screen_px.sats"
staload "sys/time_units.sats"
staload "window/input.sats"
staload "win/win_event_pure.sats"
staload "win/image_box.sats"
staload "win_wl/wire_pure.sats"
staload "win_wl/proto_pure.sats"
staload "win_wl/obj_pure.sats"
staload "win_wl/req_pure.sats"
staload "win_wl/keymap_pure.sats"
staload "win_wl/gpu_pure.sats"
staload "win_wl/wl_pure.sats"

// --- Kurulus ---
fn{a:t@ype} arr_new{n:pos | n <= 65536}(n: int(n), x: a):<!wrt> arrayptr(a, n) = arrayptr_make_elt<a>(i2sz(n), x)

fn zero_byte():<> Byte = uchar_of_byte(0)
fn no_size():<> Size = @{w = 0, h = 0}

fn no_btns():<> BtnsDown = @{l = BtnFree(), m = BtnFree(), r = BtnFree()}

fn no_ids():<> WlIds =
    @{
        registry = obj_null(IF_wl_registry()), sync = obj_null(IF_wl_callback()), compositor = obj_null(IF_wl_compositor()),
        shm = obj_null(IF_wl_shm()), wm_base = obj_null(IF_xdg_wm_base()), seat = obj_null(IF_wl_seat()),
        output = obj_null(IF_wl_output()), deco_mgr = obj_null(IF_zxdg_decoration_manager_v1()),
        viewporter = obj_null(IF_wp_viewporter()), frac_mgr = obj_null(IF_wp_fractional_scale_manager_v1()),
        tablet_mgr = obj_null(IF_zwp_tablet_manager_v2()), dmabuf = obj_null(IF_zwp_linux_dmabuf_v1()),
        feedback = obj_null(IF_zwp_linux_dmabuf_feedback_v1()), pointer = obj_null(IF_wl_pointer()),
        keyboard = obj_null(IF_wl_keyboard()), tablet_seat = obj_null(IF_zwp_tablet_seat_v2()),
        surface = obj_null(IF_wl_surface()), xdg = obj_null(IF_xdg_surface()), toplevel = obj_null(IF_xdg_toplevel()),
        deco = obj_null(IF_zxdg_toplevel_decoration_v1()), viewport = obj_null(IF_wp_viewport()),
        frac = obj_null(IF_wp_fractional_scale_v1()), cursor = obj_null(IF_wl_surface()), tool_cursor = obj_null(IF_wl_surface()),
        cursor_vp = obj_null(IF_wp_viewport()), tool_cursor_vp = obj_null(IF_wp_viewport()), cursor_buf = obj_null(IF_wl_buffer())
    }

implement wl_rec_new() = let
    val objs = arr_new<ObjEnt>(OBJ_ALL, @{iface = IF_wl_callback(), life = ObjFree(), eraser = false, pressure = false})
    val () = objs[1] := @{iface = IF_wl_display(), life = ObjLive(), eraser = false, pressure = false}
    val keys = arr_new<KeyEnt>(KEY_ENTS, @{c0 = 0, c1 = 0})
    val () = keymap_us(keys)
in
    @{
        inb = arr_new<Byte>(IN_CAP, zero_byte()),
        rx = @(0, 0),
        outb = arr_new<Byte>(OUT_CAP, zero_byte()),
        olen = 0,
        objs = objs,
        globs = arr_new<Glob>(GLOB_N, @{name = 0u, ver = 0u}),
        q = arr_new<WlEv>(EVQ_CAP, plain_ev(WevOther())),
        qs = @(0, 0),
        cur = plain_ev(WevOther()),
        keys = keys,
        names = arr_new<Word>(KEY_CODES, 0u),
        bufs = arr_new<BufEnt>(BUF_N, @{obj = obj_null(IF_wl_buffer()), busy = false}),
        mods = arr_new<ModEnt>(MOD_N, @{ix = 0, hi = 0u, lo = 0u, use = false}),
        gpu = @{n = 0, dhi = 0u, dlo = 0u, known = false, tsize = 0u, done = false},
        ids = no_ids(),
        cfg = @{
            open = false, tw = 0, th = 0, pend = false, ser = 0u, nl = no_size(), np = no_size(), acked = false, cl = no_size(),
            cp = no_size()
        },
        ptr = @{x = 0, y = 0, serial = 0u, inside = false, time = 0u, axis = 0, a120 = 0, has120 = false, wheel = 0, down = no_btns()},
        kb = @{
            map_size = 0u, mods = 0, group = 0u, rate = 0, delay = 0, held = false, armed = false, key = 0u,
            hit = @{name = KeyOtherName(), ch = 0}, due = no_time()
        },
        pen = @{
            tool = 0u, x = 0, y = 0, ok = false, p = 0, moved = false, left = EdgeNone(), mid = EdgeNone(), right = EdgeNone(),
            down = no_btns()
        },
        q4 = 4,
        frac120 = 0u,
        outscale = 0,
        lost = false
    }
end

implement wl_rec_free(r) = let
    val () = arrayptr_free(r.inb)
    val () = arrayptr_free(r.outb)
    val () = arrayptr_free(r.objs)
    val () = arrayptr_free(r.globs)
    val () = arrayptr_free(r.q)
    val () = arrayptr_free(r.keys)
    val () = arrayptr_free(r.names)
    val () = arrayptr_free(r.mods)
in
    arrayptr_free(r.bufs)
end

// --- Adim ---
// Bos numaranin olayi (tabloda yeri olmayan sunucu nesnesi) boyuyla atlanir.
fn quiet{n,m:int}(n: int(n), m: int(m)):<> Prog(n, m) = @{n = n, m = m, act = WaNone()}

fn ent_at{i:nat | i < OBJ_ALL}(t: !ObjTab, i: int(i)):<> ObjEnt = t[i]

fn handle{n:qroom}{m:oroom}{s,z:nat | 8 <= z; s + z <= IN_CAP}(
    r: &WlRec, id: Word, s: int(s), z: int(z), opc: int, n: int(n), m: int(m)
):<!wrt> Prog(n, m) = let
    val i = obj_ix(id)
in
    if i >= 0 then let
        val e = ent_at(r.objs, i)
    in
        case+ e.life of
        | ObjFree() => quiet(n, m)
        | ObjLive() => wl_dispatch(r, e.iface, id, s, z, opc, n, m)
        | ObjZombie() => wl_zombie(e.iface, opc, n, m)
    end else
        quiet(n, m)
end

fn step_of(f: StepFate, a: WlAct):<> StepOut = @{fate = f, act = a}

// Birikmis tekerlegin bir adimi (basma + birakma); X11 her centikte ayni cifti yazar.
fn wheel_notch{n:nat | n + 2 <= EVQ_CAP}(r: &WlRec, n: int(n), b: MouseBtn):<!wrt> int(n + 2) = let
    val x = r.ptr.x
    val y = r.ptr.y
    val ms = r.ptr.time
    val n1 = ev_push(r.q, n, point_ev(WevButtonPress(), x, y, b, ms))
in
    ev_push(r.q, n1, point_ev(WevButtonRelease(), x, y, b, ms))
end

fn step_message{h,n:nat | h <= n; n + EV_ROOM <= EVQ_CAP}(r: &WlRec, h: int(h), n: int(n)):<!wrt> StepOut = let
    val @(s, e) = r.rx
    val m = r.olen
    val g = msg_head(r.inb, s, e)
in
    if g.st = 0 then step_of(StepIdle(), WaNone())
    else if g.st = 1 then step_of(StepBad(), WaNone())
    else if m + OUT_STEP <= OUT_CAP then let
        val p = handle(r, g.obj, s, g.size, g.opc, n, m)
        val () = r.rx := @(s + g.size, e)
        val () = r.qs := @(h, p.n)
        val () = r.olen := p.m
    in
        step_of(StepDone(), p.act)
    end else
        step_of(StepBlocked(), WaNone())
end

implement wl_step(r) = let
    val @(h, n) = r.qs
    val w = r.ptr.wheel
in
    if n + EV_ROOM <= EVQ_CAP then (
        if w >= 120 then let
            val () = r.ptr.wheel := w - 120
            val n1 = wheel_notch(r, n, BtnWheelDown())
            val () = r.qs := @(h, n1)
        in
            step_of(StepDone(), WaNone())
        end else if w <= ~120 then let
            val () = r.ptr.wheel := w + 120
            val n1 = wheel_notch(r, n, BtnWheelUp())
            val () = r.qs := @(h, n1)
        in
            step_of(StepDone(), WaNone())
        end else
            step_message(r, h, n)
    ) else
        step_of(StepBlocked(), WaNone())
end

// --- Soket tamponlari ---
implement wl_rx_start(r) = let
    val @(s, e) = r.rx
    val k = bytes_compact(r.inb, s, e)
    val () = r.rx := @(0, k)
in
    k
end

implement wl_rx_add(r, k) = let
    val @(s, e) = r.rx
in
    if e + k <= IN_CAP then r.rx := @(s, e + k) else ()
end

implement wl_tx_len(r) = r.olen

implement wl_tx_sent(r, k) = let
    val m = r.olen
in
    if k <= m then r.olen := out_compact(r.outb, k, m) else ()
end

implement wl_lose(r) = let
    val () = r.lost := true
    val () = r.olen := 0
in
    r.kb.held := false
end

// --- Kuyruk ---
implement wl_queued(r) = let
    val @(h, n) = r.qs
in
    if h < n then n - h
    else if r.lost then let
        val () = r.qs := @(0, ev_push(r.q, 0, close_ev()))
    in
        1
    end else let
        val () = r.qs := @(0, 0)
    in
        0
    end
end

implement wl_cur(r) = r.cur

implement wl_pop(r) = let
    val @(h, n) = r.qs
in
    if h < n then let
        val () = r.cur := ev_at(r.q, h)
    in
        if h + 1 < n then r.qs := @(h + 1, n) else r.qs := @(0, 0)
    end else
        r.cur := plain_ev(WevOther())
end

fn is_key_press(k: WinEvKind):<> bool =
    case+ k of
    | WevKeyPress() => true
    | WevConfigure() => false
    | WevClient() => false
    | WevKeyRelease() => false
    | WevPen() => false
    | WevButtonPress() => false
    | WevButtonRelease() => false
    | WevMotion() => false
    | WevOther() => false
    | WevOutOfRange() => false
    | WevFocusOut() => false
    | WevExpose() => false

implement wl_peek(r) = let
    val @(h, n) = r.qs
in
    if h < n then let
        val ev = ev_at(r.q, h)
        val i = ev.inp
    in
        @{present = true, is_press = is_key_press(i.kind), key = i.key, key_time = i.key_time}
    end else
        @{present = false, is_press = false, key = KeyOtherName(), key_time = 0UL}
end

// --- Otomatik tekrar ---
implement wl_repeating(r) = r.kb.held

fn after_ms(t: ClockSec, ms: natLte(10000)):<> ClockSec =
    @{clk = t.clk + dlit_div(g0int2float_int_double(ms), FL_1000())}

// Iki tekrar arasi (ms): 1000 / rate, rate 1..1000.
fn period_ms(rate: natLte(1000)):<> natLte(10000) =
    if rate > 0 then let
        val p = 1000 / rate
    in
        if (p >= 0) * (p <= 10000) then p else 10000
    end else
        10000

// Suresi gelen tek tekrar yazilir; geride kalinmissa (uzun kare) arayi bir periyot sonraya kurar, tekrar birikmez.
implement wl_repeat(r, now) = let
    val @(h, n) = r.qs
    val rate = r.kb.rate
in
    if r.kb.held * (rate > 0) then (
        if not(r.kb.armed) then let
            val () = r.kb.armed := true
        in
            r.kb.due := after_ms(now, r.kb.delay)
        end else if now.clk >= r.kb.due.clk then (
            if n < EVQ_CAP then let
                val n1 = ev_push(r.q, n, key_ev(WevKeyPress(), r.kb.hit, r.ptr.time))
                val () = r.qs := @(h, n1)
            in
                r.kb.due := after_ms(now, period_ms(rate))
            end else
                ()
        ) else
            ()
    ) else
        ()
end

implement pen_pressure(p) =
    if p >= 0 then let
        val @(_, v) = dbl_range_div(g0int2float_int_double(p), 65535.0)
    in
        double2float_round(v)
    end else
        input_get_default_pressure()
