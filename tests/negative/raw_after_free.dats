// G23/G27: RAW_LIVE c_xi2_cookie_free_data ile tuketildikten sonra XI2 ham verisi okunamaz.
// modul: x11
// beklenen: \[raw\$[0-9]+\(-1\)\] is no longer available
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/buf.sats"
staload "x11/display_box.sats"
staload "x11/raw_box.sats"
staload "x11/x_io.sats"

// xi2.dats okuyucularinin imzasi: ham veri yalniz !RAW_LIVE altinda okunur.
fn read_raw(pf: !RAW_LIVE | r: MpRaw): bool = raw_is_null(r)

fn bad(xio: !X_IO | dpy: !Display, ev: !XEvBuf, r: MpRaw): int = let
    val (pfo | ok) = c_xi2_cookie_get_data(xio | dpy, ev)
in
    if ok then let
        prval Some_v(raw) = pfo
        val () = c_xi2_cookie_free_data(xio, raw | dpy, ev)
    in
        read_raw(raw | r)
    end else let
        prval None_v() = pfo
    in
        0
    end
end
