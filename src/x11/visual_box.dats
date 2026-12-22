// src/x11/visual_box.dats
// Gorsel tutamacinin NULL siniflandirmasi (x11/visual_box.sats vis_opt).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "x11/visual_box.sats"
staload "x11/x_io.sats"

implement vis_opt(v) =
    if vis_isnot_null(v) then
        Some_vt(v)
    else if vis_drop_null(v) then
        None_vt()
    else
        None_vt()
