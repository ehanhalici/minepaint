/* tests/wayland/weston_seat.c: weston eklentisi (yalniz test). Ekransiz (headless) weston'in girdi aygiti yoktur; minepaint wl_seat
 * ister. Fareli ve klavyeli bir koltuk bildirir, olay uretmez. libweston basliklari gerekmesin diye yalniz uc islev bildirilir;
 * struct weston_seat'in boyu bilinmediginden yeri bolca ayrilir. */
extern void weston_seat_init(void *seat, void *compositor, const char *name);
extern int weston_seat_init_pointer(void *seat);
extern int weston_seat_init_keyboard(void *seat, void *keymap);

static _Alignas(16) char seat[1 << 16];

__attribute__((visibility("default"))) int wet_module_init(void *compositor, int *argc, char *argv[])
{
    (void)argc;
    (void)argv;
    weston_seat_init(seat, compositor, "test");
    if (weston_seat_init_pointer(seat) < 0)
        return -1;
    return weston_seat_init_keyboard(seat, 0);
}
