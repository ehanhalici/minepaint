// src/canvas/brush_borrow.hats
// Firca tutamaci: BrushRef (soyut, draw_engine/brush_view.sats), her islem icin tek islemlik claim -> islem -> stash
// ile kanita cevrilir.
// Kanit uretimi burada degil brush.dats'taki minepaint_brush_claim / minepaint_brush_new'dedir. Yalniz canvas modulu
// (canvas.dats, stroke_queue.dats) icin ozeldir; firca motoruna yalniz draw_engine/brush_view.sats yuzunden erisir.
#ifndef BRUSH_BORROW_HATS
#define BRUSH_BORROW_HATS

staload "gl/gl_io.sats"
staload "sys/capability.sats"
staload "draw_engine/setting_id.sats"
staload "draw_engine/surface_target.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/layer_view.sats"

// Kaniti geri verir. minepaint_brush_stash ayni tutamaci dondurur (bilgi tasimaz), sonuc yalniz burada atilir.
fn br_release{b:nat | b < BRUSH_CAP}(live: BRUSH_LIVE(b) | b: BrushId(b), ba: !BrushArena): void = let
    (* seen: stash odunc alinan tutamacin aynisini dondurur; cagiran b'yi zaten tutuyor *)
    val _ = minepaint_brush_stash(live | b, ba)
in
    ()
end

fn br_reset(raw: BrushRef, ba: !BrushArena): void = let
    val (pf | ok, b) = minepaint_brush_claim(raw, ba)
in
    if ok then let
        prval Some_v(live) = pf
        val () = minepaint_brush_reset(live | b, ba)
        val () = br_release(live | b, ba)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

fn br_new_stroke(raw: BrushRef, ba: !BrushArena): void = let
    val (pf | ok, b) = minepaint_brush_claim(raw, ba)
in
    if ok then let
        prval Some_v(live) = pf
        val () = minepaint_brush_new_stroke(live | b, ba)
        val () = br_release(live | b, ba)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

fn br_set_base_value(raw: BrushRef, id: SettingId, v: float, ba: !BrushArena): void = let
    val (pf | ok, b) = minepaint_brush_claim(raw, ba)
in
    if ok then let
        prval Some_v(live) = pf
        val () = minepaint_brush_set_base_value(live | b, id, v, ba)
        val () = br_release(live | b, ba)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

fn br_get_base_value(raw: BrushRef, id: SettingId, ba: !BrushArena): float = let
    val (pf | ok, b) = minepaint_brush_claim(raw, ba)
in
    if ok then let
        prval Some_v(live) = pf
        val r = minepaint_brush_get_base_value(live | b, id, ba)
        val () = br_release(live | b, ba)
    in
        r
    end else let
        prval None_v() = pf
    in
        0.0f
    end
end

fn br_apply_startup(raw: BrushRef, ba: !BrushArena): void = let
    val (pf | ok, b) = minepaint_brush_claim(raw, ba)
in
    if ok then let
        prval Some_v(live) = pf
        val () = minepaint_brush_apply_startup(live | b, ba)
        val () = br_release(live | b, ba)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

fn br_stroke_to(
    gio: !GL_IO | raw: BrushRef,
    tgt: MpTarget,
    x: float,
    y: float,
    pressure: float,
    xtilt: float,
    ytilt: float,
    dtime: double,
    viewzoom: float,
    viewrotation: float,
    barrel_rotation: float,
    linear: int,
    ba: !BrushArena,
    la: !LayerArena
): void = let
    val (pf | ok, b) = minepaint_brush_claim(raw, ba)
in
    if ok then let
        prval Some_v(live) = pf
        (* seen: sonuc 1 = firca durumu sifirlandi (yeni cizgi basi), 0 = hareket cizildi; canvas kuyrugu
           (stroke_queue) iki durumda da ayni ilerler, bu yuzden bayrak burada kullanilmaz *)
        val _ = minepaint_brush_stroke_to(
            live, gio | b,
            tgt,
            x,
            y,
            pressure,
            xtilt,
            ytilt,
            dtime,
            viewzoom,
            viewrotation,
            barrel_rotation,
            linear,
            ba,
            la
        )
        val () = br_release(live | b, ba)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

#endif
