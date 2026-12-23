// src/win_wl/evq_pure.dats
// SAF: olay kuyrugunun dizi erisimi (yuz: win_wl/wl_pure.sats). Ayri birimdir: ispatlar kuyrugu bu iki islevin
// sozlesmesiyle kullanir (wl.evq).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
staload "win_wl/wl_pure.sats"

implement ev_push(q, n, ev) = let
    val () = q[n] := ev
in
    n + 1
end

implement ev_at(q, i) = q[i]
