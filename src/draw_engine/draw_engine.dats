// src/draw_engine/draw_engine.dats
// Disa aktarilan firca API'si: tutamac tipte b < n (n fircali arenada yasayan firca), bu yuzden yeniden
// ayristirilmadan dogrudan brush.dats'in tipli (BIx) cekirdegine iletilir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"

staload "draw_engine/brush_internal.sats"
staload "draw_engine/brush_view.sats"
staload "draw_engine/setting_id.sats"

implement minepaint_brush_reset(b, ba) = brush_live_reset(b, ba)

implement minepaint_brush_new_stroke(b, ba) = ()

implement minepaint_brush_set_base_value(b, id, v, ba) = brush_live_set_base_value(b, id, v, ba)

implement minepaint_brush_get_base_value(b, id, ba) = brush_live_get_base_value(b, id, ba)

implement minepaint_brush_smoothed(b, ba) = brush_live_smoothed(b, ba)

implement minepaint_brush_apply_startup(b, ba) = brush_live_apply_startup(b, ba)

implement minepaint_brush_stroke_kind(b, dtime, ba) = brush_live_stroke_kind(b, dtime, ba)

implement minepaint_brush_restart(b, x, y, pressure, ba) = brush_live_restart(b, x, y, pressure, ba)

implement minepaint_brush_motion_begin(b, x, y, pressure, dtime, viewzoom, step, ba) =
    brush_live_motion_begin(b, x, y, pressure, dtime, viewzoom, step, ba)

implement minepaint_brush_motion_step(b, m, ba) = brush_live_motion_step(b, m, ba)

implement minepaint_brush_motion_finish(b, m, ba) = brush_live_motion_finish(b, m, ba)
