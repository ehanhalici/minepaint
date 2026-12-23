// src/canvas/view_pure.dats
// SAF (M008): tuval kamerasi ve girdi esleme hesabi (canvas/view_pure.sats). Etki kaniti ve GL yoktur; float islem
// sirasi eski canvas.dats ifadeleriyle aynidir (tests/canvas altin GL izi bayt bayt ayni).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
staload "sys/screen_px.sats"
staload "canvas/surface_target.sats"
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "canvas/view_pure.sats"
staload "sys/nzfloat.sats"

fn i2f{i:int | ~F32_EXACT_INT <= i; i <= F32_EXACT_INT}(i: int(i)):<> float = int2float_exact(i)

fn f_add(a: float, b: float):<> float = g0float_add_float(a, b)

fn f_sub(a: float, b: float):<> float = g0float_sub_float(a, b)

fn f_mul(a: float, b: float):<> float = g0float_mul_float(a, b)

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

// Ekrandaki orta noktanin dunya koordinati / 1024 (tile kenari; 2^-10 ile carpim kesin).
fn focus_axis(size: ScreenExtent, cam: float, zoom: PosF):<> @(bool, TileCoord) =
    float_floor_sat(f_mul(nzf_div(f_sub(f_mul(i2f(size), 0.5f), cam), zoom), 0.0009765625f), TILE_COORD_MAX)

implement view_focus(l, cam, w, h) = let
    val @(okx, fx) = focus_axis(w, cam.cam_x, cam.zoom)
    val @(oky, fy) = focus_axis(h, cam.cam_y, cam.zoom)
in
    if okx * oky then @{known = true, l = l, fx = fx, fy = fy} else focus_none()
end

implement hold_first(cam) = @{cam = cam, vw = 0, vh = 0, told = false}

implement hold_slide(p, cam) = @{cam = cam, vw = p.vw, vh = p.vh, told = p.told}

implement hold_accept(p, cam) = @{cam = cam, vw = p.vw, vh = p.vh, told = false}

implement hold_refuse(p) = @{cam = p.cam, vw = p.vw, vh = p.vh, told = true}

implement hold_view(p, w, h) = @{cam = p.cam, vw = w, vh = h, told = p.told}

implement stroke_input(mx, my, pressure, cam_x, cam_y, zoom) =
    @{
        wx = nzf_div(f_sub(mx, cam_x), zoom),
        wy = nzf_div(f_sub(my, cam_y), zoom),
        pressure = nzf_val(pressure)
    }

implement stroke_release_input(mx, my, cam_x, cam_y, zoom) =
    @{
        wx = nzf_div(f_sub(mx, cam_x), zoom),
        wy = nzf_div(f_sub(my, cam_y), zoom),
        pressure = 0.0f
    }

implement stroke_elapsed(now, start) = now - start

