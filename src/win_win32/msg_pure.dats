// src/win_win32/msg_pure.dats
// SAF: ileti siniflanmasi (yuz: win_win32/msg_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/airlock.hats"
staload "window/input.sats"
staload "win_win32/msg_pure.sats"

implement sign16(w) = if w >= 32768 then w - 65536 else w

implement has_flag(u, mask) = g0uint_land_uint(u, g1int2uint_int_uint(mask)) != 0u

implement has_bit(w, mask) = has_flag(g1int2uint_int_uint(w), mask)

// Ileti numarasi 16 bittir; buyugu hicbir adla eslesmez (~1).
typedef MsgNo = [n:int | ~1 <= n; n <= 65535] int(n)
fn msg_no(m0: uint):<> MsgNo = let
    val m = airlock_uint(m0)
in
    if m <= 65535u then uint2int_exact(m) else ~1
end

implement msg_kind(m0) = let
    val m = msg_no(m0)
in
    // En sik gelenler basta.
    if m = WM_MOUSEMOVE then MkMove()
    else if (m >= WM_POINTERUPDATE) * (m <= WM_POINTERUP) then MkPointer()
    else if m = WM_LBUTTONDOWN then MkPress()
    else if m = WM_RBUTTONDOWN then MkPress()
    else if m = WM_MBUTTONDOWN then MkPress()
    else if m = WM_XBUTTONDOWN then MkPress()
    else if m = WM_LBUTTONUP then MkRelease()
    else if m = WM_RBUTTONUP then MkRelease()
    else if m = WM_MBUTTONUP then MkRelease()
    else if m = WM_XBUTTONUP then MkRelease()
    else if m = WM_MOUSEWHEEL then MkWheel()
    else if m = WM_KEYDOWN then MkKeyDown()
    else if m = WM_KEYUP then MkKeyUp()
    else if m = WM_SYSKEYDOWN then MkSysKeyDown()
    else if m = WM_SYSKEYUP then MkSysKeyUp()
    else if m = WM_PAINT then MkPaint()
    else if m = WM_QUIT then MkQuit()
    else if m = WM_TIMER then MkNote()
    else if (m >= NOTE_CLOSE) * (m <= NOTE_LAST) then MkNote()
    else MkOther()
end

fn note_named(k: int):<> Note =
    if k = NOTE_CLOSE then NoteClose()
    else if k = NOTE_BLUR then NoteBlur()
    else if k = NOTE_EXPOSE then NoteExpose()
    else if k = NOTE_PEN_LOST then NotePenLost()
    else if k = NOTE_SAVE then NoteSave()
    else NoteNone()

implement note_is_timer(m) = msg_no(m) = WM_TIMER

implement note_of(m, w) =
    if note_is_timer(m) then (if w.wh = 0 then note_named(w.wl) else NoteNone()) else note_named(msg_no(m))

fn note_no(n: Note):<> [c:nat | c == 0 || (NOTE_CLOSE <= c && c <= NOTE_LAST)] int(c) =
    case+ n of
    | NoteNone() => 0
    | NoteClose() => NOTE_CLOSE
    | NoteBlur() => NOTE_BLUR
    | NoteExpose() => NOTE_EXPOSE
    | NotePenLost() => NOTE_PEN_LOST
    | NoteSave() => NOTE_SAVE

implement note_code(n) = g1int2uint_int_uint(note_no(n))

implement note_given(n) = note_no(n) > 0

fn note_is_save(n: Note):<> bool =
    case+ n of
    | NoteSave() => true
    | NoteNone() => false
    | NoteClose() => false
    | NoteBlur() => false
    | NoteExpose() => false
    | NotePenLost() => false

implement pump_left(k, m, w) = if note_is_save(note_of(m, w)) then 0 else k - 1

implement msg_button(m0) = let
    val m = msg_no(m0)
in
    if (m = WM_LBUTTONDOWN) + (m = WM_LBUTTONUP) then BtnLeft()
    else if (m = WM_RBUTTONDOWN) + (m = WM_RBUTTONUP) then BtnRight()
    else if (m = WM_MBUTTONDOWN) + (m = WM_MBUTTONUP) then BtnMiddle()
    else BtnNone()
end

// Alt ve F10 pencere menusunun ileti dongusune girerdi; pencerenin menusu yoktur, program donardi.
fn is_key_menu(w: Words):<> bool = (w.wl / 16) * 16 = SC_KEYMENU

fn plan_default(m: int, w: Words):<> @(Note, bool) =
    if m = WM_KILLFOCUS then @(NoteBlur(), true)
    else if m = WM_CLOSE then @(NoteClose(), false)
    // Oturum kapanabilir: DefWindowProcW izin verir (TRUE), ayarlar WM_ENDSESSION'dan once yazilir.
    else if m = WM_QUERYENDSESSION then @(NoteSave(), true)
    // Oturum kapaniyor (WPARAM dogru): kapatma istegiyle ayni yol.
    else if m = WM_ENDSESSION then (if w.wl > 0 then @(NoteClose(), true) else @(NoteNone(), true))
    else if m = WM_POINTERLEAVE then @(NotePenLost(), true)
    else if m = WM_POINTERCAPTURECHANGED then @(NotePenLost(), true)
    else if m = WM_SYSCOMMAND then @(NoteNone(), not(is_key_menu(w)))
    else @(NoteNone(), true)

implement proc_plan{m}(m0, w) =
    if m0 <= 65535u then let
        val m = uint2int_exact(m0)
    in
        if m = WM_GETMINMAXINFO then @{note = NoteNone(), act = ThenMinMax()}
        else if m = WM_DPICHANGED then @{note = NoteNone(), act = ThenDpi()}
        else if m = WM_ERASEBKGND then @{note = NoteNone(), act = ThenOne()}
        else if m = WM_PAINT then @{note = NoteExpose(), act = ThenPaint()}
        else if m = WM_TABLET_QUERYSYSTEMGESTURESTATUS then @{note = NoteNone(), act = ThenGesture()}
        else if (m >= NOTE_CLOSE) * (m <= NOTE_LAST) then @{note = NoteNone(), act = ThenDefer()}
        else let
            val @(n, pass) = plan_default(m, w)
        in
            if pass then @{note = n, act = ThenDefault()} else @{note = n, act = ThenZero()}
        end
    end else
        @{note = NoteNone(), act = ThenDefault()}

implement key_is_down(v) = g0int_isltz_sint(v)

implement is_pen_type(ret, kind) = (ret != 0) * (kind = 3UL)

implement atom_ok(a) = g0uint_isgtz_usint(a)

implement msg_is_ours(m, own) = own || (msg_no(m) = WM_QUIT)

implement drop_int(v) = ()
implement drop_lint(v) = ()
implement drop_llint(v) = ()
implement drop_ullint(v) = ()
implement drop_ptr(v) = ()
