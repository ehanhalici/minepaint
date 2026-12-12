// src/canvas/stroke_queue.dats
// Vurus kuyrugu GL KABUGU (M008; canvas/stroke_queue.sats): pencere/segment/alt adim hesabi saftir
// (canvas/stroke_pure.dats); burada yalniz alt adimlar sirayla fircaya verilir. Dugum arenasi, tutamac ve havuz
// yoktur (eski STROKE_CAP havuzunun tukenme / olu tutamac / bos-liste tasmasi duruslari tipte ortadan kalkti).
// ATS_DYNLOADFLAG tanimsiz: src/main.dats bu birimi #dynload eder (dynload simgesi uretilmeli).
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "gl/gl_io.sats"
staload "draw_engine/setting_id.sats"
staload "canvas/surface_target.sats"
staload "canvas/layer_box.sats"
staload "canvas/dab_pure.sats"
staload "canvas/view_pure.sats"
staload "canvas/stroke_pure.sats"
staload "canvas/history_pure.sats"
staload "canvas/stroke_queue.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/layer_view.sats"
staload "canvas/dab_driver.sats"

// Katmani henuz etkin olmayan hedefte (tgt.ready = false) motor cagrilmaz. Firca tutamaci tipte yasayan fircadir
// (b < nb): claim/stash yok, saf motorun dab'larini kabuk surucusu (canvas/dab_driver.dats) cizer.
fn send_stroke_to_engine{nb:int}(
    gio: !GL_IO | tgt: MpTarget,
    brush: BrushIx(nb),
    zoom: float,
    p: StrokePoint,
    dtime: double,
    ba: !BrushArena(nb),
    la: !LayerArena,
    hs: !Hist,
    hg: HistGl
):<!exn,!ref,!wrt> DabLimit =
    if tgt.ready then
        brush_stroke_draw(gio | brush, tgt, p.x, p.y, p.pressure, dtime, zoom, ba, la, hs, hg)
    else
        WithinLimit()

// Segmentin alt adimlari i = 1 .. steps (olcu steps + 1 - i); tavan sonuclari birlestirilir.
fun emit_steps{nb:int}{st:pos | st <= 100}{i:nat | i <= st + 1} .<st+1-i>. (
    gio: !GL_IO | tgt: MpTarget,
    brush: BrushIx(nb),
    zoom: float,
    seg: Segment,
    steps: int(st),
    i: int(i),
    acc: DabLimit,
    ba: !BrushArena(nb),
    la: !LayerArena,
    hs: !Hist,
    hg: HistGl
):<!exn,!ref,!wrt> DabLimit =
    if i <= steps then let
        val lim = send_stroke_to_engine(
            gio | tgt,
            brush,
            zoom,
            segment_point(seg, steps, i),
            seg.sub_dtime,
            ba,
            la,
            hs,
            hg
        )
    in
        emit_steps(gio | tgt, brush, zoom, seg, steps, i + 1, limit_join(acc, lim), ba, la, hs, hg)
    end else
        acc

fn emit_segment{nb:int}(
    gio: !GL_IO | tgt: MpTarget,
    brush: BrushIx(nb),
    zoom: float,
    seg: Segment,
    ba: !BrushArena(nb),
    la: !LayerArena,
    hs: !Hist,
    hg: HistGl
):<!exn,!ref,!wrt> DabLimit = let
    val steps = seg.steps
in
    emit_steps(gio | tgt, brush, zoom, seg, steps, 1, WithinLimit(), ba, la, hs, hg)
end

implement stroke_queue_teleport(gio | tgt, brush, x, y, ba, la, hs, hg) = let
    val saved_tracking = minepaint_brush_get_base_value(brush, SetSlowTracking(), ba)
    val () = minepaint_brush_set_base_value(brush, SetSlowTracking(), 0.0f, ba)
    val () = minepaint_brush_reset(brush, ba)
    val lim = brush_stroke_draw(gio | brush, tgt, x, y, 0.0f, 0.0, 1.0f, ba, la, hs, hg)
    val () = minepaint_brush_new_stroke(brush, ba)
    val () = minepaint_brush_set_base_value(brush, SetSlowTracking(), saved_tracking, ba)
in
    lim
end

implement stroke_queue_step(gio | tgt, brush, zoom, w, pt, ba, la, hs, hg) = let
    val @(ready, seg, w2) = stroke_window_push(w, pt)
in
    if ready then
        @(w2, emit_segment(gio | tgt, brush, zoom, seg, ba, la, hs, hg))
    else
        @(w2, WithinLimit())
end

// Hazir bayragi true ise segment fircaya verilir; degilse tavan asilmamistir.
fn emit_if{nb:int}(
    gio: !GL_IO | ready: bool,
    tgt: MpTarget,
    brush: BrushIx(nb),
    zoom: float,
    seg: Segment,
    ba: !BrushArena(nb),
    la: !LayerArena,
    hs: !Hist,
    hg: HistGl
):<!exn,!ref,!wrt> DabLimit =
    if ready then
        emit_segment(gio | tgt, brush, zoom, seg, ba, la, hs, hg)
    else
        WithinLimit()

implement stroke_queue_finish(gio | tgt, brush, zoom, w, inp, elapsed, ba, la, hs, hg) = let
    val @(r, seg_r, f, seg_f) = stroke_window_finish(w, inp, elapsed)
    val lim_r = emit_if(gio | r, tgt, brush, zoom, seg_r, ba, la, hs, hg)
    val lim_f = emit_if(gio | f, tgt, brush, zoom, seg_f, ba, la, hs, hg)
in
    limit_join(lim_r, lim_f)
end
