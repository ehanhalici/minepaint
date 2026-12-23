// G23/G27: RAW_LIVE (XGetEventData'nin True kolundaki yetki) XFreeEventData ile tuketildikten sonra XI2 ham verisi
// okunamaz (xi2_axis.dats okuyuculari `!RAW_LIVE` ister).
// modul: win
// beklenen: \[raw\$[0-9]+\(-1\)\] is no longer available
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "win_x11/display_box.sats"
staload "win_x11/event.sats"
staload "win_x11/raw_box.sats"
staload "win_x11/x_io.sats"
staload "win_x11/xlib_copy.sats"

// xi2 okuyucularinin imzasi: ham veri yalniz !RAW_LIVE altinda kopyalanir.
fn read_raw{l:agz}(pf: !RAW_LIVE | data: ptr(l)): int = let
    var raw: XIRawEvent
    val cr = xcopy_raw_event(raw, data)
in
    case+ cr of
    | CopyOk() => raw.deviceid
    | CopyOdd() => 0
end

fn bad{ld:agz}{l:agz}(xio: !X_IO | dpy: !DisplayAt(ld), ev: &XEvent, data: ptr(l)): int = let
    val (pfo | ok) = XGetEventData(xio | dpy, ev.xcookie)
in
    if ok then let
        prval Some_v(raw) = pfo
        val () = XFreeEventData(xio, raw | dpy, ev.xcookie)
    in
        read_raw(raw | data)
    end else let
        prval None_v() = pfo
    in
        0
    end
end
