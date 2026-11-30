// src/canvas/canvas_borrow.dats
// canvas/canvas.sats gerceklemesi: ham int tutamac canvas_claim ile kanita cevrilir, islemden sonra canvas_stash ile
// geri verilir; gecersiz tutamacta islem yapilmaz (okuyucu 0 dondurur).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gl/gl_io.sats"
staload "sys/capability.sats"
staload "brushes/brush_group.sats"
staload "canvas/canvas_view.sats"
staload "canvas/canvas.sats"

implement cv_render(gio | raw, canvas_w, canvas_h) = let
    val (pf | ok, c) = canvas_claim(raw)
in
    if ok then let
        prval Some_v(live) = pf
        val () = canvas_render(live, gio | c, canvas_w, canvas_h)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

implement cv_on_wheel(raw, mx, my, dy) = let
    val (pf | ok, c) = canvas_claim(raw)
in
    if ok then let
        prval Some_v(live) = pf
        val () = canvas_on_wheel(live | c, mx, my, dy)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

implement cv_on_mouse_down(gio | raw, mx, my, btn, is_pan, pressure, now) = let
    val (pf | ok, c) = canvas_claim(raw)
in
    if ok then let
        prval Some_v(live) = pf
        val () = canvas_on_mouse_down(live, gio | c, mx, my, btn, is_pan, pressure, now)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

implement cv_on_mouse_move(gio | raw, mx, my, btn, is_pan, pressure, now) = let
    val (pf | ok, c) = canvas_claim(raw)
in
    if ok then let
        prval Some_v(live) = pf
        val () = canvas_on_mouse_move(live, gio | c, mx, my, btn, is_pan, pressure, now)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

implement cv_on_mouse_up(gio | raw, mx, my, btn, is_pan) = let
    val (pf | ok, c) = canvas_claim(raw)
in
    if ok then let
        prval Some_v(live) = pf
        val () = canvas_on_mouse_up(live, gio | c, mx, my, btn, is_pan)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

implement cv_set_brush_color(raw, r, g, b) = let
    val (pf | ok, c) = canvas_claim(raw)
in
    if ok then let
        prval Some_v(live) = pf
        val () = canvas_set_brush_color(live | c, r, g, b)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

implement cv_set_brush_setting(raw, id, v) = let
    val (pf | ok, c) = canvas_claim(raw)
in
    if ok then let
        prval Some_v(live) = pf
        val () = canvas_set_brush_setting(live | c, id, v)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

implement cv_apply_startup(raw) = let
    val (pf | ok, c) = canvas_claim(raw)
in
    if ok then let
        prval Some_v(live) = pf
        val () = canvas_apply_startup(live | c)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

implement cv_apply_catalog_brush(raw, g, i) = let
    val (pf | ok, c) = canvas_claim(raw)
in
    if ok then let
        prval Some_v(live) = pf
        val () = canvas_apply_catalog_brush(live | c, g, i)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c)
    in
        ()
    end else let
        prval None_v() = pf
    in
        ()
    end
end

implement cv_get_brush_setting(raw, id) = let
    val (pf | ok, c) = canvas_claim(raw)
in
    if ok then let
        prval Some_v(live) = pf
        val r = canvas_get_brush_setting(live | c, id)
        (* seen: canvas_stash tutamaci (raw ile ayni) dondurur; kanit geri verildi *)
        val _ = canvas_stash(live | c)
    in
        r
    end else let
        prval None_v() = pf
    in
        0.0f
    end
end
