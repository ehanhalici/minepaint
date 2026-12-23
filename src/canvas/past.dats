// src/canvas/past.dats
// Geri al gecmisinin kutusu (past.sats): kurulus ve birakma.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "canvas/history_pure.sats"
staload "gfx/gfx.sats"
staload "canvas/past.sats"

implement past_new() = PAST(hist_new(), gfx_undo_new())

implement past_free(p) = let
    val+ ~PAST(h, u) = p
    val () = hist_free(h)
in
    gfx_undo_free(u)
end
