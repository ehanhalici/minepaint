// src/win_wl/req_pure.sats
// SAF: Wayland istekleri. Her islev tek mesaji yazma tamponunun m konumuna kodlar ve yeni uzunlugu dondurur: boy tiptedir,
// tampon tasamaz. Adlar <arayuz>_<istek>, parametreler protokoldeki argumanlarla ayni ad, sira ve turdedir
// (scripts/check_wayland.py imzayi ve islem numarasini XML'e karsi denetler). fd argumani tele yazilmaz: SCM_RIGHTS ile
// gonderilir (win_wl/wl_io.sats).
staload "win_wl/wire_pure.sats"
staload "win_wl/proto_pure.sats"

fun wl_display_sync{m:nat | m + 12 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wl_display),
    callback: ObjId(K_wl_callback)
):<!wrt> int(m + 12) = "ext#mp_wl_display_sync"

fun wl_display_get_registry{m:nat | m + 12 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wl_display),
    registry: ObjId(K_wl_registry)
):<!wrt> int(m + 12) = "ext#mp_wl_display_get_registry"

fun wl_compositor_create_surface{m:nat | m + 12 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wl_compositor),
    id: ObjId(K_wl_surface)
):<!wrt> int(m + 12) = "ext#mp_wl_compositor_create_surface"

fun wl_shm_create_pool{m:nat | m + 16 <= OUT_CAP}(   // + fd (sendmsg)
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wl_shm),
    id: ObjId(K_wl_shm_pool),
    size: Int32
):<!wrt> int(m + 16) = "ext#mp_wl_shm_create_pool"

fun wl_shm_pool_create_buffer{m:nat | m + 32 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wl_shm_pool),
    id: ObjId(K_wl_buffer),
    offset: Int32,
    width: Int32,
    height: Int32,
    stride: Int32,
    format: Word
):<!wrt> int(m + 32) = "ext#mp_wl_shm_pool_create_buffer"

fun wl_shm_pool_destroy{m:nat | m + 8 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wl_shm_pool)
):<!wrt> int(m + 8) = "ext#mp_wl_shm_pool_destroy"

fun wl_buffer_destroy{m:nat | m + 8 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wl_buffer)
):<!wrt> int(m + 8) = "ext#mp_wl_buffer_destroy"

fun wl_surface_attach{m:nat | m + 20 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wl_surface),
    buffer: OptId(K_wl_buffer),
    x: Int32,
    y: Int32
):<!wrt> int(m + 20) = "ext#mp_wl_surface_attach"

fun wl_surface_commit{m:nat | m + 8 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wl_surface)
):<!wrt> int(m + 8) = "ext#mp_wl_surface_commit"

fun wl_surface_damage_buffer{m:nat | m + 24 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wl_surface),
    x: Int32,
    y: Int32,
    width: Int32,
    height: Int32
):<!wrt> int(m + 24) = "ext#mp_wl_surface_damage_buffer"

fun wl_seat_get_pointer{m:nat | m + 12 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wl_seat),
    id: ObjId(K_wl_pointer)
):<!wrt> int(m + 12) = "ext#mp_wl_seat_get_pointer"

fun wl_seat_get_keyboard{m:nat | m + 12 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wl_seat),
    id: ObjId(K_wl_keyboard)
):<!wrt> int(m + 12) = "ext#mp_wl_seat_get_keyboard"

fun wl_pointer_set_cursor{m:nat | m + 24 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wl_pointer),
    serial: Word,
    surface: OptId(K_wl_surface),
    hotspot_x: Int32,
    hotspot_y: Int32
):<!wrt> int(m + 24) = "ext#mp_wl_pointer_set_cursor"

fun wl_pointer_release{m:nat | m + 8 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wl_pointer)
):<!wrt> int(m + 8) = "ext#mp_wl_pointer_release"

fun wl_keyboard_release{m:nat | m + 8 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wl_keyboard)
):<!wrt> int(m + 8) = "ext#mp_wl_keyboard_release"

fun xdg_wm_base_get_xdg_surface{m:nat | m + 16 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_xdg_wm_base),
    id: ObjId(K_xdg_surface),
    surface: ObjId(K_wl_surface)
):<!wrt> int(m + 16) = "ext#mp_xdg_wm_base_get_xdg_surface"

fun xdg_wm_base_pong{m:nat | m + 12 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_xdg_wm_base),
    serial: Word
):<!wrt> int(m + 12) = "ext#mp_xdg_wm_base_pong"

fun xdg_surface_get_toplevel{m:nat | m + 12 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_xdg_surface),
    id: ObjId(K_xdg_toplevel)
):<!wrt> int(m + 12) = "ext#mp_xdg_surface_get_toplevel"

fun xdg_surface_ack_configure{m:nat | m + 12 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_xdg_surface),
    serial: Word
):<!wrt> int(m + 12) = "ext#mp_xdg_surface_ack_configure"

fun xdg_toplevel_set_min_size{m:nat | m + 16 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_xdg_toplevel),
    width: Int32,
    height: Int32
):<!wrt> int(m + 16) = "ext#mp_xdg_toplevel_set_min_size"

fun zxdg_decoration_manager_v1_get_toplevel_decoration{m:nat | m + 16 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_zxdg_decoration_manager_v1),
    id: ObjId(K_zxdg_toplevel_decoration_v1),
    toplevel: ObjId(K_xdg_toplevel)
):<!wrt> int(m + 16) = "ext#mp_zxdg_decoration_manager_v1_get_toplevel_decoration"

fun zxdg_toplevel_decoration_v1_set_mode{m:nat | m + 12 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_zxdg_toplevel_decoration_v1),
    mode: Word
):<!wrt> int(m + 12) = "ext#mp_zxdg_toplevel_decoration_v1_set_mode"

fun wp_viewporter_get_viewport{m:nat | m + 16 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wp_viewporter),
    id: ObjId(K_wp_viewport),
    surface: ObjId(K_wl_surface)
):<!wrt> int(m + 16) = "ext#mp_wp_viewporter_get_viewport"

fun wp_viewport_set_destination{m:nat | m + 16 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wp_viewport),
    width: Int32,
    height: Int32
):<!wrt> int(m + 16) = "ext#mp_wp_viewport_set_destination"

fun wp_fractional_scale_manager_v1_get_fractional_scale{m:nat | m + 16 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wp_fractional_scale_manager_v1),
    id: ObjId(K_wp_fractional_scale_v1),
    surface: ObjId(K_wl_surface)
):<!wrt> int(m + 16) = "ext#mp_wp_fractional_scale_manager_v1_get_fractional_scale"

fun zwp_tablet_manager_v2_get_tablet_seat{m:nat | m + 16 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_zwp_tablet_manager_v2),
    tablet_seat: ObjId(K_zwp_tablet_seat_v2),
    seat: ObjId(K_wl_seat)
):<!wrt> int(m + 16) = "ext#mp_zwp_tablet_manager_v2_get_tablet_seat"

fun zwp_tablet_v2_destroy{m:nat | m + 8 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_zwp_tablet_v2)
):<!wrt> int(m + 8) = "ext#mp_zwp_tablet_v2_destroy"

fun zwp_tablet_tool_v2_set_cursor{m:nat | m + 24 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_zwp_tablet_tool_v2),
    serial: Word,
    surface: OptId(K_wl_surface),
    hotspot_x: Int32,
    hotspot_y: Int32
):<!wrt> int(m + 24) = "ext#mp_zwp_tablet_tool_v2_set_cursor"

fun zwp_tablet_tool_v2_destroy{m:nat | m + 8 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_zwp_tablet_tool_v2)
):<!wrt> int(m + 8) = "ext#mp_zwp_tablet_tool_v2_destroy"

fun zwp_tablet_pad_v2_destroy{m:nat | m + 8 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_zwp_tablet_pad_v2)
):<!wrt> int(m + 8) = "ext#mp_zwp_tablet_pad_v2_destroy"

fun zwp_linux_dmabuf_v1_create_params{m:nat | m + 12 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_zwp_linux_dmabuf_v1),
    params_id: ObjId(K_zwp_linux_buffer_params_v1)
):<!wrt> int(m + 12) = "ext#mp_zwp_linux_dmabuf_v1_create_params"

fun zwp_linux_dmabuf_v1_get_default_feedback{m:nat | m + 12 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_zwp_linux_dmabuf_v1),
    id: ObjId(K_zwp_linux_dmabuf_feedback_v1)
):<!wrt> int(m + 12) = "ext#mp_zwp_linux_dmabuf_v1_get_default_feedback"

fun zwp_linux_buffer_params_v1_destroy{m:nat | m + 8 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_zwp_linux_buffer_params_v1)
):<!wrt> int(m + 8) = "ext#mp_zwp_linux_buffer_params_v1_destroy"

fun zwp_linux_buffer_params_v1_add{m:nat | m + 28 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_zwp_linux_buffer_params_v1),
    plane_idx: Word,
    offset: Word,
    stride: Word,
    modifier_hi: Word,
    modifier_lo: Word
):<!wrt> int(m + 28) = "ext#mp_zwp_linux_buffer_params_v1_add"

fun zwp_linux_buffer_params_v1_create_immed{m:nat | m + 28 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_zwp_linux_buffer_params_v1),
    buffer_id: ObjId(K_wl_buffer),
    width: Int32,
    height: Int32,
    format: Word,
    flags: Word
):<!wrt> int(m + 28) = "ext#mp_zwp_linux_buffer_params_v1_create_immed"

fun zwp_linux_dmabuf_feedback_v1_destroy{m:nat | m + 8 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_zwp_linux_dmabuf_feedback_v1)
):<!wrt> int(m + 8) = "ext#mp_zwp_linux_dmabuf_feedback_v1_destroy"

// Dizgeli istekler: boy dizgenin uzunluguna baglidir (NUL + dolgu), tipte 72 baytla sinirli.
#define STR_MAX 40
typedef WireStr = [n:nat | n <= STR_MAX] string(n)
typedef Grown(m:int) = [r:int | m <= r; r <= m + 72] int(r)

fun wl_registry_bind{m:nat | m + 72 <= OUT_CAP}{k:int}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_wl_registry),
    name: Word,
    interface: WireStr,
    version: Word,
    id: ObjId(k)
):<!wrt> Grown(m) = "ext#mp_wl_registry_bind"

fun xdg_toplevel_set_title{m:nat | m + 72 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_xdg_toplevel),
    title: WireStr
):<!wrt> Grown(m) = "ext#mp_xdg_toplevel_set_title"

fun xdg_toplevel_set_app_id{m:nat | m + 72 <= OUT_CAP}(
    o: !Bytes(OUT_CAP),
    m: int(m),
    self: ObjId(K_xdg_toplevel),
    app_id: WireStr
):<!wrt> Grown(m) = "ext#mp_xdg_toplevel_set_app_id"
