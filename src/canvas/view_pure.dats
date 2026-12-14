// src/canvas/view_pure.dats
// SAF (M008): tuval kamerasi ve girdi esleme hesabi (canvas/view_pure.sats). Etki kaniti ve GL yoktur; float islem
// sirasi eski canvas.dats ifadeleriyle aynidir (tests/canvas altin GL izi bayt bayt ayni).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
#include "sys/airlock.hats"
staload "sys/screen_px.sats"
staload "canvas/surface_target.sats"
staload "canvas/tile_pure.sats"
staload "canvas/view_pure.sats"
staload "sys/nzfloat.sats"

fn i2f{i:int | ~F32_EXACT_INT <= i; i <= F32_EXACT_INT}(i: int(i)):<> float = int2float_exact(i)

fn f_add(a: float, b: float):<> float = g0float_add_float(a, b)

fn f_sub(a: float, b: float):<> float = g0float_sub_float(a, b)

fn f_mul(a: float, b: float):<> float = g0float_mul_float(a, b)

implement button_code_try(btn) = let
    val k = airlock_int(btn)
in
    if (k >= 0) * (k <= BUTTON_CODE_MAX) then
        @(true, k)
    else
        @(false, 0)
end

implement canvas_ortho_extent(w, h) = @(g0int2float_int_double(w), g0int2float_int_double(h))

implement view_rect(cam_x, cam_y, zoom, w, h) =
    @{
        l = nzf_div(f_sub(0.0f, cam_x), zoom),
        t = nzf_div(f_sub(0.0f, cam_y), zoom),
        r = nzf_div(f_sub(i2f(w), cam_x), zoom),
        b = nzf_div(f_sub(i2f(h), cam_y), zoom)
    }

// Yakinlastirma araligi [0.02, 50] gorunum politikasidir (ret anlami yoktur); sonucun pozitifligi TIPTEDIR (PosF:
// posf_floor `x < 0.02` ve posf_cap `x > 50`, eski iki karsilastirmanin aynisi). Zoom'un tek yazicisi budur
// (canvas.dats ilk deger posf_lit(FL_1)).
fn wheel_zoom(cur_zoom: PosF, dy: WheelStep):<> PosF = let
    val step_zoom =
        if dy < 0 then
            f_mul(nzf_val(cur_zoom), 1.15f)
        else
            f_mul(nzf_val(cur_zoom), 0.85f)
    val min_clamped = posf_floor(step_zoom, FL_0_02())
in
    posf_cap(min_clamped, FL_50())
end

// Imlecin altindaki tuval noktasi ayni kalacak sekilde kamera kaymasi (bir eksen).
fn cam_shift(start: float, cam: float, cur_zoom: PosF, new_zoom: PosF):<> float = let
    val before = nzf_div(f_sub(start, cam), cur_zoom)
    val after = nzf_div(f_sub(start, cam), new_zoom)
in
    f_add(cam, f_mul(f_sub(after, before), nzf_val(new_zoom)))
end

implement wheel_camera(cam_x, cam_y, zoom, mx, my, dy) = let
    val new_zoom = wheel_zoom(zoom, dy)
in
    @{
        cam_x = cam_shift(i2f(mx), cam_x, zoom, new_zoom),
        cam_y = cam_shift(i2f(my), cam_y, zoom, new_zoom),
        zoom = new_zoom
    }
end

implement pan_cam(cam, mouse, last_mouse) = f_add(cam, f_sub(mouse, last_mouse))

implement stroke_input(mx, my, pressure, cam_x, cam_y, zoom) =
    @{
        wx = nzf_div(f_sub(mx, cam_x), zoom),
        wy = nzf_div(f_sub(my, cam_y), zoom),
        // basincsiz aygit (fare) 0 bildirir: varsayilan kalem basinci
        pressure = if pressure > 0.0f then pressure else 0.8f
    }

implement stroke_elapsed(now, start) = now - start

implement mode_of_button(btn) = if btn = 3 then DrawErase() else DrawPaint()

implement pan_key_of(is_pan) = if is_pan > 0 then PanHeld() else PanFree()

implement route_down(btn, pan) =
    case+ pan of
    | PanHeld() => RoutePan()
    | PanFree() => if btn = 2 then RoutePan() else RouteStroke()

implement route_move(btn, pan) =
    case+ pan of
    | PanHeld() => RoutePan()
    | PanFree() =>
        if btn = 2 then
            RoutePan()
        else if btn = 1 || btn = 3 then
            RouteStroke()
        else
            RouteIgnore()

implement route_up(btn, pan) = route_down(btn, pan)
