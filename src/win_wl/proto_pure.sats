// src/win_wl/proto_pure.sats
// SAF: kullanilan Wayland arayuzleri ve olaylari. Bu dosyadaki HER sayi resmi protokol XML'ine karsi denetlenir
// (scripts/check_wayland.py; elle yazilmis bir numaraya guvenilmez):
//   K_<arayuz>              arayuzun tip indeksi (yalniz program ici)
//   EV_<arayuz>_<olay>      olayin numarasi (XML'deki sirasi)
//   LEN_<arayuz>_<olay>     baslik dahil en kisa boy (dizge/dizi argumani bos sayilir)
//   AT_/ATI_/ATF_<arayuz>_<olay>_<a>  a argumaninin mesaj icindeki bayt yeri; onek XML'deki tur: AT_ isaretsiz sozcuk, ATI_
//                           isaretli, ATF_ 24.8 sabit nokta. Her onek yalniz kendi okuyucusuyla okunur (wl_pure.dats arg...)
//   EN_<arayuz>_<numaralandirma>_<ad>  numaralandirma degeri
staload "win_wl/wire_pure.sats"

#define K_wl_display 1
#define K_wl_registry 2
#define K_wl_callback 3
#define K_wl_compositor 4
#define K_wl_shm 5
#define K_wl_shm_pool 6
#define K_wl_buffer 7
#define K_wl_surface 8
#define K_wl_seat 9
#define K_wl_pointer 10
#define K_wl_keyboard 11
#define K_wl_output 12
#define K_xdg_wm_base 13
#define K_xdg_surface 14
#define K_xdg_toplevel 15
#define K_zxdg_decoration_manager_v1 16
#define K_zxdg_toplevel_decoration_v1 17
#define K_wp_viewporter 18
#define K_wp_viewport 19
#define K_wp_fractional_scale_manager_v1 20
#define K_wp_fractional_scale_v1 21
#define K_zwp_tablet_manager_v2 22
#define K_zwp_tablet_seat_v2 23
#define K_zwp_tablet_v2 24
#define K_zwp_tablet_tool_v2 25
#define K_zwp_tablet_pad_v2 26
#define K_zwp_linux_dmabuf_v1 27
#define K_zwp_linux_buffer_params_v1 28
#define K_zwp_linux_dmabuf_feedback_v1 29

datatype Iface(int) =
    | IF_wl_display(K_wl_display)
    | IF_wl_registry(K_wl_registry)
    | IF_wl_callback(K_wl_callback)
    | IF_wl_compositor(K_wl_compositor)
    | IF_wl_shm(K_wl_shm)
    | IF_wl_shm_pool(K_wl_shm_pool)
    | IF_wl_buffer(K_wl_buffer)
    | IF_wl_surface(K_wl_surface)
    | IF_wl_seat(K_wl_seat)
    | IF_wl_pointer(K_wl_pointer)
    | IF_wl_keyboard(K_wl_keyboard)
    | IF_wl_output(K_wl_output)
    | IF_xdg_wm_base(K_xdg_wm_base)
    | IF_xdg_surface(K_xdg_surface)
    | IF_xdg_toplevel(K_xdg_toplevel)
    | IF_zxdg_decoration_manager_v1(K_zxdg_decoration_manager_v1)
    | IF_zxdg_toplevel_decoration_v1(K_zxdg_toplevel_decoration_v1)
    | IF_wp_viewporter(K_wp_viewporter)
    | IF_wp_viewport(K_wp_viewport)
    | IF_wp_fractional_scale_manager_v1(K_wp_fractional_scale_manager_v1)
    | IF_wp_fractional_scale_v1(K_wp_fractional_scale_v1)
    | IF_zwp_tablet_manager_v2(K_zwp_tablet_manager_v2)
    | IF_zwp_tablet_seat_v2(K_zwp_tablet_seat_v2)
    | IF_zwp_tablet_v2(K_zwp_tablet_v2)
    | IF_zwp_tablet_tool_v2(K_zwp_tablet_tool_v2)
    | IF_zwp_tablet_pad_v2(K_zwp_tablet_pad_v2)
    | IF_zwp_linux_dmabuf_v1(K_zwp_linux_dmabuf_v1)
    | IF_zwp_linux_buffer_params_v1(K_zwp_linux_buffer_params_v1)
    | IF_zwp_linux_dmabuf_feedback_v1(K_zwp_linux_dmabuf_feedback_v1)

// Nesne basvurusu, arayuzuyle indeksli: bir istek yalniz kendi arayuzundeki nesneye yazilabilir (isaretciye `commit`
// derlenmez; tests/negative/wl_wrong_iface.dats). w = 0: NULL nesne. NULL kabul etmeyen arguman ObjId ister, yani once
// obj_some ile sorulur (tests/negative/wl_null_object.dats).
typedef ObjAt(k:int, w:int) = @{iface = Iface(k), id = uint(w)}
typedef ObjId(k:int) = [w:pos | w <= 4294967295] ObjAt(k, w)
typedef OptId(k:int) = [w:nat | w <= 4294967295] ObjAt(k, w)
typedef IfaceAny = [k:int] Iface(k)

#define EV_wl_display_error 0

#define EV_wl_display_delete_id 1
#define LEN_wl_display_delete_id 12
#define AT_wl_display_delete_id_id 8

#define EV_wl_registry_global 0
#define LEN_wl_registry_global 20
#define AT_wl_registry_global_name 8
#define AT_wl_registry_global_interface 12

#define EV_wl_callback_done 0

#define EV_wl_buffer_release 0

#define EV_wl_seat_capabilities 0
#define LEN_wl_seat_capabilities 12
#define AT_wl_seat_capabilities_capabilities 8

#define EV_wl_pointer_enter 0
#define LEN_wl_pointer_enter 24
#define AT_wl_pointer_enter_serial 8
#define ATF_wl_pointer_enter_surface_x 16
#define ATF_wl_pointer_enter_surface_y 20

#define EV_wl_pointer_leave 1

#define EV_wl_pointer_motion 2
#define LEN_wl_pointer_motion 20
#define AT_wl_pointer_motion_time 8
#define ATF_wl_pointer_motion_surface_x 12
#define ATF_wl_pointer_motion_surface_y 16

#define EV_wl_pointer_button 3
#define LEN_wl_pointer_button 24
#define AT_wl_pointer_button_time 12
#define AT_wl_pointer_button_button 16
#define AT_wl_pointer_button_state 20

#define EV_wl_pointer_axis 4
#define LEN_wl_pointer_axis 20
#define AT_wl_pointer_axis_time 8
#define AT_wl_pointer_axis_axis 12
#define ATF_wl_pointer_axis_value 16

#define EV_wl_pointer_frame 5

#define EV_wl_pointer_axis_discrete 8
#define LEN_wl_pointer_axis_discrete 16
#define AT_wl_pointer_axis_discrete_axis 8
#define ATI_wl_pointer_axis_discrete_discrete 12

#define EV_wl_pointer_axis_value120 9
#define LEN_wl_pointer_axis_value120 16
#define AT_wl_pointer_axis_value120_axis 8
#define ATI_wl_pointer_axis_value120_value120 12

#define EV_wl_keyboard_keymap 0
#define LEN_wl_keyboard_keymap 16
#define AT_wl_keyboard_keymap_format 8
#define AT_wl_keyboard_keymap_size 12

#define EV_wl_keyboard_leave 2

#define EV_wl_keyboard_key 3
#define LEN_wl_keyboard_key 24
#define AT_wl_keyboard_key_time 12
#define AT_wl_keyboard_key_key 16
#define AT_wl_keyboard_key_state 20

#define EV_wl_keyboard_modifiers 4
#define LEN_wl_keyboard_modifiers 28
#define AT_wl_keyboard_modifiers_mods_depressed 12
#define AT_wl_keyboard_modifiers_mods_latched 16
#define AT_wl_keyboard_modifiers_mods_locked 20
#define AT_wl_keyboard_modifiers_group 24

#define EV_wl_keyboard_repeat_info 5
#define LEN_wl_keyboard_repeat_info 16
#define ATI_wl_keyboard_repeat_info_rate 8
#define ATI_wl_keyboard_repeat_info_delay 12

#define EV_wl_output_scale 3
#define LEN_wl_output_scale 12
#define ATI_wl_output_scale_factor 8

#define EV_xdg_wm_base_ping 0
#define LEN_xdg_wm_base_ping 12
#define AT_xdg_wm_base_ping_serial 8

#define EV_xdg_surface_configure 0
#define LEN_xdg_surface_configure 12
#define AT_xdg_surface_configure_serial 8

#define EV_xdg_toplevel_configure 0
#define LEN_xdg_toplevel_configure 20
#define ATI_xdg_toplevel_configure_width 8
#define ATI_xdg_toplevel_configure_height 12

#define EV_xdg_toplevel_close 1

#define EV_zxdg_toplevel_decoration_v1_configure 0
#define LEN_zxdg_toplevel_decoration_v1_configure 12
#define AT_zxdg_toplevel_decoration_v1_configure_mode 8

#define EV_wp_fractional_scale_v1_preferred_scale 0
#define LEN_wp_fractional_scale_v1_preferred_scale 12
#define AT_wp_fractional_scale_v1_preferred_scale_scale 8

#define EV_zwp_tablet_seat_v2_tablet_added 0
#define LEN_zwp_tablet_seat_v2_tablet_added 12
#define AT_zwp_tablet_seat_v2_tablet_added_id 8

#define EV_zwp_tablet_seat_v2_tool_added 1
#define LEN_zwp_tablet_seat_v2_tool_added 12
#define AT_zwp_tablet_seat_v2_tool_added_id 8

#define EV_zwp_tablet_seat_v2_pad_added 2
#define LEN_zwp_tablet_seat_v2_pad_added 12
#define AT_zwp_tablet_seat_v2_pad_added_id 8

#define EV_zwp_tablet_v2_removed 4

#define EV_zwp_tablet_pad_v2_removed 7

#define EV_zwp_tablet_tool_v2_type 0
#define LEN_zwp_tablet_tool_v2_type 12
#define AT_zwp_tablet_tool_v2_type_tool_type 8

#define EV_zwp_tablet_tool_v2_capability 3
#define LEN_zwp_tablet_tool_v2_capability 12
#define AT_zwp_tablet_tool_v2_capability_capability 8

#define EV_zwp_tablet_tool_v2_removed 5

#define EV_zwp_tablet_tool_v2_proximity_in 6
#define LEN_zwp_tablet_tool_v2_proximity_in 20
#define AT_zwp_tablet_tool_v2_proximity_in_serial 8

#define EV_zwp_tablet_tool_v2_proximity_out 7

#define EV_zwp_tablet_tool_v2_down 8

#define EV_zwp_tablet_tool_v2_up 9

#define EV_zwp_tablet_tool_v2_motion 10
#define LEN_zwp_tablet_tool_v2_motion 16
#define ATF_zwp_tablet_tool_v2_motion_x 8
#define ATF_zwp_tablet_tool_v2_motion_y 12

#define EV_zwp_tablet_tool_v2_pressure 11
#define LEN_zwp_tablet_tool_v2_pressure 12
#define AT_zwp_tablet_tool_v2_pressure_pressure 8

#define EV_zwp_tablet_tool_v2_button 17
#define LEN_zwp_tablet_tool_v2_button 20
#define AT_zwp_tablet_tool_v2_button_button 12
#define AT_zwp_tablet_tool_v2_button_state 16

#define EV_zwp_tablet_tool_v2_frame 18
#define LEN_zwp_tablet_tool_v2_frame 12
#define AT_zwp_tablet_tool_v2_frame_time 8

#define EV_zwp_linux_buffer_params_v1_failed 1

#define EV_zwp_linux_dmabuf_feedback_v1_done 0

#define EV_zwp_linux_dmabuf_feedback_v1_format_table 1
#define LEN_zwp_linux_dmabuf_feedback_v1_format_table 12
#define AT_zwp_linux_dmabuf_feedback_v1_format_table_size 8

#define EV_zwp_linux_dmabuf_feedback_v1_main_device 2
#define LEN_zwp_linux_dmabuf_feedback_v1_main_device 12
#define AT_zwp_linux_dmabuf_feedback_v1_main_device_device 8

#define EV_zwp_linux_dmabuf_feedback_v1_tranche_formats 5
#define LEN_zwp_linux_dmabuf_feedback_v1_tranche_formats 12
#define AT_zwp_linux_dmabuf_feedback_v1_tranche_formats_indices 8

#define EN_wl_shm_format_xrgb8888 1u
#define EN_wl_shm_format_argb8888 0u
#define EN_wl_seat_capability_pointer 1u
#define EN_wl_seat_capability_keyboard 2u
#define EN_wl_pointer_button_state_pressed 1u
#define EN_wl_pointer_axis_vertical_scroll 0u
#define EN_wl_keyboard_keymap_format_xkb_v1 1u
#define EN_wl_keyboard_key_state_pressed 1u
#define EN_wl_keyboard_key_state_released 0u
#define EN_zxdg_toplevel_decoration_v1_mode_server_side 2u
#define EN_zwp_tablet_tool_v2_type_eraser 321u
#define EN_zwp_tablet_tool_v2_capability_pressure 2u
#define EN_zwp_tablet_tool_v2_button_state_pressed 1u

// Linux tus numaralari (linux/input-event-codes.h; wl_pointer.button ve zwp_tablet_tool_v2.button bunlari tasir).
#define BTN_LEFT 272u
#define BTN_RIGHT 273u
#define BTN_MIDDLE 274u
#define BTN_STYLUS 331u
#define BTN_STYLUS2 332u

// Cekirdegin piksel bicimi ve "duzen belirtilmedi" degeri (drm/drm_fourcc.h; 64 bitlik deger ust ve alt sozcuk olarak).
#define DRM_FORMAT_XRGB8888 875713112u
#define DRM_FORMAT_MOD_INVALID_HI 16777215u
#define DRM_FORMAT_MOD_INVALID_LO 4294967295u
