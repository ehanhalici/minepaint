// src/win_wl/handler_pure.dats
// SAF: Wayland olaylarinin islenmesi (yuz: win_wl/wl_pure.sats). Her arayuzun bir isleyicisi vardir; hepsi ayni bicimdedir:
// kuyruktaki olay sayisi n ve yazma tamponunun dolulugu m girer, yenileri doner (Prog: ikisi de tipte sinirlidir).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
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

fn prog{n,m:int}(n: int(n), m: int(m)):<> Prog(n, m) = @{n = n, m = m, act = WaNone()}

// [s, s + z) mesajinin k'inci baytindaki arguman. Okuma mesajin KENDI boyu icindedir (k + 4 <= z): isleyici, LEN_ denetimini
// yapmadan argumana erisemez (tip ister; mesajin disina bakilmadigi ayrica wl.on_* ispatlarinda).
fn arg{s,z,k:nat | k + 4 <= z; s + z <= IN_CAP}(r: &WlRec, s: int(s), z: int(z), k: int(k)):<> Word = wire_word(r.inb, s + k)
fn arg_int{s,z,k:nat | k + 4 <= z; s + z <= IN_CAP}(r: &WlRec, s: int(s), z: int(z), k: int(k)):<> Int32 =
    int_of_word(wire_word(r.inb, s + k))
fn arg_fixed{s,z,k:nat | k + 4 <= z; s + z <= IN_CAP}(r: &WlRec, s: int(s), z: int(z), k: int(k)):<> Fixed =
    @{f8 = int_of_word(wire_word(r.inb, s + k))}

// --- Isleyiciler ---
// Kuyrukta EV_ROOM, yazma tamponunda OUT_STEP yer; mesaj [s, s + z) okuma tamponunda.
fn prog_to{n,m,n2,m2:int | n <= n2; n2 <= n + EV_ROOM; m <= m2; m2 <= m + OUT_STEP}(
    n: int(n), m: int(m), n2: int(n2), m2: int(m2)
):<> Prog(n, m) = @{n = n2, m = m2, act = WaNone()}

fn with_act{n,m:int}(n: int(n), m: int(m), a: WlAct):<> Prog(n, m) = @{n = n, m = m, act = a}
fn bad{n,m:int}(n: int(n), m: int(m)):<> Prog(n, m) = with_act(n, m, WaBad())

fn on_display{n:qroom}{m:oroom}{s,z:nat | 8 <= z; s + z <= IN_CAP}(
    r: &WlRec, s: int(s), z: int(z), opc: int, n: int(n), m: int(m)
):<!wrt> Prog(n, m) =
    if opc = EV_wl_display_error then with_act(n, m, WaError())
    else if opc != EV_wl_display_delete_id then prog(n, m)
    else if z >= LEN_wl_display_delete_id then let
        val id = arg(r, s, z, AT_wl_display_delete_id_id)
        val () = obj_deleted(r.objs, id)
    in
        prog(n, m)
    end else
        bad(n, m)

// Duyurulan arayuz adinin yeri; kullanilmayan arayuz ~1. Olcu GLOB_N - i.
fun glob_ix{at,len,i:nat | at + len <= IN_CAP; i <= GLOB_N} .<GLOB_N - i>. (
    b: !Bytes(IN_CAP), at: int(at), len: int(len), i: int(i)
):<> [k:int | ~1 <= k; k < GLOB_N] int(k) =
    if i < GLOB_N then (if bytes_are(b, at, len, glob_name(i)) then i else glob_ix(b, at, len, i + 1)) else ~1

// Ilk duyuru gecerlidir (birden cok ekran ya da koltuk varsa ilki kullanilir).
fn glob_set{k:int | ~1 <= k; k < GLOB_N}(g: !arrayptr(Glob, GLOB_N), k: int(k), name: Word, ver: Word):<!wrt> void =
    if k >= 0 then let
        val old = g[k]
    in
        if old.ver = 0u then g[k] := @{name = name, ver = ver} else ()
    end else
        ()

fn on_registry{n:qroom}{m:oroom}{s,z:nat | 8 <= z; s + z <= IN_CAP}(
    r: &WlRec, s: int(s), z: int(z), opc: int, n: int(n), m: int(m)
):<!wrt> Prog(n, m) =
    if opc != EV_wl_registry_global then prog(n, m)
    else if z >= LEN_wl_registry_global then let
        val e = s + z
        val at = s + AT_wl_registry_global_interface
        val sp = arg_span(r.inb, at, e)
        val v = sp.next
    in
        if sp.ok then (
            if v + 4 <= e then let
                val k = glob_ix(r.inb, at + 4, sp.len, 0)
                val name = arg(r, s, z, AT_wl_registry_global_name)
                val ver = wire_word(r.inb, v)
                val () = glob_set(r.globs, k, name, ver)
            in
                prog(n, m)
            end else
                bad(n, m)
        ) else
            bad(n, m)
    end else
        bad(n, m)

// wl_callback.done: tek kullanimlik nesneyi sunucu yok eder.
fn on_callback{n:qroom}{m:oroom}(r: &WlRec, id: Word, opc: int, n: int(n), m: int(m)):<!wrt> Prog(n, m) = let
    val o = r.ids.sync
in
    if (opc = EV_wl_callback_done) * (o.id = id) then (
        if obj_some(o) then let
            val () = obj_retire(r.objs, o)
            val () = r.ids.sync := obj_null(IF_wl_callback())
        in
            prog(n, m)
        end else
            prog(n, m)
    ) else
        prog(n, m)
end

// wl_buffer.release: tampon yine yazilabilir. Olcu BUF_N - i.
fun buf_release{i:nat | i <= BUF_N} .<BUF_N - i>. (b: !arrayptr(BufEnt, BUF_N), id: Word, i: int(i)):<!wrt> void =
    if i < BUF_N then let
        val e = b[i]
        val o = e.obj
    in
        if o.id = id then b[i] := @{obj = o, busy = false} else buf_release(b, id, i + 1)
    end else
        ()

// Koltugun bildirdigi aygit: var ya da yok.
datatype DevState =
    | DevGone
    | DevHere

fn dev_here(d: DevState):<> bool =
    case+ d of
    | DevGone() => false
    | DevHere() => true

// --- Basili tuslar ---
fn no_btns():<> BtnsDown = @{l = BtnFree(), m = BtnFree(), r = BtnFree()}

fn btns_set(d: BtnsDown, b: MouseBtn, v: BtnState):<> BtnsDown =
    case+ b of
    | BtnLeft() => @{l = v, m = d.m, r = d.r}
    | BtnMiddle() => @{l = d.l, m = v, r = d.r}
    | BtnRight() => @{l = d.l, m = d.m, r = v}
    | BtnNone() => d
    | BtnWheelUp() => d
    | BtnWheelDown() => d

fn release_one{n:nat | n < EVQ_CAP}(q: !EvQ, n: int(n), s: BtnState, x: ScreenPos, y: ScreenPos, b: MouseBtn, ms: Word):<!wrt>
    [k:int | n <= k; k <= n + 1] int(k) =
    case+ s of
    | BtnFree() => n
    | BtnHeld() => ev_push(q, n, point_ev(WevButtonRelease(), x, y, b, ms))

// Kaybolan aygitin basili tuslari son konumda birakilir (en cok 3 olay).
fn release_all{n:nat | n + 3 <= EVQ_CAP}(q: !EvQ, n: int(n), d: BtnsDown, x: ScreenPos, y: ScreenPos, ms: Word):<!wrt>
    [k:int | n <= k; k <= n + 3] int(k) = let
    val n1 = release_one(q, n, d.l, x, y, BtnLeft(), ms)
    val n2 = release_one(q, n1, d.m, x, y, BtnMiddle(), ms)
in
    release_one(q, n2, d.r, x, y, BtnRight(), ms)
end

fn pointer_drop{n:nat | n + 3 <= EVQ_CAP}(r: &WlRec, n: int(n)):<!wrt> [k:int | n <= k; k <= n + 3] int(k) = let
    val k = release_all(r.q, n, r.ptr.down, r.ptr.x, r.ptr.y, r.ptr.time)
    val () = r.ptr.down := no_btns()
in
    k
end

// --- wl_seat ---
// Aygit ortaya cikinca istenir (12 bayt), gidince birakilir (8 bayt).
fn pointer_sync{m:nat | m + 12 <= OUT_CAP}(r: &WlRec, want: DevState, m: int(m)):<!wrt> [k:int | m <= k; k <= m + 12] int(k) = let
    val seat = r.ids.seat
    val old = r.ids.pointer
in
    if dev_here(want) then (
        if obj_some(old) then m
        else if obj_some(seat) then let
            val o = obj_new(r.objs, IF_wl_pointer())
        in
            if obj_some(o) then let
                val () = r.ids.pointer := o
            in
                wl_seat_get_pointer(r.outb, m, seat, o)
            end else
                m
        end else
            m
    ) else if obj_some(old) then let
        val () = obj_retire(r.objs, old)
        val () = r.ids.pointer := obj_null(IF_wl_pointer())
        val () = r.ptr.inside := false
    in
        wl_pointer_release(r.outb, m, old)
    end else
        m
end

fn keyboard_sync{m:nat | m + 12 <= OUT_CAP}(r: &WlRec, want: DevState, m: int(m)):<!wrt> [k:int | m <= k; k <= m + 12] int(k) = let
    val seat = r.ids.seat
    val old = r.ids.keyboard
in
    if dev_here(want) then (
        if obj_some(old) then m
        else if obj_some(seat) then let
            val o = obj_new(r.objs, IF_wl_keyboard())
        in
            if obj_some(o) then let
                val () = r.ids.keyboard := o
            in
                wl_seat_get_keyboard(r.outb, m, seat, o)
            end else
                m
        end else
            m
    ) else if obj_some(old) then let
        val () = obj_retire(r.objs, old)
        val () = r.ids.keyboard := obj_null(IF_wl_keyboard())
        val () = r.kb.held := false
    in
        wl_keyboard_release(r.outb, m, old)
    end else
        m
end

// Klavye `leave` gondermeden cikti: odak kaybiyla ayni (bosluk ve basili tuslar kalkmis sayilir).
fn keyboard_drop{n:nat | n < EVQ_CAP}(r: &WlRec, n: int(n)):<!wrt> [k:int | n <= k; k <= n + 1] int(k) =
    if obj_some(r.ids.keyboard) then ev_push(r.q, n, plain_ev(WevFocusOut())) else n

fn devices_drop{n:nat | n + 4 <= EVQ_CAP}(r: &WlRec, n: int(n), ptr: DevState, kb: DevState):<!wrt>
    [k:int | n <= k; k <= n + 4] int(k) = let
    val n1 = (case+ ptr of DevHere() => n | DevGone() => pointer_drop(r, n)): [k:int | n <= k; k <= n + 3] int(k)
in
    case+ kb of
    | DevHere() => n1
    | DevGone() => keyboard_drop(r, n1)
end

fn on_seat{n:qroom}{m:oroom}{s,z:nat | 8 <= z; s + z <= IN_CAP}(
    r: &WlRec, s: int(s), z: int(z), opc: int, n: int(n), m: int(m)
):<!wrt> Prog(n, m) =
    if opc != EV_wl_seat_capabilities then prog(n, m)
    else if z >= LEN_wl_seat_capabilities then let
        val c = arg(r, s, z, AT_wl_seat_capabilities_capabilities)
        val ptr = (if ((c / EN_wl_seat_capability_pointer) mod 2u) > 0u then DevHere() else DevGone()): DevState
        val kb = (if ((c / EN_wl_seat_capability_keyboard) mod 2u) > 0u then DevHere() else DevGone()): DevState
        val n1 = devices_drop(r, n, ptr, kb)
        val m1 = pointer_sync(r, ptr, m)
        val m2 = keyboard_sync(r, kb, m1)
    in
        prog_to(n, m, n1, m2)
    end else
        bad(n, m)

// --- wl_pointer ---
fn clamp_axis(v: Int32):<> [k:int | ~AXIS_MAX <= k; k <= AXIS_MAX] int(k) = bounded_clamp(v, ~AXIS_MAX, AXIS_MAX)

fn sum_axis{a,b:int | ~AXIS_MAX <= a; a <= AXIS_MAX; ~AXIS_MAX <= b; b <= AXIS_MAX}(
    a: int(a), b: int(b)
):<> [k:int | ~AXIS_MAX <= k; k <= AXIS_MAX] int(k) = bounded_clamp(a + b, ~AXIS_MAX, AXIS_MAX)

// Yeni konum: aralik disi deger konumu degistirmez ve olay WevOutOfRange olur (win_x11 decode_pos ile ayni politika).
fn move_event(p: &PtrRec, q: ScaleQ, wx: Fixed, wy: Fixed, ms: Word):<!wrt> WlEv = let
    val @(okx, x) = phys_pos(wx, q)
    val @(oky, y) = phys_pos(wy, q)
    val () = p.time := ms
in
    if okx * oky then let
        val () = p.x := x
        val () = p.y := y
    in
        point_ev(WevMotion(), x, y, BtnNone(), ms)
    end else
        plain_ev(WevOutOfRange())
end

fn on_pointer_enter{n:qroom}{m:oroom}{s,z:nat | LEN_wl_pointer_enter <= z; s + z <= IN_CAP}(
    r: &WlRec, s: int(s), z: int(z), n: int(n), m: int(m)
):<!wrt> Prog(n, m) = let
    val () = r.ptr.serial := arg(r, s, z, AT_wl_pointer_enter_serial)
    val () = r.ptr.inside := true
    val x = arg_fixed(r, s, z, ATF_wl_pointer_enter_surface_x)
    val y = arg_fixed(r, s, z, ATF_wl_pointer_enter_surface_y)
    val ev = move_event(r.ptr, r.q4, x, y, r.ptr.time)
    val n1 = ev_push(r.q, n, ev)
    val m1 = set_cursor(r, m)
in
    prog_to(n, m, n1, m1)
end

// Sol, sag ve orta disindaki tuslar tuvale ve arayuze gitmez.
fn mouse_btn(code: Word):<> MouseBtn =
    if code = BTN_LEFT then BtnLeft()
    else if code = BTN_RIGHT then BtnRight()
    else if code = BTN_MIDDLE then BtnMiddle()
    else BtnNone()

// Basma: once basincsiz aygit ornegi (son kalemin basinci fare vurusuna gecmez), sonra tus.
fn on_pointer_button{n:qroom}{m:oroom}{s,z:nat | LEN_wl_pointer_button <= z; s + z <= IN_CAP}(
    r: &WlRec, s: int(s), z: int(z), n: int(n), m: int(m)
):<!wrt> Prog(n, m) = let
    val ms = arg(r, s, z, AT_wl_pointer_button_time)
    val b = mouse_btn(arg(r, s, z, AT_wl_pointer_button_button))
    val st = arg(r, s, z, AT_wl_pointer_button_state)
    val () = r.ptr.time := ms
in
    if st = EN_wl_pointer_button_state_pressed then let
        val () = r.ptr.down := btns_set(r.ptr.down, b, BtnHeld())
        val n1 = ev_push(r.q, n, pen_ev(TipNib(), ~1))
        val n2 = ev_push(r.q, n1, point_ev(WevButtonPress(), r.ptr.x, r.ptr.y, b, ms))
    in
        prog_to(n, m, n2, m)
    end else let
        val () = r.ptr.down := btns_set(r.ptr.down, b, BtnFree())
        val n1 = ev_push(r.q, n, point_ev(WevButtonRelease(), r.ptr.x, r.ptr.y, b, ms))
    in
        prog_to(n, m, n1, m)
    end
end

// Karedeki dikey kaydirma -> 1/120 adim. Cok cozunurluklu tekerlek (value120) ya da adimli tekerlek varsa o, yoksa surekli deger:
// 10 birim (24.8'de 2560) bir adimdir, yani v * 120 / 2560 = v * 3 / 64 (sifira dogru).
fn axis_120(v: [k:int | ~AXIS_MAX <= k; k <= AXIS_MAX] int(k)):<> [k:int | ~AXIS_MAX <= k; k <= AXIS_MAX] int(k) =
    if v >= 0 then (v * 3) / 64 else ~((~v * 3) / 64)

// Yon degisince birikim sifirdan baslar.
fn wheel_add{w,d:int | ~WHEEL_MAX <= w; w <= WHEEL_MAX; ~AXIS_MAX <= d; d <= AXIS_MAX}(
    w: int(w), d: int(d)
):<> [k:int | ~WHEEL_MAX <= k; k <= WHEEL_MAX] int(k) =
    if (d > 0) * (w < 0) then bounded_clamp(d, ~WHEEL_MAX, WHEEL_MAX)
    else if (d < 0) * (w > 0) then bounded_clamp(d, ~WHEEL_MAX, WHEEL_MAX)
    else bounded_clamp(w + d, ~WHEEL_MAX, WHEEL_MAX)

fn axis_frame(p: &PtrRec):<!wrt> void = let
    val d = (if p.has120 then p.a120 else axis_120(p.axis)): [k:int | ~AXIS_MAX <= k; k <= AXIS_MAX] int(k)
    val () = p.wheel := wheel_add(p.wheel, d)
    val () = p.axis := 0
    val () = p.a120 := 0
in
    p.has120 := false
end

fn add_120(r: &WlRec, axis: Word, a: Int32, unit: [u:int | u == 1 || u == 120] int(u)):<!wrt> void =
    if axis = EN_wl_pointer_axis_vertical_scroll then let
        val () = r.ptr.has120 := true
    in
        if unit = 1 then r.ptr.a120 := sum_axis(r.ptr.a120, clamp_axis(a))
        else r.ptr.a120 := sum_axis(r.ptr.a120, bounded_clamp(a, ~64, 64) * 120)
    end else
        ()

fn on_pointer{n:qroom}{m:oroom}{s,z:nat | 8 <= z; s + z <= IN_CAP}(
    r: &WlRec, s: int(s), z: int(z), opc: int, n: int(n), m: int(m)
):<!wrt> Prog(n, m) =
    if opc = EV_wl_pointer_enter then
        (if z >= LEN_wl_pointer_enter then on_pointer_enter(r, s, z, n, m) else bad(n, m))
    else if opc = EV_wl_pointer_leave then let
        val () = r.ptr.inside := false
    in
        prog_to(n, m, pointer_drop(r, n), m)
    end else if opc = EV_wl_pointer_motion then (
        if z >= LEN_wl_pointer_motion then let
            val ms = arg(r, s, z, AT_wl_pointer_motion_time)
            val x = arg_fixed(r, s, z, ATF_wl_pointer_motion_surface_x)
            val y = arg_fixed(r, s, z, ATF_wl_pointer_motion_surface_y)
            val ev = move_event(r.ptr, r.q4, x, y, ms)
            val n1 = ev_push(r.q, n, ev)
        in
            prog_to(n, m, n1, m)
        end else
            bad(n, m)
    ) else if opc = EV_wl_pointer_button then
        (if z >= LEN_wl_pointer_button then on_pointer_button(r, s, z, n, m) else bad(n, m))
    else if opc = EV_wl_pointer_axis then (
        if z >= LEN_wl_pointer_axis then let
            val () = r.ptr.time := arg(r, s, z, AT_wl_pointer_axis_time)
            val axis = arg(r, s, z, AT_wl_pointer_axis_axis)
            val v = arg_fixed(r, s, z, ATF_wl_pointer_axis_value)
            val () = if axis = EN_wl_pointer_axis_vertical_scroll then r.ptr.axis := sum_axis(r.ptr.axis, clamp_axis(v.f8)) else ()
        in
            prog(n, m)
        end else
            bad(n, m)
    ) else if opc = EV_wl_pointer_axis_discrete then (
        if z >= LEN_wl_pointer_axis_discrete then let
            val axis = arg(r, s, z, AT_wl_pointer_axis_discrete_axis)
            val a = arg_int(r, s, z, ATI_wl_pointer_axis_discrete_discrete)
            val () = add_120(r, axis, a, 120)
        in
            prog(n, m)
        end else
            bad(n, m)
    ) else if opc = EV_wl_pointer_axis_value120 then (
        if z >= LEN_wl_pointer_axis_value120 then let
            val axis = arg(r, s, z, AT_wl_pointer_axis_value120_axis)
            val a = arg_int(r, s, z, ATI_wl_pointer_axis_value120_value120)
            val () = add_120(r, axis, a, 1)
        in
            prog(n, m)
        end else
            bad(n, m)
    ) else if opc = EV_wl_pointer_frame then let
        val () = axis_frame(r.ptr)
    in
        prog(n, m)
    end else
        prog(n, m)

// --- wl_keyboard ---
// Shift (bit 0) ve Control (bit 2): basili, kilitli ya da tek seferlik (yapiskan tuslar).
fn mods_of(a: Word, b: Word, c: Word):<> natLte(5) = let
    val shift = ((a mod 2u) > 0u) || ((b mod 2u) > 0u) || ((c mod 2u) > 0u)
    val ctrl = (((a / 4u) mod 2u) > 0u) || (((b / 4u) mod 2u) > 0u) || (((c / 4u) mod 2u) > 0u)
in
    if ctrl then (if shift then 5 else 4) else (if shift then 1 else 0)
end

fn ms_arg{hi:pos | hi <= 2147483647}(v: Int32, hi: int(hi)):<> natLte(hi) = bounded_clamp(v, 0, hi)

// Tekrarlanan tuslar: yazilan karakter ve geri al/yinele. Bosluk (kaydirma) ve Escape basili tutulunca tekrarlanmaz.
fn repeats(h: KeyHit):<> bool =
    case+ h.name of
    | KeyUndo() => true
    | KeyRedo() => true
    | KeyEscape() => false
    | KeySpace() => false
    | KeyOtherName() => h.ch > 0

fn on_key{n:qroom}{m:oroom}{s,z:nat | LEN_wl_keyboard_key <= z; s + z <= IN_CAP}(
    r: &WlRec, s: int(s), z: int(z), n: int(n), m: int(m)
):<!wrt> Prog(n, m) = let
    val ms = arg(r, s, z, AT_wl_keyboard_key_time)
    val key = arg(r, s, z, AT_wl_keyboard_key_key)
    val st = arg(r, s, z, AT_wl_keyboard_key_state)
    val h = key_hit(r.keys, key, r.kb.mods, r.kb.group)
in
    if st = EN_wl_keyboard_key_state_pressed then let
        val () = r.kb.key := key
        val () = r.kb.hit := h
        val () = r.kb.held := repeats(h)
        val () = r.kb.armed := false
        val n1 = ev_push(r.q, n, key_ev(WevKeyPress(), h, ms))
    in
        prog_to(n, m, n1, m)
    end else if st = EN_wl_keyboard_key_state_released then let
        val () = if r.kb.key = key then r.kb.held := false else ()
        val n1 = ev_push(r.q, n, key_ev(WevKeyRelease(), h, ms))
    in
        prog_to(n, m, n1, m)
    end else
        prog(n, m)
end

fn on_keyboard{n:qroom}{m:oroom}{s,z:nat | 8 <= z; s + z <= IN_CAP}(
    r: &WlRec, s: int(s), z: int(z), opc: int, n: int(n), m: int(m)
):<!wrt> Prog(n, m) =
    if opc = EV_wl_keyboard_keymap then (
        if z >= LEN_wl_keyboard_keymap then let
            val fmt = arg(r, s, z, AT_wl_keyboard_keymap_format)
            val size = arg(r, s, z, AT_wl_keyboard_keymap_size)
            val () = if fmt = EN_wl_keyboard_keymap_format_xkb_v1 then r.kb.map_size := size else r.kb.map_size := 0u
        in
            with_act(n, m, WaKeymap())
        end else
            bad(n, m)
    ) else if opc = EV_wl_keyboard_leave then let
        val () = r.kb.held := false
        val n1 = ev_push(r.q, n, plain_ev(WevFocusOut()))
    in
        prog_to(n, m, n1, m)
    end else if opc = EV_wl_keyboard_key then
        (if z >= LEN_wl_keyboard_key then on_key(r, s, z, n, m) else bad(n, m))
    else if opc = EV_wl_keyboard_modifiers then (
        if z >= LEN_wl_keyboard_modifiers then let
            val a = arg(r, s, z, AT_wl_keyboard_modifiers_mods_depressed)
            val b = arg(r, s, z, AT_wl_keyboard_modifiers_mods_latched)
            val c = arg(r, s, z, AT_wl_keyboard_modifiers_mods_locked)
            val () = r.kb.mods := mods_of(a, b, c)
            val () = r.kb.group := arg(r, s, z, AT_wl_keyboard_modifiers_group)
        in
            prog(n, m)
        end else
            bad(n, m)
    ) else if opc = EV_wl_keyboard_repeat_info then (
        if z >= LEN_wl_keyboard_repeat_info then let
            val () = r.kb.rate := ms_arg(arg_int(r, s, z, ATI_wl_keyboard_repeat_info_rate), 1000)
            val () = r.kb.delay := ms_arg(arg_int(r, s, z, ATI_wl_keyboard_repeat_info_delay), 10000)
        in
            prog(n, m)
        end else
            bad(n, m)
    ) else
        prog(n, m)

// --- xdg-shell ---
// Dis veri boyu: [1, SCREEN_PX_MAX] disi 0 (boyutu program secer).
fn dim_of(v: Int32):<> ScreenExtent = if (v >= 0) * (v <= SCREEN_PX_MAX) then v else 0

fn on_xdg_surface{n:qroom}{m:oroom}{s,z:nat | 8 <= z; s + z <= IN_CAP}(
    r: &WlRec, s: int(s), z: int(z), opc: int, n: int(n), m: int(m)
):<!wrt> Prog(n, m) =
    if opc != EV_xdg_surface_configure then prog(n, m)
    else if z >= LEN_xdg_surface_configure then let
        val () = r.cfg.ser := arg(r, s, z, AT_xdg_surface_configure_serial)
        val () = r.cfg.pend := true
        val () = cfg_sizes(r.cfg, r.q4)
    in
        // Acilis bitmeden (olcek belli degilken) boyut olayi yazilmaz: wl_open_done yazar.
        if r.cfg.open then prog_to(n, m, ev_push(r.q, n, size_ev(r.cfg.np)), m) else prog(n, m)
    end else
        bad(n, m)

fn on_toplevel{n:qroom}{m:oroom}{s,z:nat | 8 <= z; s + z <= IN_CAP}(
    r: &WlRec, s: int(s), z: int(z), opc: int, n: int(n), m: int(m)
):<!wrt> Prog(n, m) =
    if opc = EV_xdg_toplevel_configure then (
        if z >= LEN_xdg_toplevel_configure then let
            val () = r.cfg.tw := dim_of(arg_int(r, s, z, ATI_xdg_toplevel_configure_width))
            val () = r.cfg.th := dim_of(arg_int(r, s, z, ATI_xdg_toplevel_configure_height))
        in
            prog(n, m)
        end else
            bad(n, m)
    ) else if opc = EV_xdg_toplevel_close then
        prog_to(n, m, ev_push(r.q, n, close_ev()), m)
    else
        prog(n, m)

fn on_wm_base{n:qroom}{m:oroom}{s,z:nat | 8 <= z; s + z <= IN_CAP}(
    r: &WlRec, s: int(s), z: int(z), opc: int, n: int(n), m: int(m)
):<!wrt> Prog(n, m) = let
    val o = r.ids.wm_base
in
    if opc != EV_xdg_wm_base_ping then prog(n, m)
    else if z >= LEN_xdg_wm_base_ping then (
        if obj_some(o) then let
            val ser = arg(r, s, z, AT_xdg_wm_base_ping_serial)
        in
            prog_to(n, m, n, xdg_wm_base_pong(r.outb, m, o, ser))
        end else
            prog(n, m)
    ) else
        bad(n, m)
end

fn on_deco{n:qroom}{m:oroom}{s,z:nat | 8 <= z; s + z <= IN_CAP}(
    r: &WlRec, s: int(s), z: int(z), opc: int, n: int(n), m: int(m)
):<!wrt> Prog(n, m) =
    if opc != EV_zxdg_toplevel_decoration_v1_configure then prog(n, m)
    else if z >= LEN_zxdg_toplevel_decoration_v1_configure then let
        val mode = arg(r, s, z, AT_zxdg_toplevel_decoration_v1_configure_mode)
    in
        if mode = EN_zxdg_toplevel_decoration_v1_mode_server_side then prog(n, m) else with_act(n, m, WaBareWindow())
    end else
        bad(n, m)

fn on_frac{n:qroom}{m:oroom}{s,z:nat | 8 <= z; s + z <= IN_CAP}(
    r: &WlRec, s: int(s), z: int(z), opc: int, n: int(n), m: int(m)
):<!wrt> Prog(n, m) =
    if opc != EV_wp_fractional_scale_v1_preferred_scale then prog(n, m)
    else if z >= LEN_wp_fractional_scale_v1_preferred_scale then let
        val () = r.frac120 := arg(r, s, z, AT_wp_fractional_scale_v1_preferred_scale_scale)
    in
        prog(n, m)
    end else
        bad(n, m)

fn on_output{n:qroom}{m:oroom}{s,z:nat | 8 <= z; s + z <= IN_CAP}(
    r: &WlRec, s: int(s), z: int(z), opc: int, n: int(n), m: int(m)
):<!wrt> Prog(n, m) =
    if opc != EV_wl_output_scale then prog(n, m)
    else if z >= LEN_wl_output_scale then let
        val () = r.outscale := arg_int(r, s, z, ATI_wl_output_scale_factor)
    in
        prog(n, m)
    end else
        bad(n, m)

// --- tablet-v2 ---
// Sunucunun actigi aygit nesneleri kaydedilir; tabloda yeri olmayanin olaylari boylariyla atlanir.
fn device_added{k:int}{n:qroom}{m:oroom}(r: &WlRec, id: Word, f: Iface(k), n: int(n), m: int(m)):<!wrt> Prog(n, m) = let
    val () = obj_server_new(r.objs, id, f)
in
    prog(n, m)
end

fn on_tablet_seat{n:qroom}{m:oroom}{s,z:nat | 8 <= z; s + z <= IN_CAP}(
    r: &WlRec, s: int(s), z: int(z), opc: int, n: int(n), m: int(m)
):<!wrt> Prog(n, m) =
    if opc = EV_zwp_tablet_seat_v2_tool_added then (
        if z >= LEN_zwp_tablet_seat_v2_tool_added then let
            val id = arg(r, s, z, AT_zwp_tablet_seat_v2_tool_added_id)
        in
            device_added(r, id, IF_zwp_tablet_tool_v2(), n, m)
        end else
            bad(n, m)
    ) else if opc = EV_zwp_tablet_seat_v2_tablet_added then (
        if z >= LEN_zwp_tablet_seat_v2_tablet_added then let
            val id = arg(r, s, z, AT_zwp_tablet_seat_v2_tablet_added_id)
        in
            device_added(r, id, IF_zwp_tablet_v2(), n, m)
        end else
            bad(n, m)
    ) else if opc = EV_zwp_tablet_seat_v2_pad_added then (
        if z >= LEN_zwp_tablet_seat_v2_pad_added then let
            val id = arg(r, s, z, AT_zwp_tablet_seat_v2_pad_added_id)
        in
            device_added(r, id, IF_zwp_tablet_pad_v2(), n, m)
        end else
            bad(n, m)
    ) else
        prog(n, m)

fn on_tablet{n:qroom}{m:oroom}(r: &WlRec, o: ObjId(K_zwp_tablet_v2), opc: int, n: int(n), m: int(m)):<!wrt> Prog(n, m) =
    if opc = EV_zwp_tablet_v2_removed then let
        val () = obj_retire(r.objs, o)
    in
        prog_to(n, m, n, zwp_tablet_v2_destroy(r.outb, m, o))
    end else
        prog(n, m)

fn on_pad{n:qroom}{m:oroom}(r: &WlRec, o: ObjId(K_zwp_tablet_pad_v2), opc: int, n: int(n), m: int(m)):<!wrt> Prog(n, m) =
    if opc = EV_zwp_tablet_pad_v2_removed then let
        val () = obj_retire(r.objs, o)
    in
        prog_to(n, m, n, zwp_tablet_pad_v2_destroy(r.outb, m, o))
    end else
        prog(n, m)

// Kare icinde degisen tus -> en cok bir olay.
fn push_edge{n:nat | n < EVQ_CAP}(q: !EvQ, n: int(n), e: BtnEdge, x: ScreenPos, y: ScreenPos, b: MouseBtn, ms: Word):<!wrt>
    [k:int | n <= k; k <= n + 1] int(k) =
    case+ e of
    | EdgeNone() => n
    | EdgeDown() => ev_push(q, n, point_ev(WevButtonPress(), x, y, b, ms))
    | EdgeUp() => ev_push(q, n, point_ev(WevButtonRelease(), x, y, b, ms))

fn push_move{n:nat | n < EVQ_CAP}(q: !EvQ, n: int(n), p: &PenRec, ms: Word):<!wrt> [k:int | n <= k; k <= n + 1] int(k) =
    if p.moved then (
        if p.ok then ev_push(q, n, point_ev(WevMotion(), p.x, p.y, BtnNone(), ms)) else ev_push(q, n, plain_ev(WevOutOfRange()))
    ) else
        n

// Aracin basinci: basinc ekseni yoksa ~1 (varsayilan basinc).
fn tool_sample(t: !ObjTab, tool: Word, p: natLte(P_MAX)):<> WlEv = let
    val i = obj_ix(tool)
in
    if i >= 0 then let
        val e = t[i]
        val tip = (if e.eraser then TipEraser() else TipNib()): StylusTip
    in
        if e.pressure then pen_ev(tip, p) else pen_ev(tip, ~1)
    end else
        pen_ev(TipNib(), ~1)
end

fn edge_down(e: BtnEdge, was: BtnState):<> BtnState =
    case+ e of
    | EdgeNone() => was
    | EdgeDown() => BtnHeld()
    | EdgeUp() => BtnFree()

// Kare: kalem ornegi, hareket, tuslar (en cok 5 olay). Ornek her zaman once: hareket ve basma kendi basincini gorur.
fn pen_flush{n:nat | n + 5 <= EVQ_CAP}(r: &WlRec, n: int(n), ms: Word):<!wrt> [k:int | n <= k; k <= n + 5] int(k) = let
    val ev = tool_sample(r.objs, r.pen.tool, r.pen.p)
    val n1 = ev_push(r.q, n, ev)
    val n2 = push_move(r.q, n1, r.pen, ms)
    val x = r.pen.x
    val y = r.pen.y
    val n3 = push_edge(r.q, n2, r.pen.left, x, y, BtnLeft(), ms)
    val n4 = push_edge(r.q, n3, r.pen.mid, x, y, BtnMiddle(), ms)
    val n5 = push_edge(r.q, n4, r.pen.right, x, y, BtnRight(), ms)
    val d = r.pen.down
    val () = r.pen.down := @{l = edge_down(r.pen.left, d.l), m = edge_down(r.pen.mid, d.m), r = edge_down(r.pen.right, d.r)}
    val () = r.pen.moved := false
    val () = r.pen.left := EdgeNone()
    val () = r.pen.mid := EdgeNone()
    val () = r.pen.right := EdgeNone()
    val () = r.ptr.time := ms
in
    n5
end

fn edge_free(e: BtnEdge):<> bool =
    case+ e of
    | EdgeNone() => true
    | EdgeDown() => false
    | EdgeUp() => false

// Hangi tusun degistigi: uc, govde dugmeleri BTN_STYLUS orta, BTN_STYLUS2 sag (Xwayland ile ayni esleme).
datatype PenBtn =
    | PenTip
    | PenMid
    | PenRight
    | PenNoBtn

fn pen_btn(code: Word):<> PenBtn = if code = BTN_STYLUS then PenMid() else if code = BTN_STYLUS2 then PenRight() else PenNoBtn()

fn pen_edge_free(p: &PenRec, b: PenBtn):<> bool =
    case+ b of
    | PenTip() => edge_free(p.left)
    | PenMid() => edge_free(p.mid)
    | PenRight() => edge_free(p.right)
    | PenNoBtn() => true

fn pen_edge_set(p: &PenRec, b: PenBtn, e: BtnEdge):<!wrt> void =
    case+ b of
    | PenTip() => p.left := e
    | PenMid() => p.mid := e
    | PenRight() => p.right := e
    | PenNoBtn() => ()

// Ayni karede ikinci degisiklik: birikenler once yazilir, hicbir basma/birakma dusmez.
fn pen_button{n:qroom}{m:oroom}(r: &WlRec, b: PenBtn, e: BtnEdge, n: int(n), m: int(m)):<!wrt> Prog(n, m) =
    if pen_edge_free(r.pen, b) then let
        val () = pen_edge_set(r.pen, b, e)
    in
        prog(n, m)
    end else let
        val n1 = pen_flush(r, n, r.ptr.time)
        val () = pen_edge_set(r.pen, b, e)
    in
        prog_to(n, m, n1, m)
    end

fn tool_flag(t: !ObjTab, id: Word, eraser: bool, pressure: bool):<!wrt> void = let
    val i = obj_ix(id)
in
    if i >= 0 then let
        val e = t[i]
    in
        t[i] := @{iface = e.iface, life = e.life, eraser = eraser || e.eraser, pressure = pressure || e.pressure}
    end else
        ()
end

fn tool_cursor{m:nat | m + 24 <= OUT_CAP}(r: &WlRec, o: ObjId(K_zwp_tablet_tool_v2), ser: Word, m: int(m)):<!wrt>
    [k:int | m <= k; k <= m + 24] int(k) = let
    val cur = r.ids.tool_cursor
in
    if obj_some(cur) then zwp_tablet_tool_v2_set_cursor(r.outb, m, o, ser, cur, CURSOR_HOT, CURSOR_HOT) else m
end

// Kalem uzaklasti ya da arac yok oldu: birikmis tus degisiklikleri yazilir, hala basili kalanlar birakilir.
fn pen_drop{n:qroom}(r: &WlRec, n: int(n)):<!wrt> [k:int | n <= k; k <= n + EV_ROOM] int(k) = let
    val quiet = edge_free(r.pen.left) * edge_free(r.pen.mid) * edge_free(r.pen.right)
    val n1 = (if quiet then n else pen_flush(r, n, r.ptr.time)): [k:int | n <= k; k <= n + 5] int(k)
    val n2 = release_all(r.q, n1, r.pen.down, r.pen.x, r.pen.y, r.ptr.time)
    val () = r.pen.down := no_btns()
    val () = r.pen.tool := 0u
    val () = r.pen.moved := false
    val () = r.pen.p := 0
in
    n2
end

fn on_tool{n:qroom}{m:oroom}{s,z:nat | 8 <= z; s + z <= IN_CAP}(
    r: &WlRec, o: ObjId(K_zwp_tablet_tool_v2), s: int(s), z: int(z), opc: int, n: int(n), m: int(m)
):<!wrt> Prog(n, m) =
    if opc = EV_zwp_tablet_tool_v2_motion then (
        if z >= LEN_zwp_tablet_tool_v2_motion then let
            val @(okx, x) = phys_pos(arg_fixed(r, s, z, ATF_zwp_tablet_tool_v2_motion_x), r.q4)
            val @(oky, y) = phys_pos(arg_fixed(r, s, z, ATF_zwp_tablet_tool_v2_motion_y), r.q4)
            val () = r.pen.moved := true
            val () = r.pen.ok := okx * oky
        in
            if okx * oky then let
                val () = r.pen.x := x
                val () = r.pen.y := y
            in
                prog(n, m)
            end else
                prog(n, m)
        end else
            bad(n, m)
    ) else if opc = EV_zwp_tablet_tool_v2_pressure then (
        if z >= LEN_zwp_tablet_tool_v2_pressure then let
            val p = arg(r, s, z, AT_zwp_tablet_tool_v2_pressure_pressure)
            val () = if p <= 65535u then r.pen.p := uint2int_exact(p) else r.pen.p := P_MAX
        in
            prog(n, m)
        end else
            bad(n, m)
    ) else if opc = EV_zwp_tablet_tool_v2_frame then (
        if z >= LEN_zwp_tablet_tool_v2_frame then let
            val ms = arg(r, s, z, AT_zwp_tablet_tool_v2_frame_time)
        in
            prog_to(n, m, pen_flush(r, n, ms), m)
        end else
            bad(n, m)
    ) else if opc = EV_zwp_tablet_tool_v2_down then
        pen_button(r, PenTip(), EdgeDown(), n, m)
    else if opc = EV_zwp_tablet_tool_v2_up then
        pen_button(r, PenTip(), EdgeUp(), n, m)
    else if opc = EV_zwp_tablet_tool_v2_button then (
        if z >= LEN_zwp_tablet_tool_v2_button then let
            val b = pen_btn(arg(r, s, z, AT_zwp_tablet_tool_v2_button_button))
            val st = arg(r, s, z, AT_zwp_tablet_tool_v2_button_state)
            val e = (if st = EN_zwp_tablet_tool_v2_button_state_pressed then EdgeDown() else EdgeUp()): BtnEdge
        in
            pen_button(r, b, e, n, m)
        end else
            bad(n, m)
    ) else if opc = EV_zwp_tablet_tool_v2_proximity_in then (
        if z >= LEN_zwp_tablet_tool_v2_proximity_in then let
            val ser = arg(r, s, z, AT_zwp_tablet_tool_v2_proximity_in_serial)
            val () = r.pen.tool := o.id
        in
            prog_to(n, m, n, tool_cursor(r, o, ser, m))
        end else
            bad(n, m)
    ) else if opc = EV_zwp_tablet_tool_v2_proximity_out then
        prog_to(n, m, pen_drop(r, n), m)
    else if opc = EV_zwp_tablet_tool_v2_type then (
        if z >= LEN_zwp_tablet_tool_v2_type then let
            val t = arg(r, s, z, AT_zwp_tablet_tool_v2_type_tool_type)
            val () = tool_flag(r.objs, o.id, t = EN_zwp_tablet_tool_v2_type_eraser, false)
        in
            prog(n, m)
        end else
            bad(n, m)
    ) else if opc = EV_zwp_tablet_tool_v2_capability then (
        if z >= LEN_zwp_tablet_tool_v2_capability then let
            val c = arg(r, s, z, AT_zwp_tablet_tool_v2_capability_capability)
            val () = tool_flag(r.objs, o.id, false, c = EN_zwp_tablet_tool_v2_capability_pressure)
        in
            prog(n, m)
        end else
            bad(n, m)
    ) else if opc = EV_zwp_tablet_tool_v2_removed then let
        val () = obj_retire(r.objs, o)
        val n1 = (if r.pen.tool = o.id then pen_drop(r, n) else n): [k:int | n <= k; k <= n + EV_ROOM] int(k)
    in
        prog_to(n, m, n1, zwp_tablet_tool_v2_destroy(r.outb, m, o))
    end else
        prog(n, m)

// --- Dagitim ---
// Canli nesnenin olayi arayuzunun isleyicisine gider (case+ her arayuzu kapsar).
// --- linux-dmabuf geri bildirimi ---
// dev_t: 8 baytlik dizi.
fn on_main_device{n:qroom}{m:oroom}{s,z:nat | LEN_zwp_linux_dmabuf_feedback_v1_main_device <= z; s + z <= IN_CAP}(
    r: &WlRec, s: int(s), z: int(z), n: int(n), m: int(m)
):<!wrt> Prog(n, m) = let
    val at = s + AT_zwp_linux_dmabuf_feedback_v1_main_device_device
    val sp = arg_span(r.inb, at, s + z)
in
    if sp.ok * (sp.len = 8) then let
        val () = r.gpu.dlo := wire_word(r.inb, at + 4)
        val () = r.gpu.dhi := wire_word(r.inb, at + 8)
        val () = r.gpu.known := true
    in
        prog(n, m)
    end else
        bad(n, m)
end

fn on_formats{n:qroom}{m:oroom}{s,z:nat | LEN_zwp_linux_dmabuf_feedback_v1_tranche_formats <= z; s + z <= IN_CAP}(
    r: &WlRec, s: int(s), z: int(z), n: int(n), m: int(m)
):<!wrt> Prog(n, m) = let
    val at = s + AT_zwp_linux_dmabuf_feedback_v1_tranche_formats_indices
    val sp = arg_span(r.inb, at, s + z)
in
    if sp.ok then let
        val () = gpu_mark(r.inb, at + 4, sp.len, r.mods, r.gpu.n)
    in
        prog(n, m)
    end else
        bad(n, m)
end

// Tek geri bildirim okunur: tamamlaninca nesne birakilir (sonraki tablolarin taniticisi wl_zombie'de kapatilir).
fn on_feedback{n:qroom}{m:oroom}{s,z:nat | 8 <= z; s + z <= IN_CAP}(
    r: &WlRec, s: int(s), z: int(z), opc: int, n: int(n), m: int(m)
):<!wrt> Prog(n, m) =
    if opc = EV_zwp_linux_dmabuf_feedback_v1_done then let
        val o = r.ids.feedback
        val () = r.gpu.done := true
    in
        if obj_some(o) then let
            val () = obj_retire(r.objs, o)
            val () = r.ids.feedback := obj_null(IF_zwp_linux_dmabuf_feedback_v1())
        in
            prog_to(n, m, n, zwp_linux_dmabuf_feedback_v1_destroy(r.outb, m, o))
        end else
            prog(n, m)
    end else if opc = EV_zwp_linux_dmabuf_feedback_v1_format_table then (
        if z >= LEN_zwp_linux_dmabuf_feedback_v1_format_table then let
            val () = r.gpu.tsize := arg(r, s, z, AT_zwp_linux_dmabuf_feedback_v1_format_table_size)
            val () = r.gpu.n := 0
        in
            with_act(n, m, WaFormatTable())
        end else
            bad(n, m)
    ) else if opc = EV_zwp_linux_dmabuf_feedback_v1_main_device then
        (if z >= LEN_zwp_linux_dmabuf_feedback_v1_main_device then on_main_device(r, s, z, n, m) else bad(n, m))
    else if opc = EV_zwp_linux_dmabuf_feedback_v1_tranche_formats then
        (if z >= LEN_zwp_linux_dmabuf_feedback_v1_tranche_formats then on_formats(r, s, z, n, m) else bad(n, m))
    else
        prog(n, m)

fn on_params{n,m:int}(opc: int, n: int(n), m: int(m)):<> Prog(n, m) =
    if opc = EV_zwp_linux_buffer_params_v1_failed then with_act(n, m, WaNoImport()) else prog(n, m)

implement wl_dispatch(r, f, id, s, z, opc, n, m) =
    case+ f of
    | IF_wl_display() => on_display(r, s, z, opc, n, m)
    | IF_wl_registry() => on_registry(r, s, z, opc, n, m)
    | IF_wl_callback() => on_callback(r, id, opc, n, m)
    | IF_wl_compositor() => prog(n, m)
    | IF_wl_shm() => prog(n, m)
    | IF_wl_shm_pool() => prog(n, m)
    | IF_wl_buffer() => let
            val () = if opc = EV_wl_buffer_release then buf_release(r.bufs, id, 0) else ()
        in
            prog(n, m)
        end
    | IF_wl_surface() => prog(n, m)
    | IF_wl_seat() => on_seat(r, s, z, opc, n, m)
    | IF_wl_pointer() => on_pointer(r, s, z, opc, n, m)
    | IF_wl_keyboard() => on_keyboard(r, s, z, opc, n, m)
    | IF_wl_output() => on_output(r, s, z, opc, n, m)
    | IF_xdg_wm_base() => on_wm_base(r, s, z, opc, n, m)
    | IF_xdg_surface() => on_xdg_surface(r, s, z, opc, n, m)
    | IF_xdg_toplevel() => on_toplevel(r, s, z, opc, n, m)
    | IF_zxdg_decoration_manager_v1() => prog(n, m)
    | IF_zxdg_toplevel_decoration_v1() => on_deco(r, s, z, opc, n, m)
    | IF_wp_viewporter() => prog(n, m)
    | IF_wp_viewport() => prog(n, m)
    | IF_wp_fractional_scale_manager_v1() => prog(n, m)
    | IF_wp_fractional_scale_v1() => on_frac(r, s, z, opc, n, m)
    | IF_zwp_tablet_manager_v2() => prog(n, m)
    | IF_zwp_tablet_seat_v2() => on_tablet_seat(r, s, z, opc, n, m)
    | IF_zwp_tablet_v2() => if id > 0u then on_tablet(r, @{iface = f, id = id}, opc, n, m) else prog(n, m)
    | IF_zwp_tablet_tool_v2() => if id > 0u then on_tool(r, @{iface = f, id = id}, s, z, opc, n, m) else prog(n, m)
    | IF_zwp_tablet_pad_v2() => if id > 0u then on_pad(r, @{iface = f, id = id}, opc, n, m) else prog(n, m)
    | IF_zwp_linux_dmabuf_v1() => prog(n, m)
    | IF_zwp_linux_buffer_params_v1() => on_params(opc, n, m)
    | IF_zwp_linux_dmabuf_feedback_v1() => on_feedback(r, s, z, opc, n, m)

// Yok edilmis nesnenin yoldaki olayi atlanir; yalniz tasidigi dosya taniticisi kapatilir (klavye haritasi, bicim tablosu) ve ekran
// karti tamponunun alinamadigi bildirilir (params hep hemen birakilir).
implement wl_zombie(f, opc, n, m) =
    case+ f of
    | IF_wl_keyboard() => if opc = EV_wl_keyboard_keymap then with_act(n, m, WaDropFd()) else prog(n, m)
    | IF_wl_display() => prog(n, m)
    | IF_wl_registry() => prog(n, m)
    | IF_wl_callback() => prog(n, m)
    | IF_wl_compositor() => prog(n, m)
    | IF_wl_shm() => prog(n, m)
    | IF_wl_shm_pool() => prog(n, m)
    | IF_wl_buffer() => prog(n, m)
    | IF_wl_surface() => prog(n, m)
    | IF_wl_seat() => prog(n, m)
    | IF_wl_pointer() => prog(n, m)
    | IF_wl_output() => prog(n, m)
    | IF_xdg_wm_base() => prog(n, m)
    | IF_xdg_surface() => prog(n, m)
    | IF_xdg_toplevel() => prog(n, m)
    | IF_zxdg_decoration_manager_v1() => prog(n, m)
    | IF_zxdg_toplevel_decoration_v1() => prog(n, m)
    | IF_wp_viewporter() => prog(n, m)
    | IF_wp_viewport() => prog(n, m)
    | IF_wp_fractional_scale_manager_v1() => prog(n, m)
    | IF_wp_fractional_scale_v1() => prog(n, m)
    | IF_zwp_tablet_manager_v2() => prog(n, m)
    | IF_zwp_tablet_seat_v2() => prog(n, m)
    | IF_zwp_tablet_v2() => prog(n, m)
    | IF_zwp_tablet_tool_v2() => prog(n, m)
    | IF_zwp_tablet_pad_v2() => prog(n, m)
    | IF_zwp_linux_dmabuf_v1() => prog(n, m)
    | IF_zwp_linux_buffer_params_v1() => on_params(opc, n, m)
    | IF_zwp_linux_dmabuf_feedback_v1() =>
        if opc = EV_zwp_linux_dmabuf_feedback_v1_format_table then with_act(n, m, WaDropFd()) else prog(n, m)
