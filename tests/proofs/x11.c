/* tests/proofs/x11.c
   src/x11/event.cats, src/x11/xi2_raw.cats, src/window/driver.cats (kaynagin kendisi; cprelude.h icerir). Xlib/XI2
   islevleri govdesizdir (CBMC belirlenimsiz sonuc; run.sh yalniz manifestte adi yazili olanlara izin verir). Xlib'in
   bellek temsili burada kurulur; X sunucusunun sozlesmesi (dizi uzunluklari, protokol alan genislikleri) her biri
   tek bir MP_ASSUME_EXTERNAL satiridir ve guvenilen kisim tam olarak o satirlardir. */
#include "proof.h"
#include <X11/extensions/XInput2.h>

/* --- Xlib / XI2 / GLX sozlesme modelleri: on kosul (gecerli isaretci, tampon boyu) iddia edilir, sonuc
   belirlenimsizdir, yalniz belgelenen cikti parametreleri yazilir. Donus degerleri adaptorlerde bilgi tasimaz
   (G26) ya da ATS tarafinda ayristirilir. */
#define DPY_OK(d) MP_CHECK((d) != NULL, "Xlib: Display NULL degil")
KeySym XLookupKeysym(XKeyEvent *ev, int idx) {
  MP_CHECK(__CPROVER_r_ok(ev, sizeof *ev) && idx == 0, "XLookupKeysym: olay okunabilir");
  return nondet_ulong();
}
Colormap XCreateColormap(Display *d, Window w, Visual *v, int alloc) {
  (void)w, (void)v, (void)alloc;
  DPY_OK(d);
  return nondet_ulong();
}
Window XCreateWindow(Display *d, Window p, int x, int y, unsigned int w, unsigned int h, unsigned int bw, int depth,
                     unsigned int cls, Visual *v, unsigned long mask, XSetWindowAttributes *swa) {
  (void)p, (void)x, (void)y, (void)w, (void)h, (void)bw, (void)depth, (void)cls, (void)v, (void)mask;
  DPY_OK(d);
  MP_CHECK(__CPROVER_r_ok(swa, sizeof *swa), "XCreateWindow: swa okunabilir");
  return nondet_ulong();
}
int glXMakeCurrent(Display *d, GLXDrawable dr, GLXContext c) { (void)dr, (void)c; DPY_OK(d); return nondet_int(); }
int XStoreName(Display *d, Window w, const char *n) { (void)w; DPY_OK(d); MP_CHECK(n != NULL, "ad"); return 1; }
int XFreeCursor(Display *d, Cursor c) { (void)c; DPY_OK(d); return 1; }
int XNextEvent(Display *d, XEvent *ev) {
  DPY_OK(d);
  MP_CHECK(__CPROVER_w_ok(ev, sizeof *ev), "XNextEvent: sizeof(XEvent) yazilabilir");
  ev->type = nondet_int();
  return 0;
}
int XPeekEvent(Display *d, XEvent *ev) {
  DPY_OK(d);
  MP_CHECK(__CPROVER_w_ok(ev, sizeof *ev), "XPeekEvent: sizeof(XEvent) yazilabilir");
  ev->type = nondet_int();
  return 1;
}
int XFree(void *p) { (void)p; return 1; }
Display *XOpenDisplay(const char *n) { (void)n; return NULL; }
int XMapWindow(Display *d, Window w) { (void)w; DPY_OK(d); return 1; }
int XDefineCursor(Display *d, Window w, Cursor c) { (void)w, (void)c; DPY_OK(d); return 1; }
int XDestroyWindow(Display *d, Window w) { (void)w; DPY_OK(d); return 1; }
int XCloseDisplay(Display *d) { DPY_OK(d); return 0; }
int XGetEventData(Display *d, XGenericEventCookie *c) {
  (void)d;
  MP_CHECK(__CPROVER_w_ok(c, sizeof *c), "XGetEventData: cookie yazilabilir");
  return nondet_int();
}
void XFreeEventData(Display *d, XGenericEventCookie *c) {
  (void)d;
  MP_CHECK(__CPROVER_w_ok(c, sizeof *c), "XFreeEventData: cookie yazilabilir");
}
int XQueryExtension(Display *d, const char *name, int *op, int *ev, int *err) {
  DPY_OK(d);
  MP_CHECK(name != NULL && __CPROVER_w_ok(op, sizeof *op) && __CPROVER_w_ok(ev, sizeof *ev) &&
               __CPROVER_w_ok(err, sizeof *err),
           "XQueryExtension: cikti isaretcileri");
  *op = nondet_int(), *ev = nondet_int(), *err = nondet_int();
  return nondet_int();
}
int XIQueryVersion(Display *d, int *maj, int *min) {
  DPY_OK(d);
  MP_CHECK(__CPROVER_w_ok(maj, sizeof *maj) && __CPROVER_w_ok(min, sizeof *min), "XIQueryVersion: inout");
  *maj = nondet_int(), *min = nondet_int();
  return nondet_int();
}
int XISelectEvents(Display *d, Window w, XIEventMask *m, int n) {
  (void)w;
  DPY_OK(d);
  MP_CHECK(n == 1 && __CPROVER_r_ok(m, sizeof *m) && m->mask_len >= 0 &&
               __CPROVER_r_ok(m->mask, (size_t)m->mask_len),
           "XISelectEvents: maske mask_len bayt okunabilir");
  return nondet_int();
}
XIDeviceInfo *XIQueryDevice(Display *d, int id, int *n) {
  (void)id;
  DPY_OK(d);
  MP_CHECK(__CPROVER_w_ok(n, sizeof *n), "XIQueryDevice: sayi cikti");
  *n = nondet_int();
  return NULL;
}
void XIFreeDeviceInfo(XIDeviceInfo *info) { MP_CHECK(info != NULL, "XIFreeDeviceInfo: NULL degil"); }

/* XEvBuf: Buf(KIND_XEV, 256) (src/sys/buf.sats; sizeof(XEvent) <= 256 cprelude.h'de derleme zamaninda). Icerik
   belirlenimsiz: her bayt deseni. */
static void *xev_buf(void) {
  void *e = malloc(256);
  __CPROVER_assume(e != NULL);
  return e;
}

/* Display: XOpenDisplay'in NULL olmayan donusu. Xlib sozlesmesi: screens dizisi nscreens elemanli ve
   0 <= default_screen < nscreens (SINIR: nscreens <= 2). */
static Display *x_display(void) {
  _XPrivDisplay d = malloc(sizeof *d);
  __CPROVER_assume(d != NULL);
  int ns = nondet_int();
  MP_ASSUME_EXTERNAL(ns >= 1 && ns <= 2 && d->default_screen >= 0 && d->default_screen < ns);
  d->nscreens = ns;
  d->screens = malloc((size_t)ns * sizeof(Screen));
  __CPROVER_assume(d->screens != NULL);
  return (Display *)d;
}

/* --- event.cats alan okuyuculari --- */
void p_event_readers(void) {
  void *e = xev_buf();
  XEvent *x = (XEvent *)e;
  /* X protokolu: buton numarasi CARD8 (Xlib: xbutton.button = u.u.detail); ClientMessage atomu CARD32 (Xlib long'a
     sifir genisletir). Bu iki satir okuyucularin daraltma donusumlerinin deger koruyan oldugu araliktir. */
  MP_ASSUME_EXTERNAL(x->xbutton.button <= 255u);
  MP_ASSUME_EXTERNAL(x->xclient.data.l[0] >= 0 && x->xclient.data.l[0] <= 0xffffffffL);
  int t = mp_xevent_type(e);
  int w = mp_xevent_config_w(e), h = mp_xevent_config_h(e);
  unsigned long atom = mp_xevent_client_atom(e);
  unsigned long kt = mp_xevent_key_time(e);
  unsigned long ks = mp_xevent_keysym(e);
  int bx = mp_xevent_btn_x(e), by = mp_xevent_btn_y(e), bb = mp_xevent_btn_button(e);
  int mx = mp_xevent_motion_x(e), my = mp_xevent_motion_y(e);
  unsigned ms = mp_xevent_motion_state(e);
  MP_CHECK(t == x->type && w == x->xconfigure.width && h == x->xconfigure.height, "okuyucular alanin degeri");
  MP_CHECK(atom == (unsigned long)x->xclient.data.l[0] && atom <= 0xffffffffUL, "atom deger koruyan, CARD32");
  MP_CHECK(kt == x->xkey.time && ms == x->xmotion.state, "zaman/durum alan degeri");
  MP_CHECK(bb >= 0 && bb <= 255 && (unsigned)bb == x->xbutton.button, "buton deger koruyan [0, 255]");
  MP_CHECK(bx == x->xbutton.x && by == x->xbutton.y && mx == x->xmotion.x && my == x->xmotion.y, "konum alanlari");
  (void)ks;
  MP_END();
}

void p_event_adapters(void) {
  Display *d = x_display();
  void *swa = malloc(256), *hints = malloc(256); /* SwaBuf / HintsBuf: Buf(k, 256) */
  __CPROVER_assume(swa != NULL && hints != NULL);
  XVisualInfo *vi = malloc(sizeof *vi);
  __CPROVER_assume(vi != NULL);
  void *ev = xev_buf();
  int s = mp_x_default_screen(d);
  MP_CHECK(s >= 0 && s < ((_XPrivDisplay)d)->nscreens, "DefaultScreen gecerli ekran");
  unsigned long root = mp_x_root_window(d, s);
  (void)mp_x_create_colormap(d, root, vi);
  (void)mp_x_create_window(d, root, nondet_uint(), nondet_uint(), vi, nondet_ulong(), swa);
  (void)mp_glx_release(d);
  mp_x_store_name(d, root, "minepaint");
  mp_x_free_cursor(d, nondet_ulong());
  mp_x_next_event(d, ev);
  mp_x_peek_event(d, ev);
  mp_x_free(NULL);
  mp_swa_set(swa, nondet_ulong(), nondet_long());
  mp_hints_set_min(hints, nondet_int(), nondet_int());
  (void)mp_x_open_display();
  mp_x_map_window(d, root);
  mp_x_define_cursor(d, root, nondet_ulong());
  mp_x_destroy_window(d, root);
  mp_x_close_display(d);
  MP_END();
}

/* --- xi2_raw.cats --- */
#define NDEV_MAX 2
#define NCLS_MAX 2

/* XIQueryDevice sonucu: ndev elemanli XIDeviceInfo dizisi; her aygitin classes dizisi num_classes elemanli, her sinif
   nesnesi kendi turunun boyunda (XIValuatorClass ise XIValuatorClassInfo). SINIR: ndev, num_classes <= 2. */
static XIDeviceInfo *xi_devices(int *ndev_out) {
  int ndev = nondet_int();
  MP_ASSUME_EXTERNAL(ndev >= 0 && ndev <= NDEV_MAX);
  XIDeviceInfo *devs = malloc((size_t)(ndev > 0 ? ndev : 1) * sizeof(XIDeviceInfo));
  __CPROVER_assume(devs != NULL);
  for (int i = 0; i < ndev; i++) {
    int nc = nondet_int();
    MP_ASSUME_EXTERNAL(nc >= 0 && nc <= NCLS_MAX);
    devs[i].num_classes = nc;
    devs[i].classes = nondet_bool() ? NULL : malloc((size_t)(nc > 0 ? nc : 1) * sizeof(XIAnyClassInfo *));
    devs[i].name = nondet_bool() ? NULL : "Wacom Pen stylus";
    if (devs[i].classes)
      for (int c = 0; c < nc; c++) {
        int ty = nondet_int();
        XIAnyClassInfo *ci = malloc(ty == XIValuatorClass ? sizeof(XIValuatorClassInfo) : sizeof(XIAnyClassInfo));
        __CPROVER_assume(ci != NULL);
        ci->type = ty;
        devs[i].classes[c] = ci;
      }
  }
  *ndev_out = ndev;
  return devs;
}

void p_xi2_devices(void) {
  int ndev;
  XIDeviceInfo *devs = xi_devices(&ndev);
  int idx = nondet_int(), cls = nondet_int();
  /* ATS cagiran (x11/xi2.dats xi2_inspect_devs_loop): 0 <= idx < ndevs (dongu indeksi, tipte i < m = ndevs). */
  MP_ASSUME_TYPE(idx >= 0 && idx < ndev);
  (void)xi2_device_id(devs, idx);
  (void)xi2_device_is_master(devs, idx);
  MP_CHECK(xi2_device_name(devs, idx) != NULL, "aygit adi NULL degil");
  int nc = xi2_device_num_classes(devs, idx);
  int ty = xi2_device_class_type(devs, idx, cls); /* sinif indeksi C'de num_classes ile sinirli */
  /* Valuator okuyuculari yalniz tur XIValuatorClass iken cagrilir (xi2.dats xi2_inspect_class: tur denetimi once). */
  if (ty == XIValuatorClass) {
    (void)xi2_device_class_val_axis(devs, idx, cls);
    (void)xi2_device_class_val_min(devs, idx, cls);
    (void)xi2_device_class_val_max(devs, idx, cls);
    char *label = malloc(128); /* st.label: Text(XI2_LABEL_CAP = 128) */
    __CPROVER_assume(label != NULL);
    int r = xi2_device_class_val_label(NULL, devs, idx, cls, label, 128);
    MP_CHECK(r == 0 || label[127] == 0, "etiket NUL ile biter");
  }
  (void)nc;
  xi2_free_devices(devs);
  MP_END();
}

/* XGetAtomName sozlesmesi: NULL ya da NUL ile biten dize (SINIR: <= 4 bayt nesne). */
char *XGetAtomName(Display *d, Atom a) {
  (void)d, (void)a;
  if (nondet_bool()) return NULL;
  size_t n = nondet_size_t();
  __CPROVER_assume(n >= 1 && n <= 4);
  char *s = malloc(n);
  __CPROVER_assume(s != NULL);
  s[n - 1] = 0;
  return s;
}

static int popcount_bytes(const unsigned char *m, int len) {
  int c = 0;
  for (int i = 0; i < len; i++)
    for (int b = 0; b < 8; b++) c += (m[i] >> b) & 1;
  return c;
}

#define MASK_MAX 2
void p_xi2_raw(void) {
  void *ev = xev_buf();
  XIRawEvent *raw = malloc(sizeof *raw);
  __CPROVER_assume(raw != NULL);
  int len = nondet_int();
  MP_ASSUME_EXTERNAL(len >= 0 && len <= MASK_MAX); /* SINIR: maske <= 2 bayt (ATS tarafi [0, 262140] ayristirir) */
  raw->valuators.mask_len = len;
  raw->valuators.mask = nondet_bool() ? NULL : malloc(len > 0 ? (size_t)len : 1);
  int nv = raw->valuators.mask ? popcount_bytes(raw->valuators.mask, len) : 0;
  /* X sunucusu sozlesmesi (TEK guvenilen satir): values ve raw_values dizileri maskedeki kurulu bit sayisi kadar
     double tasir (ATS xi2_axis count_below ayni sayiyi hesaplar ve nval olarak verir). */
  raw->valuators.values = nondet_bool() ? NULL : malloc((size_t)(nv > 0 ? nv : 1) * sizeof(double));
  raw->raw_values = nondet_bool() ? NULL : malloc((size_t)(nv > 0 ? nv : 1) * sizeof(double));
  ((XEvent *)ev)->xcookie.data = raw;
  void *data = xi2_cookie_data(ev);
  MP_CHECK(data == raw, "cookie data");
  (void)xi2_cookie_extension(ev);
  (void)xi2_cookie_evtype(ev);
  (void)xi2_cookie_get_data(NULL, ev);
  xi2_cookie_free_data(NULL, ev);
  (void)xi2_raw_deviceid(data);
  int ml = xi2_raw_mask_len(data);
  MP_CHECK(ml == (raw->valuators.mask ? len : 0), "mask_len");
  int i = nondet_int();
  int byte = xi2_raw_mask_byte(data, i); /* her i: C korumasi mask_len */
  MP_CHECK(byte >= 0 && byte <= 255, "maske bayti [0, 255]");
  (void)xi2_raw_has_values(data);
  (void)xi2_raw_has_raw_values(data);
  int idx = nondet_int();
  (void)xi2_raw_value_at(data, idx, nv); /* nval = popcount (ATS); idx her int */
  (void)xi2_raw_rawvalue_at(data, idx, nv);
  MP_CHECK(xi2_raw_mask_len(NULL) == 0 && xi2_raw_value_at(NULL, 0, 1) == 0.0, "NULL veri");
  MP_END();
}

void p_xi2_setup(void) {
  Display *d = x_display();
  int op;
  (void)xi2_query_extension(d, &op);
  (void)xi2_query_version(d, 2, 2);
  (void)xi2_select_root_events(d); /* yerel maske dizisi: XISetMask yazimlari sinir icinde */
  int n;
  void *devs = xi2_query_devices(d, &n);
  xi2_free_devices(devs);
  MP_END();
}

/* --- driver.cats: kare dongusu. Adim islevi belirlenimsiz 0/1 dondurur; dongu govdesi UB icermez. Sonlanma
   ilkesel olarak ispatlanamaz (kullanici cikana kadar doner): ispat N kare ile SINIRLIDIR ve sinir asiminda
   --unwinding-assertions'in BASARISIZ olmamasi icin adim N. karede 0 doner. */
static int steps_left;
int minepaint_app_step(void *world) {
  MP_CHECK(world != NULL, "dunya kutusu odunc (NULL degil)");
  if (steps_left <= 0) return 0;
  steps_left -= 1;
  return nondet_bool();
}
void p_driver(void) {
  int w;
  steps_left = 3;
  mp_app_drive(&w);
  MP_END();
}
