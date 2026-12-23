// src/canvas/stroke_queue.dats
// Vurus kuyrugu GL KABUGU (M008; canvas/stroke_queue.sats): pencere/segment/alt adim hesabi saftir
// (canvas/stroke_pure.dats); burada yalniz alt adimlar sirayla fircaya verilir. Dugum arenasi, tutamac ve havuz
// yoktur (eski STROKE_CAP havuzunun tukenme / olu tutamac / bos-liste tasmasi duruslari tipte ortadan kalkti).
// ATS_DYNLOADFLAG tanimsiz: src/main.dats bu birimi #dynload eder (dynload simgesi uretilmeli).
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "gfx/gfx.sats"
staload "sys/mem_io.sats"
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
    mio: !MEM_IO, gio: !GFX_IO | tgt: MpTarget,
    brush: BrushIx(nb),
    zoom: float,
    p: StrokePoint,
    dtime: double,
    step: StepTime,
    ba: !BrushArena(nb),
    la: !LayerArena,
    hs: !Hist,
    gfx: !Gfx
):<!exn,!ref,!wrt> DabLimit =
    if tgt.ready then
        brush_stroke_draw(mio, gio | brush, tgt, p.x, p.y, p.pressure, dtime, zoom, step, ba, la, hs, gfx)
    else
        WithinLimit()

// Segmentin alt adimlari i = 1 .. steps (olcu steps + 1 - i); tavan sonuclari birlestirilir.
fun emit_steps{nb:int}{st:pos | st <= 100}{i:nat | i <= st + 1} .<st+1-i>. (
    mio: !MEM_IO, gio: !GFX_IO | tgt: MpTarget,
    brush: BrushIx(nb),
    zoom: float,
    seg: Segment,
    step: StepTime,
    steps: int(st),
    i: int(i),
    acc: DabLimit,
    ba: !BrushArena(nb),
    la: !LayerArena,
    hs: !Hist,
    gfx: !Gfx
):<!exn,!ref,!wrt> DabLimit =
    if i <= steps then let
        val lim = send_stroke_to_engine(
            mio, gio | tgt,
            brush,
            zoom,
            segment_point(seg, steps, i),
            seg.sub_dtime,
            step,
            ba,
            la,
            hs,
            gfx
        )
    in
        emit_steps(mio, gio | tgt, brush, zoom, seg, step, steps, i + 1, limit_join(acc, lim), ba, la, hs, gfx)
    end else
        acc

fn emit_segment{nb:int}(
    mio: !MEM_IO, gio: !GFX_IO | tgt: MpTarget,
    brush: BrushIx(nb),
    zoom: float,
    seg: Segment,
    step: StepTime,
    ba: !BrushArena(nb),
    la: !LayerArena,
    hs: !Hist,
    gfx: !Gfx
):<!exn,!ref,!wrt> DabLimit = let
    val steps = seg.steps
in
    emit_steps(mio, gio | tgt, brush, zoom, seg, step, steps, 1, WithinLimit(), ba, la, hs, gfx)
end

// Bekleyen reset ornegi yeniden baslatmaya gonderir (brush_stroke_draw StrokeRestart: konum dogrudan oturur, yumusatma
// okunmaz). E15: eskiden slow_tracking ayari burada gecici 0 yapilip geri yaziliyordu; etkisizdi (yeniden baslatma onu
// okumaz) ama set_base_value ayarin hesaplanmis degerini taban degerle eziyordu (dinamikler bir adim kayboluyordu).
implement stroke_queue_teleport(mio, gio | tgt, brush, x, y, ba, la, hs, gfx) = let
    val () = minepaint_brush_reset(brush, ba)
    val lim = brush_stroke_draw(mio, gio | brush, tgt, x, y, 0.0f, 0.0, 1.0f, StepReal(), ba, la, hs, gfx)
    val () = minepaint_brush_new_stroke(brush, ba)
in
    lim
end

implement stroke_queue_push(mio, gio | tgt, brush, zoom, w, pt, step, ba, la, hs, gfx) = let
    val @(ready, seg, w2) = stroke_window_push(w, pt)
in
    if ready then
        @(w2, emit_segment(mio, gio | tgt, brush, zoom, seg, step, ba, la, hs, gfx))
    else
        @(w2, WithinLimit())
end

implement stroke_queue_finish(mio, gio | tgt, brush, zoom, w, inp, elapsed, ba, la, hs, gfx) = let
    val @(r, seg_r, f, seg_f) = stroke_window_finish(w, inp, elapsed)
    val lim_r = if r then emit_segment(mio, gio | tgt, brush, zoom, seg_r, StepReal(), ba, la, hs, gfx) else WithinLimit()
    val lim_f = if f then emit_segment(mio, gio | tgt, brush, zoom, seg_f, StepReal(), ba, la, hs, gfx) else WithinLimit()
in
    limit_join(lim_r, lim_f)
end

// Yetisme adimlari: kalan adim k (olcu k); her adimdan once yumusatilmis konum denetlenir.
fun settle_steps{nb:int}{k:nat | k <= SETTLE_MAX_STEPS} .<k>. (
    mio: !MEM_IO, gio: !GFX_IO | tgt: MpTarget,
    brush: BrushIx(nb),
    zoom: float,
    target: StrokePoint,
    k: int(k),
    acc: DabLimit,
    ba: !BrushArena(nb),
    la: !LayerArena,
    hs: !Hist,
    gfx: !Gfx
):<!exn,!ref,!wrt> DabLimit =
    if k > 0 then let
        val @(sx, sy) = minepaint_brush_smoothed(brush, ba)
    in
        if settle_reached(sx, sy, target) then
            acc
        else let
            val lim = send_stroke_to_engine(
                mio, gio | tgt,
                brush,
                zoom,
                target,
                SETTLE_STEP_DTIME,
                StepSynthetic(),
                ba,
                la,
                hs,
                gfx
            )
        in
            settle_steps(
                mio, gio | tgt,
                brush,
                zoom,
                target,
                k - 1,
                limit_join(acc, lim),
                ba,
                la,
                hs,
                gfx
            )
        end
    end else
        acc

implement stroke_queue_settle(mio, gio | tgt, brush, zoom, w, inp, ba, la, hs, gfx) = let
    val @(live, target) = stroke_settle_target(w, inp)
in
    if live then
        settle_steps(mio, gio | tgt, brush, zoom, target, SETTLE_MAX_STEPS, WithinLimit(), ba, la, hs, gfx)
    else
        WithinLimit()
end
