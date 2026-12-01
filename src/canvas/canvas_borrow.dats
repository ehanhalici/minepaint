// src/canvas/canvas_borrow.dats
// canvas/canvas.sats gerceklemesi: kanitsiz tutamac (CanvasRef) canvas_claim ile kanita cevrilir, islemden sonra
// canvas_stash ile geri verilir; gecersiz tutamacta islem yapilmaz (okuyucu 0 dondurur). Canvas arenasi (CanvasArena)
// cagirandan `!` ile odunc gelir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gl/gl_io.sats"
staload "sys/capability.sats"
staload "brushes/brush_group.sats"
staload "draw_engine/brush_view.sats"
staload "canvas/canvas_view.sats"
staload "canvas/canvas.sats"

implement cv_render(gio | raw, canvas_w, canvas_h, ca) = let
    val (pf | ok, c) = canvas_claim(raw, ca)
in
    if ok then let
        prval Some_v(live) = pf
        val () = canvas_render(live, gio | c, canvas_w, canvas_h, ca)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c, ca)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

implement cv_on_wheel(raw, mx, my, dy, ca) = let
    val (pf | ok, c) = canvas_claim(raw, ca)
in
    if ok then let
        prval Some_v(live) = pf
        val () = canvas_on_wheel(live | c, mx, my, dy, ca)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c, ca)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

implement cv_on_mouse_down(gio | raw, mx, my, btn, is_pan, pressure, now, ca) = let
    val (pf | ok, c) = canvas_claim(raw, ca)
in
    if ok then let
        prval Some_v(live) = pf
        val () = canvas_on_mouse_down(live, gio | c, mx, my, btn, is_pan, pressure, now, ca)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c, ca)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

implement cv_on_mouse_move(gio | raw, mx, my, btn, is_pan, pressure, now, ca) = let
    val (pf | ok, c) = canvas_claim(raw, ca)
in
    if ok then let
        prval Some_v(live) = pf
        val () = canvas_on_mouse_move(live, gio | c, mx, my, btn, is_pan, pressure, now, ca)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c, ca)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

implement cv_on_mouse_up(gio | raw, mx, my, btn, is_pan, ca) = let
    val (pf | ok, c) = canvas_claim(raw, ca)
in
    if ok then let
        prval Some_v(live) = pf
        val () = canvas_on_mouse_up(live, gio | c, mx, my, btn, is_pan, ca)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c, ca)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

implement cv_set_brush_color(raw, r, g, b, ca) = let
    val (pf | ok, c) = canvas_claim(raw, ca)
in
    if ok then let
        prval Some_v(live) = pf
        val () = canvas_set_brush_color(live | c, r, g, b, ca)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c, ca)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

implement cv_set_brush_setting(raw, id, v, ca) = let
    val (pf | ok, c) = canvas_claim(raw, ca)
in
    if ok then let
        prval Some_v(live) = pf
        val () = canvas_set_brush_setting(live | c, id, v, ca)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c, ca)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

implement cv_apply_startup(raw, ca) = let
    val (pf | ok, c) = canvas_claim(raw, ca)
in
    if ok then let
        prval Some_v(live) = pf
        val () = canvas_apply_startup(live | c, ca)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c, ca)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

implement cv_apply_catalog_brush(raw, g, i, ca) = let
    val (pf | ok, c) = canvas_claim(raw, ca)
in
    if ok then let
        prval Some_v(live) = pf
        val () = canvas_apply_catalog_brush(live | c, g, i, ca)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c, ca)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

implement cv_get_brush_setting(raw, id, ca) = let
    val (pf | ok, c) = canvas_claim(raw, ca)
in
    if ok then let
        prval Some_v(live) = pf
        val r = canvas_get_brush_setting(live | c, id, ca)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c, ca)
    in
        r
    end else let
        prval None_v() = pf
    in
        0.0f
    end
end
