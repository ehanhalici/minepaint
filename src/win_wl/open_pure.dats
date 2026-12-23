// src/win_wl/open_pure.dats
// SAF: Wayland el sikismasi: arayuzlerin baglanmasi, pencere rolu, acilis olcegi (yuz: win_wl/wl_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
staload "sys/screen_px.sats"
staload "sys/time_units.sats"
staload "window/input.sats"
staload "win/win_event_pure.sats"
staload "win/image_box.sats"
staload "win_wl/wire_pure.sats"
staload "win_wl/proto_pure.sats"
staload "win_wl/obj_pure.sats"
staload "win_wl/req_pure.sats"
staload "win_wl/keymap_pure.sats"
staload "win_wl/wl_pure.sats"

implement glob_name(i) =
    if i = G_COMPOSITOR then "wl_compositor"
    else if i = G_SHM then "wl_shm"
    else if i = G_WM_BASE then "xdg_wm_base"
    else if i = G_SEAT then "wl_seat"
    else if i = G_OUTPUT then "wl_output"
    else if i = G_DECO then "zxdg_decoration_manager_v1"
    else if i = G_VIEWPORTER then "wp_viewporter"
    else if i = G_FRACTIONAL then "wp_fractional_scale_manager_v1"
    else if i = G_DMABUF then "zwp_linux_dmabuf_v1"
    else "zwp_tablet_manager_v2"

// --- Acilis istekleri ---
// wl_display her zaman 1 numaradir.
fn display_obj():<> ObjId(K_wl_display) = @{iface = IF_wl_display(), id = 1u}

fn put_sync{m:nat | m + 12 <= OUT_CAP}(r: &WlRec, m: int(m)):<!wrt> [k:int | m <= k; k <= m + 12] int(k) = let
    val o = obj_new(r.objs, IF_wl_callback())
in
    if obj_some(o) then let
        val () = r.ids.sync := o
    in
        wl_display_sync(r.outb, m, display_obj(), o)
    end else
        m
end

implement wl_open_registry(r) = let
    val m = r.olen
    val o = obj_new(r.objs, IF_wl_registry())
in
    if m + 24 <= OUT_CAP then (
        if obj_some(o) then let
            val () = r.ids.registry := o
            val m1 = wl_display_get_registry(r.outb, m, display_obj(), o)
            val m2 = put_sync(r, m1)
            val () = r.olen := m2
        in
            true
        end else
            false
    ) else
        false
end

fn glob_at{k:nat | k < GLOB_N}(g: !arrayptr(Glob, GLOB_N), k: int(k)):<> Glob = g[k]

// Zorunlu arayuzun en dusuk surumu; istege bagli olanda 0.
fn ver_min(k: natLt(GLOB_N)):<> Word =
    if k = G_COMPOSITOR then 4u else if k = G_SHM then 1u else if k = G_WM_BASE then 1u else if k = G_SEAT then 5u else 0u

// Bagladigimiz en yuksek surum: olaylari bu surume gore islenir.
implement glob_max(k) =
    if k = G_COMPOSITOR then 4u else if k = G_SEAT then 8u else if k = G_OUTPUT then 2u else if k = G_DMABUF then 4u else 1u

// Olcu GLOB_N - k.
fun globs_ok{k:nat | k <= GLOB_N} .<GLOB_N - k>. (g: !arrayptr(Glob, GLOB_N), k: int(k)):<> bool =
    if k < GLOB_N then let
        val e = glob_at(g, k)
    in
        if e.ver >= ver_min(k) then globs_ok(g, k + 1) else false
    end else
        true

// wl_registry.bind: arayuz yoksa ya da nesne tablosu doluysa NULL nesne ve ayni uzunluk.
typedef Bound(k:int, m:int) = [r:int | m <= r; r <= m + 72] @{o = OptId(k), m = int(r)}
fn bind{k:int}{m:nat | m + 72 <= OUT_CAP}(r: &WlRec, m: int(m), g: natLt(GLOB_N), f: Iface(k)):<!wrt> Bound(k, m) = let
    val e = glob_at(r.globs, g)
    val hi = glob_max(g)
    val reg = r.ids.registry
in
    if e.ver > 0u then (
        if obj_some(reg) then let
            val o = obj_new(r.objs, f)
        in
            if obj_some(o) then let
                val ver = (if e.ver < hi then e.ver else hi): Word
                val m1 = wl_registry_bind(r.outb, m, reg, e.name, glob_name(g), ver, o)
            in
                @{o = o, m = m1}
            end else
                @{o = o, m = m}
        end else
            @{o = obj_null(f), m = m}
    ) else
        @{o = obj_null(f), m = m}
end

fn bind_all{m:nat | m + 648 <= OUT_CAP}(r: &WlRec, m: int(m)):<!wrt> [k:int | m <= k; k <= m + 648] int(k) = let
    val a = bind(r, m, G_COMPOSITOR, IF_wl_compositor())
    val () = r.ids.compositor := a.o
    val b = bind(r, a.m, G_SHM, IF_wl_shm())
    val () = r.ids.shm := b.o
    val c = bind(r, b.m, G_WM_BASE, IF_xdg_wm_base())
    val () = r.ids.wm_base := c.o
    val d = bind(r, c.m, G_SEAT, IF_wl_seat())
    val () = r.ids.seat := d.o
    val e = bind(r, d.m, G_OUTPUT, IF_wl_output())
    val () = r.ids.output := e.o
    val f = bind(r, e.m, G_DECO, IF_zxdg_decoration_manager_v1())
    val () = r.ids.deco_mgr := f.o
    val g = bind(r, f.m, G_VIEWPORTER, IF_wp_viewporter())
    val () = r.ids.viewporter := g.o
    val h = bind(r, g.m, G_FRACTIONAL, IF_wp_fractional_scale_manager_v1())
    val () = r.ids.frac_mgr := h.o
    val i = bind(r, h.m, G_TABLET, IF_zwp_tablet_manager_v2())
    val () = r.ids.tablet_mgr := i.o
in
    i.m
end

fn new_surface{m:nat | m + 12 <= OUT_CAP}(r: &WlRec, m: int(m)):<!wrt>
    [k:int | m <= k; k <= m + 12] @{o = OptId(K_wl_surface), m = int(k)} = let
    val c = r.ids.compositor
in
    if obj_some(c) then let
        val o = obj_new(r.objs, IF_wl_surface())
    in
        if obj_some(o) then @{o = o, m = wl_compositor_create_surface(r.outb, m, c, o)} else @{o = o, m = m}
    end else
        @{o = obj_null(IF_wl_surface()), m = m}
end

// Yuzeyin gorus alani (viewporter varsa): tampon boyutu ile mantiksal boyut ayrilir.
fn new_viewport{m:nat | m + 16 <= OUT_CAP}(r: &WlRec, m: int(m), s: OptId(K_wl_surface)):<!wrt>
    [k:int | m <= k; k <= m + 16] @{o = OptId(K_wp_viewport), m = int(k)} = let
    val v = r.ids.viewporter
in
    if obj_some(v) * obj_some(s) then let
        val o = obj_new(r.objs, IF_wp_viewport())
    in
        if obj_some(o) then @{o = o, m = wp_viewporter_get_viewport(r.outb, m, v, o, s)} else @{o = o, m = m}
    end else
        @{o = obj_null(IF_wp_viewport()), m = m}
end

fn open_deco{m:nat | m + 28 <= OUT_CAP}(r: &WlRec, m: int(m), t: ObjId(K_xdg_toplevel)):<!wrt> [k:int | m <= k; k <= m + 28] int(k) = let
    val g = r.ids.deco_mgr
in
    if obj_some(g) then let
        val o = obj_new(r.objs, IF_zxdg_toplevel_decoration_v1())
    in
        if obj_some(o) then let
            val () = r.ids.deco := o
            val m1 = zxdg_decoration_manager_v1_get_toplevel_decoration(r.outb, m, g, o, t)
        in
            zxdg_toplevel_decoration_v1_set_mode(r.outb, m1, o, EN_zxdg_toplevel_decoration_v1_mode_server_side)
        end else
            m
    end else
        m
end

fn open_frac{m:nat | m + 16 <= OUT_CAP}(r: &WlRec, m: int(m), s: ObjId(K_wl_surface)):<!wrt> [k:int | m <= k; k <= m + 16] int(k) = let
    val g = r.ids.frac_mgr
in
    if obj_some(g) then let
        val o = obj_new(r.objs, IF_wp_fractional_scale_v1())
    in
        if obj_some(o) then let
            val () = r.ids.frac := o
        in
            wp_fractional_scale_manager_v1_get_fractional_scale(r.outb, m, g, o, s)
        end else
            m
    end else
        m
end

fn open_tablet{m:nat | m + 16 <= OUT_CAP}(r: &WlRec, m: int(m)):<!wrt> [k:int | m <= k; k <= m + 16] int(k) = let
    val g = r.ids.tablet_mgr
    val seat = r.ids.seat
in
    if obj_some(g) * obj_some(seat) then let
        val o = obj_new(r.objs, IF_zwp_tablet_seat_v2())
    in
        if obj_some(o) then let
            val () = r.ids.tablet_seat := o
        in
            zwp_tablet_manager_v2_get_tablet_seat(r.outb, m, g, o, seat)
        end else
            m
    end else
        m
end

// Pencere yuzeyi ve rolu; tampon baglanmadan commit ilk configure'u ister.
fn open_role{m:nat | m + 264 <= OUT_CAP}(
    r: &WlRec, m: int(m), title: WireStr, s: ObjId(K_wl_surface), w: ObjId(K_xdg_wm_base)
):<!wrt> [k:int | m <= k; k <= m + 264] @{ok = bool, m = int(k)} = let
    val x = obj_new(r.objs, IF_xdg_surface())
    val t = obj_new(r.objs, IF_xdg_toplevel())
in
    if obj_some(x) * obj_some(t) then let
        val () = r.ids.xdg := x
        val () = r.ids.toplevel := t
        val m1 = xdg_wm_base_get_xdg_surface(r.outb, m, w, x, s)
        val m2 = xdg_surface_get_toplevel(r.outb, m1, x, t)
        val m3 = xdg_toplevel_set_title(r.outb, m2, t, title)
        val m4 = xdg_toplevel_set_app_id(r.outb, m3, t, "minepaint")
        val m5 = open_deco(r, m4, t)
        val m6 = open_frac(r, m5, s)
        val v = new_viewport(r, m6, s)
        val () = r.ids.viewport := v.o
        val m7 = wl_surface_commit(r.outb, v.m, s)
    in
        @{ok = true, m = m7}
    end else
        @{ok = false, m = m}
end

implement wl_open_window(r, title) = let
    val m = r.olen
in
    if m + 1100 > OUT_CAP then OpenFull()
    else if globs_ok(r.globs, 0) then let
        val m1 = bind_all(r, m)
        val m2 = open_tablet(r, m1)
        val a = new_surface(r, m2)
        val () = r.ids.surface := a.o
        val b = new_surface(r, a.m)
        val () = r.ids.cursor := b.o
        val c = new_surface(r, b.m)
        val () = r.ids.tool_cursor := c.o
        val d = new_viewport(r, c.m, b.o)
        val () = r.ids.cursor_vp := d.o
        val e = new_viewport(r, d.m, c.o)
        val () = r.ids.tool_cursor_vp := e.o
        val s = a.o
        val w = r.ids.wm_base
    in
        if obj_some(s) * obj_some(w) then let
            val p = open_role(r, e.m, title, s, w)
            val m3 = put_sync(r, p.m)
            val () = r.olen := m3
        in
            if p.ok then OpenSent() else OpenFull()
        end else
            OpenFull()
    end else
        OpenMissing()
end

// Geri bildirim surum 4'te gelmistir; daha eskisinde ekran karti bilinemez.
implement wl_gpu_ask(r) = let
    val m = r.olen
    val e = glob_at(r.globs, G_DMABUF)
in
    if (m + 84 <= OUT_CAP) * (e.ver >= 4u) then let
        val a = bind(r, m, G_DMABUF, IF_zwp_linux_dmabuf_v1())
        val g = a.o
        val () = r.ids.dmabuf := g
        val () = r.olen := a.m
    in
        if obj_some(g) then let
            val f = obj_new(r.objs, IF_zwp_linux_dmabuf_feedback_v1())
        in
            if obj_some(f) then let
                val () = r.ids.feedback := f
                val () = r.olen := zwp_linux_dmabuf_v1_get_default_feedback(r.outb, a.m, g, f)
            in
                true
            end else
                false
        end else
            false
    end else
        false
end

implement wl_synced(r) = not(obj_some(r.ids.sync))

implement wl_configured(r) = r.cfg.pend

fn set_min_size{m:nat | m + 16 <= OUT_CAP}(r: &WlRec, m: int(m), q: ScaleQ, min_w: ScreenExtent):<!wrt>
    [k:int | m <= k; k <= m + 16] int(k) = let
    val t = r.ids.toplevel
in
    if obj_some(t) then
        xdg_toplevel_set_min_size(r.outb, m, t, log_len(min_w, q), log_len(MIN_WINDOW_H, q))
    else
        m
end

// Goruntu ancak gorus alani varsa olceklenebilir; yoksa olcek 1'dir.
implement wl_open_scale(r) = if obj_some(r.ids.viewport) then scale_pick(r.frac120, r.outscale) else scale_pick(0u, 0)

implement wl_open_done(r, q, w, h, min_w) = let
    val () = r.q4 := q
    val () = r.cfg.cl := @{w = log_len(w, q), h = log_len(h, q)}
    val () = cfg_sizes(r.cfg, q)
    val () = r.cfg.open := true
    val @(k, n) = r.qs
    val m = r.olen
    val () = if n < EVQ_CAP then r.qs := @(k, ev_push(r.q, n, size_ev(r.cfg.np))) else ()
in
    if m + 16 <= OUT_CAP then r.olen := set_min_size(r, m, q, min_w) else ()
end
