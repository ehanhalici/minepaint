// src/win_win32/proc.dats
// Pencere islevi: programin TEK islev gostericisi (RegisterClassExW'ye verilir; cagiran Windows'tur). DURUMSUZDUR: genel degisken
// ve pencereye bagli isaretci yoktur. Karar proc_plan'dadir (win_win32/msg_pure.sats). Olay durumuna dokunmaz: durumu ilgilendiren
// iletiyi kendi kuyrugumuza haber olarak koyar, haber win_pending'de okunur.
//
// Kipli dongude (kullanici pencereyi boyutlandirirken) kuyrugu Windows'un dongusu bosaltir ve haberimiz geri buraya gelir: o zaman ayni
// numarali bir zamanlayici kurulur. Zamanlayici okununcaya kadar yinelenir, haber kaybolmaz.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/ret.sats"
staload "win_win32/hwnd.sats"
staload "win_win32/msg_pure.sats"
staload "win_win32/open_pure.sats"
staload "win_win32/w32_pure.sats"
staload "win_win32/win32.sats"

fn note_defer(cio: !CONN_IO | h: HwndTry, code: uint):<!exn,!ref,!wrt> void = let
    val () = drop_ullint(SetTimer(cio | h, g0uint2uint_uint_ullint(code), TICK_MIN, the_null_ptr))
in
end

fn note_send(cio: !CONN_IO | h: HwndTry, code: uint, w: ullint):<!exn,!ref,!wrt> void =
    if ret_zero(PostMessageW(cio | h, code, w, 0LL)) then note_defer(cio | h, code) else ()

fn note_post(cio: !CONN_IO | h: HwndTry, n: Note, w: ullint):<!exn,!ref,!wrt> void =
    case+ n of
    | NoteNone() => ()
    | NoteClose() => note_send(cio | h, note_code(n), w)
    | NoteBlur() => note_send(cio | h, note_code(n), w)
    | NoteExpose() => note_send(cio | h, note_code(n), w)
    | NotePenLost() => note_send(cio | h, note_code(n), w)

implement outer_size(cio | s, dpi) = let
    var r: Rect
    val () = r.left := 0
    val () = r.top := 0
    val () = r.right := s.w
    val () = r.bottom := s.h
    val ok = AdjustWindowRectExForDpi(cio | r, WINDOW_STYLE, 0, 0UL, dpi)
in
    @{w = span_or(ok, r.left, r.right, s.w), h = span_or(ok, r.top, r.bottom, s.h)}
end

// En kucuk istemci boyutu pencerenin kendi iki tamsayisindadir (acilista yazilir); pencere kurulurken henuz 0'dir ve Windows'un
// degeri kalir.
fn min_track(cio: !CONN_IO | h: HwndTry, mm: &MinMaxInfo):<!exn,!ref,!wrt> void = let
    val s = @{w = extent_or0(GetWindowLongW(cio | h, EXTRA_MIN_W)), h = extent_or0(GetWindowLongW(cio | h, EXTRA_MIN_H))}: Size
in
    if ret_nonzero(s.w) then let
        val o = outer_size(cio | s, GetDpiForWindow(cio | h))
        val () = mm.ptMinTrackSize.x := o.w
    in
        mm.ptMinTrackSize.y := o.h
    end else
        ()
end

// Pencere baska olcekli ekrana gecti: Windows'un onerdigi dikdortgen. Arayuz olcegi oturum boyunca degismez (X11 ile ayni karar);
// yeni istemci boyutunu win_pending okur.
fn follow_dpi(cio: !CONN_IO | h: HwndTry, r: &Rect):<!exn,!ref,!wrt> void = let
    val w = span_or(1, r.left, r.right, 0)
    val t = span_or(1, r.top, r.bottom, 0)
in
    if ret_nonzero(w) then let
        val () = drop_int(SetWindowPos(cio | h, the_null_ptr, r.left, r.top, w, t, POS_PLACE))
    in
    end else
        ()
end

fn pass_on{m:nat}{l:addr}(cio: !CONN_IO, lp: !LParamV(m, l) | h: HwndTry, m: uint(m), w: ullint, p: ptr(l)):<!exn,!ref,!wrt> llint = let
    var u: PtrWord
    val () = u.Alignment := 0ull
    val () = u.Buffer := p
in
    DefWindowProcW(cio, lp | h, m, w, u.Alignment)
end

implement w32_wndproc{m}{l}(cio, lp | h, m, w, p) = let
    val plan = proc_plan(m, @{wl = wparam_lo(w), wh = wparam_hi(w), ll = 0, lh = 0})
    val () = note_post(cio | h, plan.note, w)
in
    case+ plan.act of
    | ThenDefault() => pass_on(cio, lp | h, m, w, p)
    | ThenZero() => 0LL
    | ThenOne() => 1LL
    | ThenGesture() => GESTURES_OFF
    | ThenPaint() => let
            val () = drop_int(ValidateRect(cio | h, the_null_ptr))
        in
            0LL
        end
    | ThenDefer() => let
            val () = note_defer(cio | h, m)
        in
            0LL
        end
    | ThenMinMax() => let
            prval LpMinMax(pf) = lp
            val () = min_track(cio | h, !p)
            prval () = lp := LpMinMax(pf)
        in
            0LL
        end
    | ThenDpi() => let
            prval LpRect(pf) = lp
            val () = follow_dpi(cio | h, !p)
            prval () = lp := LpRect(pf)
        in
            0LL
        end
end
