// src/win_wl/present_pure.dats
// SAF: ekran tamponlari, configure onayi, kare gonderimi ve imlec (yuz: win_wl/wl_pure.sats).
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

// --- Ekran tamponlari ---
fn buf_at{k:nat | k < BUF_N}(b: !arrayptr(BufEnt, BUF_N), k: int(k)):<> BufEnt = b[k]
fn buf_set{k:nat | k < BUF_N}(b: !arrayptr(BufEnt, BUF_N), k: int(k), o: OptId(K_wl_buffer), busy: bool):<!wrt> void =
    b[k] := @{obj = o, busy = busy}

implement wl_slot_busy(r, k) = let
    val e = buf_at(r.bufs, k)
in
    e.busy
end

fn drop_buffer{m:nat | m + 8 <= OUT_CAP}(r: &WlRec, k: Slot, m: int(m)):<!wrt> [j:int | m <= j; j <= m + 8] int(j) = let
    val e = buf_at(r.bufs, k)
    val o = e.obj
in
    if obj_some(o) then let
        val () = obj_retire(r.objs, o)
        val () = buf_set(r.bufs, k, obj_null(IF_wl_buffer()), false)
    in
        wl_buffer_destroy(r.outb, m, o)
    end else
        m
end

implement wl_drop_buffer(r, k) = let
    val m = r.olen
in
    if m + 8 <= OUT_CAP then r.olen := drop_buffer(r, k, m) else ()
end

// Havuz + tampon + havuzun birakilmasi (56 bayt): bellek tampon yasadikca bilesimcide kalir.
fn put_pool{m:nat | m + 56 <= OUT_CAP}{w,h:nat | w <= 8192; h <= 8192}(
    r: &WlRec, m: int(m), w: int(w), h: int(h), bytes: Int32, format: Word
):<!wrt> [k:int | m <= k; k <= m + 56] @{o = OptId(K_wl_buffer), m = int(k)} = let
    val shm = r.ids.shm
    // Iki numara da yoksa hicbiri alinmaz: alinip duyurulmayan numara protokolde bosluk birakirdi (wl.obj_room ispati).
    val room = obj_room(r.objs)
    val p = (if room then obj_new(r.objs, IF_wl_shm_pool()) else obj_null(IF_wl_shm_pool())): OptId(K_wl_shm_pool)
    val b = (if room then obj_new(r.objs, IF_wl_buffer()) else obj_null(IF_wl_buffer())): OptId(K_wl_buffer)
in
    if obj_some(shm) * obj_some(p) * obj_some(b) then let
        val m1 = wl_shm_create_pool(r.outb, m, shm, p, bytes)
        val m2 = wl_shm_pool_create_buffer(r.outb, m1, p, b, 0, w, h, w * 4, format)
        val () = obj_retire(r.objs, p)
    in
        @{o = b, m = wl_shm_pool_destroy(r.outb, m2, p)}
    end else
        @{o = obj_null(IF_wl_buffer()), m = m}
end

// Yeni tampon yerine yazilir. false: istek yazilamadi (yer bos kalir).
fn buf_new(r: &WlRec, k: Slot, o: OptId(K_wl_buffer), m: natLte(OUT_CAP)):<!wrt> bool = let
    val () = r.olen := m
    val () = buf_set(r.bufs, k, o, false)
in
    obj_some(o)
end

implement wl_shm_buffer(r, k, dim) = let
    val m = r.olen
    val @(pf | w, h) = dim
    prval () = mul_elim(pf)
    val n = bounded_mul(h, w)
in
    if (m + 64 <= OUT_CAP) * not(r.lost) then let
        val m1 = drop_buffer(r, k, m)
        val p = put_pool(r, m1, w, h, n * 4, EN_wl_shm_format_xrgb8888)
    in
        buf_new(r, k, p.o, p.m)
    end else
        false
end

// create_params + add + create_immed + params.destroy (76 bayt): fd'nin kopyasi bilesimcidedir, params hemen birakilir; basarisiz
// alma (`failed`) yok edilmis params'a gelir (handler_pure.dats wl_zombie).
fn put_dma{m:nat | m + 76 <= OUT_CAP}(r: &WlRec, m: int(m), b: DmaBuf):<!wrt>
    [k:int | m <= k; k <= m + 76] @{o = OptId(K_wl_buffer), m = int(k)} = let
    val g = r.ids.dmabuf
    val room = obj_room(r.objs) * obj_some(g)
    val p = (if room then obj_new(r.objs, IF_zwp_linux_buffer_params_v1()) else obj_null(IF_zwp_linux_buffer_params_v1())): OptId(K_zwp_linux_buffer_params_v1)
    val o = (if room then obj_new(r.objs, IF_wl_buffer()) else obj_null(IF_wl_buffer())): OptId(K_wl_buffer)
in
    if obj_some(g) * obj_some(p) * obj_some(o) then let
        val m1 = zwp_linux_dmabuf_v1_create_params(r.outb, m, g, p)
        val m2 = zwp_linux_buffer_params_v1_add(r.outb, m1, p, 0u, b.offset, b.stride, b.hi, b.lo)
        val m3 = zwp_linux_buffer_params_v1_create_immed(r.outb, m2, p, o, b.size.w, b.size.h, DRM_FORMAT_XRGB8888, 0u)
        val () = obj_retire(r.objs, p)
    in
        @{o = o, m = zwp_linux_buffer_params_v1_destroy(r.outb, m3, p)}
    end else
        @{o = obj_null(IF_wl_buffer()), m = m}
end

implement wl_dma_buffer(r, k, b) = let
    val m = r.olen
in
    if (m + 84 <= OUT_CAP) * not(r.lost) then let
        val m1 = drop_buffer(r, k, m)
        val p = put_dma(r, m1, b)
    in
        buf_new(r, k, p.o, p.m)
    end else
        false
end

fn same_size(a: Size, b: Size):<> bool = (a.w = b.w) * (a.h = b.h)

// Bekleyen configure simdi mi onaylanir: goruntu onun boyundaysa, ya da eski boyda da degilse (pencere boyunda goruntu
// ayrilamadi; goruntu gorus alanina olceklenir). Eski boydaki goruntu eski durumla gonderilir, onay sonraki kareye kalir.
implement ack_now(pend, img, np, cp) = pend * (same_size(img, np) || not(same_size(img, cp)))

fn put_ack{m:nat | m + 12 <= OUT_CAP}(r: &WlRec, m: int(m), img: Size):<!wrt> [k:int | m <= k; k <= m + 12] int(k) = let
    val x = r.ids.xdg
in
    if obj_some(x) * ack_now(r.cfg.pend, img, r.cfg.np, r.cfg.cp) then let
        val () = r.cfg.pend := false
        val () = r.cfg.acked := true
        val () = r.cfg.cl := r.cfg.nl
        val () = r.cfg.cp := r.cfg.np
    in
        xdg_surface_ack_configure(r.outb, m, x, r.cfg.ser)
    end else
        m
end

fn put_dest{m:nat | m + 16 <= OUT_CAP}(r: &WlRec, m: int(m)):<!wrt> [k:int | m <= k; k <= m + 16] int(k) = let
    val v = r.ids.viewport
    val s = r.cfg.cl
in
    if obj_some(v) * (s.w > 0) * (s.h > 0) then wp_viewport_set_destination(r.outb, m, v, s.w, s.h) else m
end

fn put_damage{m:nat | m + 24 <= OUT_CAP}(o: !Bytes(OUT_CAP), m: int(m), s: ObjId(K_wl_surface), d: Dmg):<!wrt>
    [k:int | m <= k; k <= m + 24] int(k) =
    if (d.x1 > d.x0) * (d.y1 > d.y0) then
        wl_surface_damage_buffer(o, m, s, d.x0, d.y0, d.x1 - d.x0, d.y1 - d.y0)
    else
        m

implement wl_commit(r, k, img, a, b) = let
    val m = r.olen
    val e = buf_at(r.bufs, k)
    val o = e.obj
    val s = r.ids.surface
in
    if (m + 128 <= OUT_CAP) * not(r.lost) * obj_some(o) * obj_some(s) then let
        val m1 = put_ack(r, m, img)
    in
        if r.cfg.acked then let
            val m2 = put_dest(r, m1)
            val m3 = wl_surface_attach(r.outb, m2, s, o, 0, 0)
            val m4 = put_damage(r.outb, m3, s, a)
            val m5 = put_damage(r.outb, m4, s, b)
            val m6 = wl_surface_commit(r.outb, m5, s)
            val () = r.olen := m6
            val () = buf_set(r.bufs, k, o, true)
        in
            true
        end else
            false
    end else
        false
end

// --- Imlec ---
// Imlec, pencereye giriste kendi artimiz yapilir (wl_surface tamponu win_wl/wl_window.dats'ta baglanir).
implement set_cursor(r, m) = let
    val ptr = r.ids.pointer
    val cur = r.ids.cursor
in
    if obj_some(ptr) * obj_some(cur) then
        wl_pointer_set_cursor(r.outb, m, ptr, r.ptr.serial, cur, CURSOR_HOT, CURSOR_HOT)
    else
        m
end

implement cursor_side(r) = if obj_some(r.ids.viewporter) then r.q4 * 6 else CURSOR_PX

fn near{c,a,t:nat | c <= 72; a <= 72; t <= 9}(a: int(a), c: int(c), t: int(t)):<> bool = (2 * a + 1 - c <= t) * (c - 2 * a - 1 <= t)

// Siyah arti, beyaz kenar cizgisi, saydam zemin. Cizgi kalinligi c / 24 (olcekle buyur); ortadaki nokta bos degildir.
implement cursor_word(c, x, y) = let
    val t = c / 24
    val black = near(x, c, t) || near(y, c, t)
    val white = near(x, c, t + 2 * t) || near(y, c, t + 2 * t)
in
    if black then 4278190080u else if white then 4294967295u else 0u
end

fn put_cursor{m:nat | m + 68 <= OUT_CAP}(
    r: &WlRec, m: int(m), s: OptId(K_wl_surface), v: OptId(K_wp_viewport), b: ObjId(K_wl_buffer), c: natLte(72)
):<!wrt> [k:int | m <= k; k <= m + 68] int(k) =
    if obj_some(s) then let
        val m1 = wl_surface_attach(r.outb, m, s, b, 0, 0)
        val m2 = put_damage(r.outb, m1, s, @{x0 = 0, y0 = 0, x1 = c, y1 = c})
    in
        if obj_some(v) then let
            val m3 = wp_viewport_set_destination(r.outb, m2, v, CURSOR_PX, CURSOR_PX)
        in
            wl_surface_commit(r.outb, m3, s)
        end else
            wl_surface_commit(r.outb, m2, s)
    end else
        m

implement wl_cursor_buffer(r) = let
    val m = r.olen
    val c = cursor_side(r)
in
    if (m + 256 <= OUT_CAP) * not(r.lost) then let
        val p = put_pool(r, m, c, c, CURSOR_BYTES, EN_wl_shm_format_argb8888)
        val b = p.o
        val () = r.ids.cursor_buf := b
    in
        if obj_some(b) then let
            val m1 = put_cursor(r, p.m, r.ids.cursor, r.ids.cursor_vp, b, c)
            val m2 = put_cursor(r, m1, r.ids.tool_cursor, r.ids.tool_cursor_vp, b, c)
            val () = r.olen := (if r.ptr.inside then set_cursor(r, m2) else m2)
        in
            true
        end else
            false
    end else
        false
end
