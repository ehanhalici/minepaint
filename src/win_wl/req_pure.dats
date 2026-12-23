// src/win_wl/req_pure.dats
// SAF: Wayland isteklerinin kodlanmasi (yuz: win_wl/req_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
staload "win_wl/wire_pure.sats"
staload "win_wl/proto_pure.sats"
staload "win_wl/req_pure.sats"

typedef Opcode = natLt(65536)

// Baslik: nesne, (boy << 16 | islem).
fn put_head{m:nat | m + 8 <= OUT_CAP}{z:nat | z <= 80}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    id: Word,
    opc: Opcode,
    size: int(z)
):<!wrt> void = let
    val () = wire_put(o, m, id)
in
    wire_put(o, m + 4, bounded_uadd(bounded_umul(g1int2uint_int_uint(size), 65536u), g1int2uint_int_uint(opc)))
end

fn put0{m:nat | m + 8 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    id: Word,
    opc: Opcode
):<!wrt> int(m + 8) = let
    val () = put_head(o, m, id, opc, 8)
in
    m + 8
end

fn put1{m:nat | m + 12 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    id: Word,
    opc: Opcode,
    a0: Word
):<!wrt> int(m + 12) = let
    val () = put_head(o, m, id, opc, 12)
    val () = wire_put(o, m + 8, a0)
in
    m + 12
end

fn args2{k:nat | k + 8 <= OUT_CAP}(o: !Bytes(OUT_CAP), k: int(k), a: Word, b: Word):<!wrt> void = let
    val () = wire_put(o, k, a)
in
    wire_put(o, k + 4, b)
end

fn put2{m:nat | m + 16 <= OUT_CAP}(
    o: !Bytes(OUT_CAP), m: int(m), id: Word, opc: Opcode, a0: Word, a1: Word
):<!wrt> int(m + 16) = let
    val () = put_head(o, m, id, opc, 16)
    val () = args2(o, m + 8, a0, a1)
in
    m + 16
end

fn put3{m:nat | m + 20 <= OUT_CAP}(
    o: !Bytes(OUT_CAP), m: int(m), id: Word, opc: Opcode, a0: Word, a1: Word, a2: Word
):<!wrt> int(m + 20) = let
    val () = put_head(o, m, id, opc, 20)
    val () = args2(o, m + 8, a0, a1)
    val () = wire_put(o, m + 16, a2)
in
    m + 20
end

fn put4{m:nat | m + 24 <= OUT_CAP}(
    o: !Bytes(OUT_CAP), m: int(m), id: Word, opc: Opcode, a0: Word, a1: Word, a2: Word, a3: Word
):<!wrt> int(m + 24) = let
    val () = put_head(o, m, id, opc, 24)
    val () = args2(o, m + 8, a0, a1)
    val () = args2(o, m + 16, a2, a3)
in
    m + 24
end

fn put5{m:nat | m + 28 <= OUT_CAP}(
    o: !Bytes(OUT_CAP), m: int(m), id: Word, opc: Opcode, a0: Word, a1: Word, a2: Word, a3: Word, a4: Word
):<!wrt> int(m + 28) = let
    val () = put_head(o, m, id, opc, 28)
    val () = args2(o, m + 8, a0, a1)
    val () = args2(o, m + 16, a2, a3)
    val () = wire_put(o, m + 24, a4)
in
    m + 28
end

fn put6{m:nat | m + 32 <= OUT_CAP}(
    o: !Bytes(OUT_CAP), m: int(m), id: Word, opc: Opcode, a0: Word, a1: Word, a2: Word, a3: Word, a4: Word, a5: Word
):<!wrt> int(m + 32) = let
    val () = put_head(o, m, id, opc, 32)
    val () = args2(o, m + 8, a0, a1)
    val () = args2(o, m + 16, a2, a3)
    val () = args2(o, m + 24, a4, a5)
in
    m + 32
end

implement wl_display_sync(o, m, self, callback) = put1(o, m, self.id, 0, callback.id)

implement wl_display_get_registry(o, m, self, registry) = put1(o, m, self.id, 1, registry.id)

implement wl_compositor_create_surface(o, m, self, id) = put1(o, m, self.id, 0, id.id)

implement wl_shm_create_pool(o, m, self, id, size) = put2(o, m, self.id, 0, id.id, word_of_int(size))

implement wl_shm_pool_create_buffer(o, m, self, id, offset, width, height, stride, format) = put6(o, m, self.id, 0, id.id, word_of_int(offset), word_of_int(width), word_of_int(height), word_of_int(stride), format)

implement wl_shm_pool_destroy(o, m, self) = put0(o, m, self.id, 1)

implement wl_buffer_destroy(o, m, self) = put0(o, m, self.id, 0)


implement wl_surface_attach(o, m, self, buffer, x, y) = put3(o, m, self.id, 1, buffer.id, word_of_int(x), word_of_int(y))

implement wl_surface_commit(o, m, self) = put0(o, m, self.id, 6)

implement wl_surface_damage_buffer(o, m, self, x, y, width, height) = put4(o, m, self.id, 9, word_of_int(x), word_of_int(y), word_of_int(width), word_of_int(height))

implement wl_seat_get_pointer(o, m, self, id) = put1(o, m, self.id, 0, id.id)

implement wl_seat_get_keyboard(o, m, self, id) = put1(o, m, self.id, 1, id.id)

implement wl_pointer_set_cursor(o, m, self, serial, surface, hotspot_x, hotspot_y) = put4(o, m, self.id, 0, serial, surface.id, word_of_int(hotspot_x), word_of_int(hotspot_y))

implement wl_pointer_release(o, m, self) = put0(o, m, self.id, 1)

implement wl_keyboard_release(o, m, self) = put0(o, m, self.id, 0)

implement xdg_wm_base_get_xdg_surface(o, m, self, id, surface) = put2(o, m, self.id, 2, id.id, surface.id)

implement xdg_wm_base_pong(o, m, self, serial) = put1(o, m, self.id, 3, serial)


implement xdg_surface_get_toplevel(o, m, self, id) = put1(o, m, self.id, 1, id.id)

implement xdg_surface_ack_configure(o, m, self, serial) = put1(o, m, self.id, 4, serial)


implement xdg_toplevel_set_min_size(o, m, self, width, height) = put2(o, m, self.id, 8, word_of_int(width), word_of_int(height))

implement zxdg_decoration_manager_v1_get_toplevel_decoration(o, m, self, id, toplevel) = put2(o, m, self.id, 1, id.id, toplevel.id)


implement zxdg_toplevel_decoration_v1_set_mode(o, m, self, mode) = put1(o, m, self.id, 1, mode)

implement wp_viewporter_get_viewport(o, m, self, id, surface) = put2(o, m, self.id, 1, id.id, surface.id)


implement wp_viewport_set_destination(o, m, self, width, height) = put2(o, m, self.id, 2, word_of_int(width), word_of_int(height))

implement wp_fractional_scale_manager_v1_get_fractional_scale(o, m, self, id, surface) = put2(o, m, self.id, 1, id.id, surface.id)


implement zwp_tablet_manager_v2_get_tablet_seat(o, m, self, tablet_seat, seat) = put2(o, m, self.id, 0, tablet_seat.id, seat.id)


implement zwp_tablet_v2_destroy(o, m, self) = put0(o, m, self.id, 0)

implement zwp_tablet_tool_v2_set_cursor(o, m, self, serial, surface, hotspot_x, hotspot_y) = put4(o, m, self.id, 0, serial, surface.id, word_of_int(hotspot_x), word_of_int(hotspot_y))

implement zwp_tablet_tool_v2_destroy(o, m, self) = put0(o, m, self.id, 1)

implement zwp_tablet_pad_v2_destroy(o, m, self) = put0(o, m, self.id, 1)

// char isaretlidir (x86-64): negatif kod 256 fazlasiyla ayni bayttir.
fn byte_of_char{c:int8}(c: char(c)):<> Byte = let
    val i = char2int1(c)
in
    if i >= 0 then uchar_of_byte(i) else uchar_of_byte(i + 256)
end

// Dizgenin baytlari ve sozcuk sonuna kadar sifir (NUL dahil). Olcu: e - i.
fun put_chars{i,e,k,n:nat | i <= e; e <= OUT_CAP; k <= n; n <= STR_MAX} .<e - i>. (
    o: !Bytes(OUT_CAP),
    i: int(i),
    e: int(e),
    s: string(n),
    k: int(k)
):<!wrt> void =
    if i < e then (
        if string_is_atend(s, k) then let
            val () = o[i] := uchar_of_byte(0)
        in
            put_chars(o, i + 1, e, s, k)
        end else let
            val () = o[i] := byte_of_char(string_get_at_gint(s, k))
        in
            put_chars(o, i + 1, e, s, k + 1)
        end
    ) else
        ()

// Dizge argumani: uzunluk (NUL dahil), baytlar, dolgu.
fn put_str{m:nat | m + 48 <= OUT_CAP}(o: !Bytes(OUT_CAP), m: int(m), s: WireStr):<!wrt> [r:int | m + 8 <= r; r <= m + 48] int(r) = let
    val n = size2int_exact(string1_length(s))
    val e = m + 4 + ((n + 4) / 4) * 4
    val () = wire_put(o, m, g1int2uint_int_uint(n + 1))
    val () = put_chars(o, m + 4, e, s, 0)
in
    e
end

implement zwp_linux_dmabuf_v1_create_params(o, m, self, params_id) = put1(o, m, self.id, 1, params_id.id)

implement zwp_linux_dmabuf_v1_get_default_feedback(o, m, self, id) = put1(o, m, self.id, 2, id.id)

implement zwp_linux_buffer_params_v1_destroy(o, m, self) = put0(o, m, self.id, 0)

implement zwp_linux_buffer_params_v1_add(o, m, self, plane_idx, offset, stride, modifier_hi, modifier_lo) = put5(o, m, self.id, 1, plane_idx, offset, stride, modifier_hi, modifier_lo)

implement zwp_linux_buffer_params_v1_create_immed(o, m, self, buffer_id, width, height, format, flags) = put5(o, m, self.id, 3, buffer_id.id, word_of_int(width), word_of_int(height), format, flags)

implement zwp_linux_dmabuf_feedback_v1_destroy(o, m, self) = put0(o, m, self.id, 0)

implement wl_registry_bind(o, m, self, name, interface, version, id) = let
    val () = wire_put(o, m + 8, name)
    val e = put_str(o, m + 12, interface)
    val () = wire_put(o, e, version)
    val () = wire_put(o, e + 4, id.id)
    val () = put_head(o, m, self.id, 0, e + 8 - m)
in
    e + 8
end

implement xdg_toplevel_set_title(o, m, self, title) = let
    val e = put_str(o, m + 8, title)
    val () = put_head(o, m, self.id, 2, e - m)
in
    e
end

implement xdg_toplevel_set_app_id(o, m, self, app_id) = let
    val e = put_str(o, m + 8, app_id)
    val () = put_head(o, m, self.id, 3, e - m)
in
    e
end
