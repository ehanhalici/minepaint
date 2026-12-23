// src/win_win32/evq_pure.dats
// SAF: olay kuyrugunun dizi erisimi (yuz: win_win32/w32_pure.sats). Ayri birimdir: ispatlar kuyrugu bu iki islevin
// sozlesmesiyle kullanir (w32.evq).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "win_win32/w32_pure.sats"

implement w32_ev_push(q, n, ev) = let
    val () = q[n] := ev
in
    n + 1
end

implement w32_ev_at(q, i) = q[i]
