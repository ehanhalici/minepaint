/* tests/x11/xi2_harness.c
 * XI2 kalem yolu deterministik kosum takimi (scripts/xi2_tests.sh derler ve kosar).
 *
 * GERCEK birimler baglanir: src/x11/xi2.dats, src/x11/xi2_axis.dats, src/x11/xlib_copy.dats (tek memcpy okuma
 * baglamasi), src/window/input.dats (+ sys/libc, effect_root, airlock, text_io). src/ altinda XI2 icin elle
 * yazilmis C yoktur: Xlib/XI2 islevleri ATS'ten dogrudan baglanir. Sahte olan YALNIZ X kutuphanesidir: libX11/libXi
 * BAGLANMAZ; ATS'in cagirdigi XQueryExtension, XIQueryVersion, XISelectEvents, XDefaultRootWindow, XIQueryDevice,
 * XIFreeDeviceInfo, XGetAtomName, XFree, XGetEventData, XFreeEventData bu dosyada tanimlidir (baglama zamani ikamesi).
 * Sahte X, gercek Xlib/XI2 yapilarini (XIDeviceInfo, XIValuatorClassInfo, XIRawEvent, XGenericEventCookie) test
 * tablolarindan heap'te kurar ve serbest birakir; ASan altinda serbest birakilmis veri okunursa surec durur.
 *
 * Her iddia `ok   ...` ya da `FAIL ...` satiri yazar; stderr (log_error) her senaryo icin gecici dosyaya
 * yakalanir ve `reason`/`fallback` simgeleri sayilarak denetlenir. Cikis kodu: FAIL sayisi > 0 ise 1.
 * XI2_DL_XI2 / XI2_DL_INPUT: patsopt'un urettigi dynload onekleri (betik uretilen C'den okur, -D ile verir).
 */
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <X11/Xlib.h>
#include <X11/extensions/XInput2.h>

#ifndef XI2_DL_XI2
#error "XI2_DL_XI2 tanimli degil (scripts/xi2_tests.sh verir)"
#endif
#ifndef XI2_DL_INPUT
#error "XI2_DL_INPUT tanimli degil (scripts/xi2_tests.sh verir)"
#endif

#define MP_CAT2(a, b) a##b
#define MP_CAT(a, b) MP_CAT2(a, b)

/* ATS dynload (ATSdynloadflag_init karsiligi: bayrak tanimi ana birimdedir). */
int MP_CAT(XI2_DL_XI2, _dynloadflag) = 0;
int MP_CAT(XI2_DL_INPUT, _dynloadflag) = 0;
void MP_CAT(XI2_DL_XI2, _dynload)(void);
void MP_CAT(XI2_DL_INPUT, _dynload)(void);

/* GERCEK ATS girisleri (ext#). Kanitlar silinir: C imzasi yalniz degerlerdir. Xi2Init tamamen bos kuruculu
   datatype'tir: 0 Xi2Active, 1 Xi2NoExtension, 2 Xi2OldVersion, 3 Xi2SelectFailed (ATSINSmove_con0).
   XI2 ve girdi durumu dogrusal sahiplidir (G25: surec omurlu global yok): kosum takimi ikisini bir kez acar
   (g_xs, g_inp), tum cagrilara verir ve sonda serbest birakir (m5: ATS ayiricisinda canli blok kalmaz). */
void *xi2_state_new(void);
void xi2_state_free(void *xs);
void *input_state_new(void);
void input_state_free(void *inp);
void *xi2_init(void *dpy, void *xs);
/* Saat ornegi sys/time_units.sats ClockSec = @{clk = double}: patsopt tek alanli kaydi alaninin tipiyle temsil eder
   (ATSSELrecsin), C'de double'dir. CLK yalniz okunurluk icin: argumanin saat tabaninda oldugunu gosterir. */
typedef double ClockSec;
#define CLK(t) ((ClockSec)(t))
int xi2_process_raw_event(void *dpy, void *xev, ClockSec now, void *xs, void *inp);
float input_get_pressure(ClockSec now, void *inp);
int input_is_stylus_active(ClockSec now, void *inp);
int input_is_eraser_active(ClockSec now, void *inp);
void *input_stylus_tip(ClockSec now, void *inp); /* 0 TipNib, 1 TipEraser */
float input_get_default_pressure(void);
static void *g_xs;
static void *g_inp;

/* ------------------------------------------------------------------ iddia altyapisi */
static int g_total, g_fail;

static void check(int cond, const char *fmt, ...) {
  va_list ap;
  g_total++;
  if (!cond) g_fail++;
  printf("%s ", cond ? "ok  " : "FAIL");
  va_start(ap, fmt);
  vprintf(fmt, ap);
  va_end(ap);
  printf("\n");
  fflush(stdout);
}

static int feq(double a, double b) { return fabs(a - b) < 1e-5; }

/* stderr yakalama: log_error ATS stderr_ref'ine (= stderr) yazar. */
static char g_cap[65536];
static int g_saved_fd = -1;
static FILE *g_cap_file;

static void cap_begin(void) {
  fflush(stderr);
  g_cap_file = tmpfile();
  if (!g_cap_file) { perror("tmpfile"); exit(2); }
  g_saved_fd = dup(2);
  dup2(fileno(g_cap_file), 2);
}

static const char *cap_end(void) {
  size_t n;
  fflush(stderr);
  dup2(g_saved_fd, 2);
  close(g_saved_fd);
  rewind(g_cap_file);
  n = fread(g_cap, 1, sizeof(g_cap) - 1, g_cap_file);
  g_cap[n] = 0;
  fclose(g_cap_file);
  return g_cap;
}

static int count_sub(const char *s, const char *needle) {
  int n = 0;
  size_t k = strlen(needle);
  while ((s = strstr(s, needle)) != NULL) { n++; s += k; }
  return n;
}

static int count_lines(const char *s) {
  int n = 0;
  for (; *s; s++) if (*s == '\n') n++;
  return n;
}

/* reason ve fallback simgesinin her biri tam `want` kez. */
static int tok(const char *log, const char *key, const char *val) {
  char pat[160];
  snprintf(pat, sizeof pat, "\"%s\":\"%s\"", key, val);
  return count_sub(log, pat);
}

static void print_log(const char *log) {
  const char *p = log;
  while (*p) {
    const char *e = strchr(p, '\n');
    int len = e ? (int)(e - p) : (int)strlen(p);
    printf("       stderr: %.*s\n", len, p);
    if (!e) break;
    p = e + 1;
  }
}

/* ------------------------------------------------------------------ sahte X sunucusu */
static struct {
  int ext_ok, opcode, ver22_ok, ver20_ok, select_ok;
  int query_null, ndevs_override, use_override;
  int get_data_ok, data_null;
  int xfree_ret0;          /* XFree beklenmeyen 0 dondurur (yine serbest birakir) */
  size_t memcpy_odd_size;  /* bu boyuttaki xlib_copy kopyasi hedef yerine NULL dondurur (0: kapali) */
} fx;

static struct {
  int query_ext, query_version, select, query_devices, free_devices;
  int atom_get, xfree, get_data, get_data_ok, free_data, live_raw;
  int memcpy_odd;
} cnt;

/* Atomlar (valuator etiketleri). */
#define A_ABS_X 101
#define A_ABS_Y 102
#define A_PRESSURE 103
#define A_REL_X 104
#define A_REL_Y 105
#define A_LONG 106

static char g_long_label[200];

static const char *atom_name(Atom a) {
  switch (a) {
  case A_ABS_X: return "Abs X";
  case A_ABS_Y: return "Abs Y";
  case A_PRESSURE: return "Abs Pressure";
  case A_REL_X: return "Rel X";
  case A_REL_Y: return "Rel Y";
  case A_LONG: return g_long_label;
  default: return NULL;
  }
}

typedef struct { int type, number; Atom label; double min, max; } ClassSpec;
typedef struct { int id, use; const char *name; int ncls_reported, ncls; ClassSpec cls[6]; } DevSpec;

static const DevSpec *g_specs;
static int g_nspecs;

#define VAL(n, l, lo, hi) { XIValuatorClass, n, l, lo, hi }
#define BTN { XIButtonClass, 0, 0, 0, 0 }

static XIDeviceInfo *build_devices(void) {
  int i, c;
  XIDeviceInfo *d = calloc((size_t)(g_nspecs > 0 ? g_nspecs : 1), sizeof *d);
  for (i = 0; i < g_nspecs; i++) {
    const DevSpec *s = &g_specs[i];
    d[i].deviceid = s->id;
    d[i].name = strdup(s->name);
    d[i].use = s->use;
    d[i].attachment = 2;
    d[i].enabled = True;
    d[i].num_classes = s->ncls_reported;
    d[i].classes = s->ncls > 0 ? calloc((size_t)s->ncls, sizeof(XIAnyClassInfo *)) : NULL;
    for (c = 0; c < s->ncls; c++) {
      if (s->cls[c].type == XIValuatorClass) {
        XIValuatorClassInfo *v = calloc(1, sizeof *v);
        v->type = XIValuatorClass;
        v->sourceid = s->id;
        v->number = s->cls[c].number;
        v->label = s->cls[c].label;
        v->min = s->cls[c].min;
        v->max = s->cls[c].max;
        v->mode = XIModeAbsolute;
        d[i].classes[c] = (XIAnyClassInfo *)v;
      } else {
        XIButtonClassInfo *b = calloc(1, sizeof *b);
        b->type = XIButtonClass;
        b->sourceid = s->id;
        d[i].classes[c] = (XIAnyClassInfo *)b;
      }
    }
  }
  return d;
}

static int g_last_n;

Bool XQueryExtension(Display *dpy, _Xconst char *name, int *op, int *ev, int *err) {
  (void)dpy; (void)name;
  cnt.query_ext++;
  *op = fx.opcode; *ev = 0; *err = 0;
  return fx.ext_ok ? True : False;
}

Status XIQueryVersion(Display *dpy, int *maj, int *min) {
  (void)dpy;
  cnt.query_version++;
  if (*maj == 2 && *min == 2) return fx.ver22_ok ? Success : BadRequest;
  if (*maj == 2 && *min == 0) return fx.ver20_ok ? Success : BadRequest;
  return BadRequest;
}

Status XISelectEvents(Display *dpy, Window win, XIEventMask *masks, int n) {
  (void)dpy; (void)win; (void)masks; (void)n;
  cnt.select++;
  return fx.select_ok ? Success : BadValue;
}

XIDeviceInfo *XIQueryDevice(Display *dpy, int deviceid, int *ndev) {
  (void)dpy; (void)deviceid;
  cnt.query_devices++;
  if (fx.query_null) { *ndev = 0; return NULL; }
  g_last_n = g_nspecs;
  *ndev = fx.ndevs_override ? fx.ndevs_override : g_nspecs;
  return build_devices();
}

void XIFreeDeviceInfo(XIDeviceInfo *d) {
  int i, c;
  cnt.free_devices++;
  if (!d) return;
  for (i = 0; i < g_last_n; i++) {
    for (c = 0; c < g_specs[i].ncls; c++) free(d[i].classes[c]);
    free(d[i].classes);
    free(d[i].name);
  }
  free(d);
}

char *XGetAtomName(Display *dpy, Atom a) {
  const char *n = atom_name(a);
  (void)dpy;
  if (!n) return NULL;
  cnt.atom_get++;
  return strdup(n);
}

int XFree(void *p) {
  cnt.xfree++;
  free(p);
  return fx.xfree_ret0 ? 0 : 1;
}

/* src/x11/xlib_copy.dats'in TEK memcpy baglamasi: xi2_tests.sh o birimi -Dmemcpy=xi2_test_memcpy ile derler (yalniz o
   birimde; derleyicinin yerlesik memcpy'si donusu hedef sayar, yani CopyOdd yolu yalniz bu adla sinanabilir). Kopya her
   zaman yapilir; fx.memcpy_odd_size boyutundaki kopya ISO C disi bir donus (NULL) verir. */
void *xi2_test_memcpy(void *restrict dst, const void *restrict src, size_t n);
void *xi2_test_memcpy(void *restrict dst, const void *restrict src, size_t n) {
  memcpy(dst, src, n);
  if (fx.memcpy_odd_size != 0 && n == fx.memcpy_odd_size) {
    cnt.memcpy_odd++;
    return NULL;
  }
  return dst;
}

/* Siradaki ham olay (XGetEventData cerezin data alanina heap kopyasini koyar). */
typedef struct {
  int deviceid, mask_len, has_mask, nvals;
  unsigned char mask[4];
  double values[6], raw[6];
  int raw_null, values_null;
} RawSpec;

static RawSpec g_raw;

Bool XGetEventData(Display *dpy, XGenericEventCookie *ck) {
  XIRawEvent *r;
  (void)dpy;
  cnt.get_data++;
  if (!fx.get_data_ok) return False;
  cnt.get_data_ok++;
  if (fx.data_null) { ck->data = NULL; cnt.live_raw++; return True; }
  r = calloc(1, sizeof *r);
  r->type = GenericEvent;
  r->extension = ck->extension;
  r->evtype = ck->evtype;
  r->deviceid = g_raw.deviceid;
  r->sourceid = g_raw.deviceid;
  r->valuators.mask_len = g_raw.mask_len;
  if (g_raw.has_mask) {
    int ml = g_raw.mask_len > 0 ? g_raw.mask_len : 1;
    r->valuators.mask = calloc((size_t)ml, 1);
    memcpy(r->valuators.mask, g_raw.mask, (size_t)(ml < 4 ? ml : 4));
  }
  if (!g_raw.values_null && g_raw.nvals > 0) {
    r->valuators.values = calloc((size_t)g_raw.nvals, sizeof(double));
    memcpy(r->valuators.values, g_raw.values, (size_t)g_raw.nvals * sizeof(double));
  }
  if (!g_raw.raw_null && g_raw.nvals > 0) {
    r->raw_values = calloc((size_t)g_raw.nvals, sizeof(double));
    memcpy(r->raw_values, g_raw.raw, (size_t)g_raw.nvals * sizeof(double));
  }
  ck->data = r;
  cnt.live_raw++;
  return True;
}

void XFreeEventData(Display *dpy, XGenericEventCookie *ck) {
  XIRawEvent *r = ck->data;
  (void)dpy;
  cnt.free_data++;
  cnt.live_raw--;
  if (r) {
    free(r->valuators.mask);
    free(r->valuators.values);
    free(r->raw_values);
    free(r);
  }
  ck->data = NULL;
}

/* DefaultRootWindow(dpy) makrosu Display'in genel (_XPrivDisplay) duzenini okur; ATS libX11'in islev bicimini
   (XDefaultRootWindow, Macros.c) cagirir: sahtesi ayni makroyu kullanir. */
static Screen g_screen;
static union { char pad[4096]; long align; } g_dpy_store;
static Display *g_dpy;

Window XDefaultRootWindow(Display *dpy) { return DefaultRootWindow(dpy); }

static void fake_display_init(void) {
  _XPrivDisplay p = (_XPrivDisplay)(void *)&g_dpy_store;
  memset(&g_dpy_store, 0, sizeof g_dpy_store);
  g_screen.root = 0x1234;
  p->screens = &g_screen;
  p->default_screen = 0;
  p->nscreens = 1;
  g_dpy = (Display *)p;
}

/* ------------------------------------------------------------------ olay surme */
#define OPCODE 131

static double g_now = 100.0;

static int send_event(int extension, int evtype) {
  XEvent ev;
  memset(&ev, 0, sizeof ev);
  ev.xcookie.type = GenericEvent;
  ev.xcookie.extension = extension;
  ev.xcookie.evtype = evtype;
  return xi2_process_raw_event(g_dpy, &ev, CLK(g_now), g_xs, g_inp);
}

static int g_free_mismatch;

/* Ham olay: aygit `dev`, maske baytlari, degerler (raw = values). Olay basina RAW_LIVE tam bir kez serbest. */
static int raw_event(int evtype, int dev, int mask_len, const unsigned char *mask, int nvals, const double *vals) {
  XEvent ev;
  int r, gets = cnt.get_data_ok, frees = cnt.free_data;
  memset(&g_raw, 0, sizeof g_raw);
  g_raw.deviceid = dev;
  g_raw.mask_len = mask_len;
  g_raw.has_mask = mask != NULL;
  if (mask) memcpy(g_raw.mask, mask, 4);
  g_raw.nvals = nvals;
  if (nvals > 0) {
    memcpy(g_raw.values, vals, (size_t)nvals * sizeof(double));
    memcpy(g_raw.raw, vals, (size_t)nvals * sizeof(double));
  }
  memset(&ev, 0, sizeof ev);
  ev.xcookie.type = GenericEvent;
  ev.xcookie.extension = OPCODE;
  ev.xcookie.evtype = evtype;
  g_now += 0.01;
  r = xi2_process_raw_event(g_dpy, &ev, CLK(g_now), g_xs, g_inp);
  if ((cnt.get_data_ok - gets) != (cnt.free_data - frees)) g_free_mismatch++;
  return r;
}

static const unsigned char M_XYP[4] = { 0x07, 0, 0, 0 }; /* eksen 0,1,2 */
static const unsigned char M_XY[4] = { 0x03, 0, 0, 0 };  /* eksen 0,1 (basinc yok) */

static int motion_p(int dev, double p) {
  double v[3] = { 1000.0, 2000.0, p };
  return raw_event(XI_RawMotion, dev, 1, M_XYP, 3, v);
}

static int press_p(int dev, double p) {
  double v[3] = { 1000.0, 2000.0, p };
  return raw_event(XI_RawButtonPress, dev, 1, M_XYP, 3, v);
}

/* Aygit 8 icin normalize p veren ham deger: bildirilen aralik [0, 65535] (aralik olaylarla genislemez, S12). */
#define D8(p) ((p) * 65535.0)

static float P(void) { return input_get_pressure(CLK(g_now), g_inp); }
static int TIP(void) { return (int)(intptr_t)input_stylus_tip(CLK(g_now), g_inp); }

/* ------------------------------------------------------------------ aygit tablolari */
static const DevSpec MAIN_DEVS[] = {
  { 2, XIMasterPointer, "Virtual core pointer", 0, 0, { BTN } },
  { 3, XIMasterKeyboard, "Virtual core keyboard", 0, 0, { BTN } },
  { 4, XISlavePointer, "Virtual core XTEST pointer", 3, 3,
    { BTN, VAL(0, A_REL_X, -1, -1), VAL(1, A_REL_Y, -1, -1) } },
  { 8, XISlavePointer, "Wacom Intuos Pro M Pen stylus", 4, 4,
    { BTN, VAL(0, A_ABS_X, 0, 44800), VAL(1, A_ABS_Y, 0, 29600), VAL(2, A_PRESSURE, 0, 65535) } },
  { 9, XISlavePointer, "Wacom Intuos Pro M Pen eraser", 3, 3,
    { VAL(0, A_ABS_X, 0, 44800), VAL(1, A_ABS_Y, 0, 29600), VAL(2, A_PRESSURE, 0, 2047) } },
  { 10, XISlavePointer, "Logitech USB Optical Mouse", 3, 3,
    { BTN, VAL(0, A_REL_X, -1, -1), VAL(1, A_REL_Y, -1, -1) } },
  { 11, XISlavePointer, "HUION Tablet Pad", 2, 2, { VAL(0, A_ABS_X, 0, 100), VAL(1, A_ABS_Y, 0, 100) } },
  { 12, XISlavePointer, "Generic Pen", -1, 0, { BTN } },
  { 13, XISlavePointer, "XP-Pen Deco 01", 1, 1, { VAL(-1, A_PRESSURE, 0, 8191) } },
  { 14, XISlavePointer, "Sparse Digitizer", 3, 3,
    { VAL(0, A_ABS_X, 0, 100), VAL(9, A_ABS_Y, 0, 100), VAL(10, A_PRESSURE, 100, 1100) } },
  { 15, XISlavePointer, "Flat Range Stylus", 1, 1, { VAL(2, A_PRESSURE, 500, 500) } },
  { 17, XISlavePointer, "Pen Mouse", 1, 1, { VAL(2, A_PRESSURE, 0, 1000) } },
  { 18, XISlavePointer, "Long Label Stylus", 1, 1, { VAL(2, A_LONG, 0, 1000) } },
  { 19, XISlavePointer, "Unlabelled Stylus", 1, 1, { VAL(2, None, 0, 1000) } },
  { 200, XISlavePointer, "Far Away Pen", 1, 1, { VAL(2, A_PRESSURE, 0, 1000) } },
};
#define NMAIN ((int)(sizeof MAIN_DEVS / sizeof MAIN_DEVS[0]))

static const DevSpec EDGE_DEVS[] = {
  { 127, XISlavePointer, "Edge Pen", 1, 1, { VAL(2, A_PRESSURE, 0, 100) } },
  { 128, XISlavePointer, "Over Pen", 1, 1, { VAL(2, A_PRESSURE, 0, 100) } },
  { -4, XISlavePointer, "Negative Pen", 1, 1, { VAL(2, A_PRESSURE, 0, 100) } },
};

/* CARD16 ust siniri (65535) asan sayilar: gercek X sunucusu uretemez; kabuk tipli retle reddeder (x11/xi2_pure.sats
   xi2_card16_try). Bildirilen sinif sayisi 70000 ama dizide 1 sinif var: kabul edilseydi okuyucu dizi disina okurdu. */
static const DevSpec RANGE_DEVS[] = {
  { 8, XISlavePointer, "Wacom Intuos Pro M Pen stylus", 4, 4,
    { BTN, VAL(0, A_ABS_X, 0, 44800), VAL(1, A_ABS_Y, 0, 29600), VAL(2, A_PRESSURE, 0, 65535) } },
  { 60, XISlavePointer, "Huge Class Pen", 70000, 1, { VAL(2, A_PRESSURE, 0, 100) } },
  { 61, XISlavePointer, "Huge Axis Pen", 1, 1, { VAL(70000, A_PRESSURE, 0, 100) } },
};

static void use_devs(const DevSpec *d, int n) { g_specs = d; g_nspecs = n; }

static void fx_reset_ok(void) {
  memset(&fx, 0, sizeof fx);
  fx.ext_ok = 1; fx.opcode = OPCODE; fx.ver22_ok = 1; fx.ver20_ok = 1; fx.select_ok = 1;
  fx.get_data_ok = 1;
}

/* Ana tablonun tarama retleri: tam 3 satir (aralik disi kimlik, negatif sinif sayisi, negatif eksen no). */
static int main_scan_log_ok(const char *log, int times) {
  return tok(log, "reason", "device_id_out_of_range") == times && tok(log, "fallback", "device_ignored") == times
      && tok(log, "reason", "negative_class_count") == times && tok(log, "fallback", "no_valuators") == times
      && tok(log, "reason", "negative_axis_number") == times && tok(log, "fallback", "default_pressure") == times
      && count_lines(log) == 3 * times;
}

int main(void) {
  const char *log;
  void *r;
  int q0, i, ok;

  MP_CAT(XI2_DL_INPUT, _dynload)();
  MP_CAT(XI2_DL_XI2, _dynload)();
  g_xs = xi2_state_new();
  g_inp = input_state_new();
  fake_display_init();
  memset(g_long_label, 'A', 150);
  memcpy(g_long_label + 150, " Pressure", 10); /* 159 bayt: 128'lik etiket tamponuna sigmaz */

  /* ---------------------------------------------------------------- (i) kurulum sonuclari */
  use_devs(MAIN_DEVS, NMAIN);
  fx_reset_ok(); fx.ext_ok = 0;
  cap_begin(); r = xi2_init(g_dpy, g_xs); log = cap_end();
  check((intptr_t)r == 1 && cnt.query_devices == 0 && count_lines(log) == 0,
        "(i1) uzanti yok: xi2_init=%ld (1=Xi2NoExtension), XIQueryDevice=%d, stderr %d satir",
        (long)(intptr_t)r, cnt.query_devices, count_lines(log));

  fx_reset_ok(); fx.ver22_ok = 0; fx.ver20_ok = 0;
  q0 = cnt.query_version;
  cap_begin(); r = xi2_init(g_dpy, g_xs); log = cap_end();
  check((intptr_t)r == 2 && cnt.query_version - q0 == 2 && cnt.query_devices == 0,
        "(i2) surum < 2.0: xi2_init=%ld (2=Xi2OldVersion), XIQueryVersion %d kez (2.2 sonra 2.0)",
        (long)(intptr_t)r, cnt.query_version - q0);

  fx_reset_ok(); fx.select_ok = 0;
  cap_begin(); r = xi2_init(g_dpy, g_xs); log = cap_end();
  check((intptr_t)r == 3 && cnt.query_devices == 1 && cnt.free_devices == 1 && main_scan_log_ok(log, 1),
        "(i3) XISelectEvents basarisiz: xi2_init=%ld (3=Xi2SelectFailed); aygitlar yine tarandi (sorgu %d, serbest %d)",
        (long)(intptr_t)r, cnt.query_devices, cnt.free_devices);

  /* ---------------------------------------------------------------- (s) aygit taramasi */
  fx_reset_ok(); fx.ver22_ok = 0; /* 2.2 yok, 2.0 var -> yine etkin */
  q0 = cnt.query_devices;
  cap_begin(); r = xi2_init(g_dpy, g_xs); log = cap_end();
  check((intptr_t)r == 0, "(s1) 2.0 sunucu: xi2_init=%ld (0=Xi2Active)", (long)(intptr_t)r);
  ok = main_scan_log_ok(log, 1);
  check(ok, "(s2) tarama retleri tam birer kez: device_id_out_of_range/device_ignored (id 200), "
            "negative_class_count/no_valuators (\"Generic Pen\"), negative_axis_number/default_pressure "
            "(\"XP-Pen Deco 01\"); stderr %d satir", count_lines(log));
  print_log(log);
  check(cnt.query_devices - q0 == 1 && cnt.free_devices == cnt.query_devices,
        "(s3) aygit listesi tarama basina bir kez serbest (XIQueryDevice=%d, XIFreeDeviceInfo=%d)",
        cnt.query_devices, cnt.free_devices);
  check(cnt.atom_get == cnt.xfree && cnt.atom_get > 0,
        "(s4) etiket atom adlari dengede (XGetAtomName=%d, XFree=%d)", cnt.atom_get, cnt.xfree);

  /* ---------------------------------------------------------------- (e) ham olaylar */
  cap_begin();
  /* kalem (id 8, basinc ekseni 2, 0..65535) */
  i = motion_p(8, 32767.5);
  check(i == 1 && feq(P(), 0.5f) && input_is_stylus_active(CLK(g_now), g_inp) && !input_is_eraser_active(CLK(g_now), g_inp) && TIP() == 0,
        "(e1) kalem orta basinc: 32767.5/65535 -> p=%.6f, kalem etkin, silgi degil, uc=Nib", P());
  motion_p(8, 0.0);
  check(feq(P(), 0.01f), "(e2) kalem min (0) hareket: norm 0 -> input tabani 0.01 (p=%.6f)", P());
  press_p(8, 0.0);
  check(feq(P(), 0.05f), "(e3) RawButtonPress basinc 0: 0.05 basma tabani (p=%.6f)", P());
  press_p(8, 65535.0 * 0.02);
  check(feq(P(), 0.05f), "(e4) RawButtonPress basinc 0.02: 0.05'e yukseltildi (p=%.6f)", P());
  press_p(8, 65535.0 * 0.3);
  check(feq(P(), 0.3f), "(e5) RawButtonPress basinc 0.3: taban uygulanmadi (p=%.6f)", P());
  motion_p(8, 65535.0);
  check(feq(P(), 1.0f), "(e6) kalem max: p=%.6f", P());
  motion_p(8, 131070.0);
  check(feq(P(), 1.0f), "(e7) aralik ustu 131070: p=%.6f (1.0'a doyar; aralik genislemez, S12)", P());
  motion_p(8, 32767.5);
  check(feq(P(), 0.5f), "(e8) aralik disi ornekten sonra bildirilen aralik [0, 65535] gecerli: 32767.5 -> p=%.6f (0.5)", P());
  raw_event(XI_RawMotion, 8, 1, M_XY, 2, (const double[]){ 1.0, 2.0 });
  check(feq(P(), 0.5f), "(e9) maskede basinc yok: son deger korundu (p=%.6f)", P());
  motion_p(8, -100.0);
  check(feq(P(), 0.01f), "(e10) aralik alti -100: norm 0'a doyar -> 0.01 (p=%.6f); aralik genislemez", P());
  motion_p(8, 65485.0);
  check(feq(P(), 65485.0 / 65535.0),
        "(e11) [0, 65535] araliginda 65485 -> p=%.6f (beklenen %.6f)", P(), 65485.0 / 65535.0);
  {
    /* deger 0 ama raw_values > 0: axis_value ham degere duser (xi2_axis.dats axis_value). */
    memset(&g_raw, 0, sizeof g_raw);
    double v[3] = { 1, 2, 0.0 };
    XEvent ev;
    g_raw.deviceid = 8; g_raw.mask_len = 1; g_raw.has_mask = 1; memcpy(g_raw.mask, M_XYP, 4);
    g_raw.nvals = 3; memcpy(g_raw.values, v, sizeof v);
    g_raw.raw[0] = 1; g_raw.raw[1] = 2; g_raw.raw[2] = 65485.0;
    memset(&ev, 0, sizeof ev);
    ev.xcookie.type = GenericEvent; ev.xcookie.extension = OPCODE; ev.xcookie.evtype = XI_RawMotion;
    g_now += 0.01;
    xi2_process_raw_event(g_dpy, &ev, CLK(g_now), g_xs, g_inp);
    check(feq(P(), 65485.0 / 65535.0),
          "(e12) values[2]=0, raw_values[2]=65485: ham degere dusuldu (p=%.6f)", P());
  }
  /* silgi (id 9, 0..2047) */
  motion_p(9, 1023.5);
  check(feq(P(), 0.5f) && input_is_eraser_active(CLK(g_now), g_inp) && input_is_stylus_active(CLK(g_now), g_inp) && TIP() == 1,
        "(e13) silgi: p=%.6f, silgi etkin, uc=Eraser (input_stylus_tip=%d)", P(), TIP());
  motion_p(10, 30000.0);
  check(feq(P(), 0.5f) && input_is_eraser_active(CLK(g_now), g_inp) && TIP() == 1,
        "(e14) fare (id 10) olayi yok sayildi: silgi durumu ve p=%.6f degismedi", P());
  motion_p(11, 50.0);
  check(feq(P(), input_get_default_pressure()) && input_is_stylus_active(CLK(g_now), g_inp) && !input_is_eraser_active(CLK(g_now), g_inp),
        "(e15) basinc ekseni olmayan kalem (\"HUION Tablet Pad\"): varsayilan p=%.6f, kalem etkin", P());
  motion_p(8, D8(0.25));
  motion_p(12, 999.0);
  check(feq(P(), 0.8f), "(e16) sinif sayisi reddedilmis kalem (\"Generic Pen\", ada gore kalem): p=%.6f (0.8)", P());
  motion_p(8, D8(0.25));
  motion_p(13, 4000.0);
  check(feq(P(), 0.8f), "(e17) eksen no reddedilmis kalem (\"XP-Pen Deco 01\"): p=%.6f (0.8)", P());
  {
    /* seyrek maske: bitler 0, 9, 10, 15 (bayt sinirini asar); basinc ekseni 10 -> deger indeksi 2 */
    const unsigned char m[4] = { 0x01, 0x86, 0, 0 };
    const unsigned char m3[4] = { 0x01, 0x86, 0x02, 0 }; /* + bit 17 */
    const unsigned char m_no10[4] = { 0x01, 0x0A, 0, 0 }; /* bit 9, 11: basinc yok */
    raw_event(XI_RawMotion, 14, 2, m, 4, (const double[]){ 5, 7, 600, 9 });
    check(feq(P(), 0.5f), "(e18) seyrek maske {0,9,10,15}, eksen 10 [100,1100]: values[2]=600 -> p=%.6f", P());
    raw_event(XI_RawMotion, 14, 3, m3, 5, (const double[]){ 5, 7, 350, 9, 11 });
    check(feq(P(), 0.25f), "(e19) 3 baytlik maske {0,9,10,15,17}: values[2]=350 -> p=%.6f", P());
    raw_event(XI_RawMotion, 14, 2, m_no10, 3, (const double[]){ 5, 7, 999 });
    check(feq(P(), 0.25f), "(e20) maske {0,9,11} (eksen 10 yok): son deger p=%.6f", P());
  }
  motion_p(8, D8(0.75));
  raw_event(XI_RawMotion, 8, -1, M_XYP, 3, (const double[]){ 1, 2, 3 });
  check(feq(P(), 0.75f), "(e21) mask_len=-1: bos maske, son deger p=%.6f", P());
  raw_event(XI_RawMotion, 8, 2, NULL, 3, (const double[]){ 1, 2, 3 });
  check(feq(P(), 0.75f), "(e22) mask=NULL (mask_len=2): bos maske, son deger p=%.6f", P());
  raw_event(XI_RawMotion, 15, 1, (const unsigned char[4]){ 0x04, 0, 0, 0 }, 1, (const double[]){ 500.5 });
  check(feq(P(), 0.5f), "(e23) max<=min [500,500] -> [500,501]: 500.5 -> p=%.6f", P());
  raw_event(XI_RawMotion, 17, 1, (const unsigned char[4]){ 0x04, 0, 0, 0 }, 1, (const double[]){ 250 });
  check(feq(P(), 0.25f), "(e24) \"Pen Mouse\" (adi fare ama basinc ekseni var): basinc uygulandi p=%.6f", P());
  motion_p(8, D8(0.75));
  raw_event(XI_RawMotion, 18, 1, (const unsigned char[4]){ 0x04, 0, 0, 0 }, 1, (const double[]){ 250 });
  check(feq(P(), 0.8f), "(e25) 159 baytlik etiket (128'lik tamponda kesildi, \"Pressure\" gorunmez): ada gore kalem, p=%.6f (0.8)", P());
  motion_p(8, D8(0.75));
  raw_event(XI_RawMotion, 19, 1, (const unsigned char[4]){ 0x04, 0, 0, 0 }, 1, (const double[]){ 250 });
  check(feq(P(), 0.8f), "(e26) etiketsiz valuator (label=None): basinc ekseni yok, p=%.6f (0.8)", P());
  motion_p(8, D8(0.75));
  motion_p(4, 10.0);
  motion_p(2, 10.0);
  check(feq(P(), 0.75f), "(e27) XTEST (id 4) ve master (id 2) olaylari yok sayildi: p=%.6f", P());
  q0 = cnt.query_devices;
  motion_p(300, 10.0);
  motion_p(128, 10.0);
  motion_p(-1, 10.0);
  check(feq(P(), 0.75f) && cnt.query_devices == q0,
        "(e28) aralik disi olay kimligi (300, 128, -1): yok sayildi, yeniden tarama yok (p=%.6f)", P());
  log = cap_end();
  check(count_lines(log) == 0, "(e29) olay yolu sessiz: stderr %d satir (beklenen 0)", count_lines(log));
  if (count_lines(log)) print_log(log);

  /* zaman asimi: 0.5 s sonra kalem etkin degil, varsayilan basinc */
  check(!input_is_stylus_active(CLK(g_now + 0.6), g_inp) && feq(input_get_pressure(CLK(g_now + 0.6), g_inp), 0.8f),
        "(e30) 0.6 s sonra kalem etkin degil, p=%.6f", input_get_pressure(CLK(g_now + 0.6), g_inp));
  /* S4: saat geri gittiyse (duvar saati) kalem/silgi etkin sayilmaz; eskiden negatif sure zaman asimini hic dolmuyor
     gosteriyor, silgi ucundan sonra fare sol tusu silgi oluyordu. */
  check(!input_is_stylus_active(CLK(g_now - 3600.0), g_inp) && !input_is_eraser_active(CLK(g_now - 3600.0), g_inp) &&
            feq(input_get_pressure(CLK(g_now - 3600.0), g_inp), 0.8f),
        "(e30b) saat 1 sa geri: kalem/silgi etkin degil, p=%.6f", input_get_pressure(CLK(g_now - 3600.0), g_inp));

  /* ---------------------------------------------------------------- (c) cerez yolu */
  {
    int g0 = cnt.get_data, f0 = cnt.free_data;
    i = send_event(OPCODE + 1, XI_RawMotion);
    check(i == 0 && cnt.get_data == g0 && cnt.free_data == f0,
          "(c1) baska uzanti cerezi: false, XGetEventData cagrilmadi");
    fx.get_data_ok = 0;
    i = send_event(OPCODE, XI_RawMotion);
    check(i == 0 && cnt.get_data == g0 + 1 && cnt.free_data == f0,
          "(c2) XGetEventData basarisiz: false, XFreeEventData cagrilmadi (RAW_LIVE yok)");
    fx.get_data_ok = 1;
    motion_p(8, D8(0.75));
    g0 = cnt.get_data_ok; f0 = cnt.free_data;
    i = send_event(OPCODE, XI_Motion);
    check(i == 1 && cnt.get_data_ok == g0 + 1 && cnt.free_data == f0 + 1 && feq(input_get_pressure(CLK(g_now), g_inp), 0.75f),
          "(c3) ham olmayan XI2 olayi (XI_Motion): true, veri bir kez alindi/serbest, durum degismedi");
    fx.data_null = 1;
    i = send_event(OPCODE, XI_RawMotion);
    fx.data_null = 0;
    check(i == 1 && cnt.free_data == f0 + 2, "(c4) data=NULL cerez: yok sayildi, yine serbest birakildi");
  }

  /* ---------------------------------------------------------------- (t) topoloji / bilinmeyen aygit */
  /* Tarama retleri yalniz ret raporu bir onceki taramadan farkliysa loglanir: degismeyen liste sessizdir. */
  q0 = cnt.query_devices;
  cap_begin();
  send_event(OPCODE, XI_HierarchyChanged);
  log = cap_end();
  check(cnt.query_devices == q0 + 1 && count_lines(log) == 0,
        "(t1) XI_HierarchyChanged, liste degismedi: yeniden tarandi (sorgu +%d), ayni retler tekrar loglanmadi (%d satir)",
        cnt.query_devices - q0, count_lines(log));
  q0 = cnt.query_devices;
  cap_begin();
  motion_p(8, 65535.0 * 0.75); /* (t1) taramasi aralik izini sifirladi: [0, 65535] */
  for (i = 0; i < 20; i++) motion_p(50, 10.0); /* 20 x 0.01 s: kalem zaman asimi (0.5 s) dolmaz */
  log = cap_end();
  check(cnt.query_devices == q0 + 1 && feq(P(), 0.75f),
        "(t2) tabloda olmayan aralik ici kimlik (50) 20 olay: tam bir yeniden tarama (sorgu +%d), basinc degismedi (p=%.6f)",
        cnt.query_devices - q0, P());
  check(count_lines(log) == 1 && tok(log, "reason", "unknown_device_id") == 1 && tok(log, "fallback", "events_ignored") == 1,
        "(t3) bilinmeyen kimlik 50: tek satir unknown_device_id/events_ignored, tarama retleri tekrar yazilmadi (%d satir)",
        count_lines(log));
  print_log(log);
  q0 = cnt.query_devices;
  cap_begin();
  for (i = 0; i < 20; i++) motion_p(51 + (i % 2), 10.0);
  log = cap_end();
  check(cnt.query_devices == q0 + 2 && count_lines(log) == 2 && tok(log, "reason", "unknown_device_id") == 2,
        "(t4) iki bilinmeyen kimlik (51, 52) donusumlu 20 olay: kimlik basina bir tarama (sorgu +%d), %d satir; "
        "DevIgnored isaretleri birbirinin taramasinda korundu", cnt.query_devices - q0, count_lines(log));
  q0 = cnt.query_devices;
  cap_begin();
  send_event(OPCODE, XI_DeviceChanged);
  for (i = 0; i < 10; i++) motion_p(50, 10.0);
  log = cap_end();
  check(cnt.query_devices == q0 + 1 && count_lines(log) == 0,
        "(t5) XI_DeviceChanged: tek tarama (sorgu +%d), 0 satir; ardindan kimlik 50 olaylari yeniden tarama tetiklemedi "
        "(isaret DeviceChanged'de korunur)", cnt.query_devices - q0);
  raw_event(XI_RawMotion, 8, 1, M_XY, 2, (const double[]){ 1.0, 2.0 });
  check(feq(P(), 0.75f),
        "(t5b) XI_DeviceChanged taramasindan sonra maskesinde basinc olmayan kalem olayi: yuvanin son ornegi korundu "
        "(p=%.6f; tarama ornegi 0.8'e sifirlamaz, S12)", P());
  {
    /* Gercek aygit degisimi: 50 kimlikli kalem eklendi (XI_HierarchyChanged). */
    static DevSpec plus50[NMAIN + 1];
    memcpy(plus50, MAIN_DEVS, sizeof MAIN_DEVS);
    plus50[NMAIN] = (DevSpec){ 50, XISlavePointer, "Hotplug Pen", 1, 1, { VAL(2, A_PRESSURE, 0, 1000) } };
    use_devs(plus50, NMAIN + 1);
    q0 = cnt.query_devices;
    cap_begin();
    send_event(OPCODE, XI_HierarchyChanged);
    motion_p(50, 500.0);
    motion_p(50, 250.0);
    log = cap_end();
    check(cnt.query_devices == q0 + 1 && feq(P(), 0.25f) && input_is_stylus_active(CLK(g_now), g_inp),
          "(t6) XI_HierarchyChanged (kalem 50 eklendi): yeniden tarandi (sorgu +%d), DevIgnored isareti silindi, "
          "kimlik 50 kalem olarak islendi (p=%.6f)", cnt.query_devices - q0, P());
    check(count_lines(log) == 0,
          "(t7) yeni listenin ret raporu oncekiyle ayni (200, \"Generic Pen\", \"XP-Pen Deco 01\"): %d satir",
          count_lines(log));
    use_devs(MAIN_DEVS, NMAIN);
  }

  /* ---------------------------------------------------------------- (b) sinir kimlikleri ve sayilar */
  use_devs(EDGE_DEVS, 3);
  cap_begin();
  send_event(OPCODE, XI_HierarchyChanged);
  log = cap_end();
  check(tok(log, "reason", "device_id_out_of_range") == 2 && tok(log, "fallback", "device_ignored") == 2
        && count_lines(log) == 2,
        "(b1) kimlik 127 kabul, 128 ve -4 reddedildi: device_id_out_of_range/device_ignored %d kez (2 aygit)",
        tok(log, "reason", "device_id_out_of_range"));
  print_log(log);
  motion_p(127, 50.0);
  check(feq(P(), 0.5f), "(b2) kimlik 127 (Ix(128) ust siniri) kalem: p=%.6f", P());

  fx.ndevs_override = -2;
  q0 = cnt.free_devices;
  cap_begin();
  send_event(OPCODE, XI_HierarchyChanged);
  log = cap_end();
  check(tok(log, "reason", "negative_device_count") == 1 && tok(log, "fallback", "no_devices") == 1
        && count_lines(log) == 1 && cnt.free_devices == q0 + 1,
        "(b3) negatif aygit sayisi (-2): negative_device_count/no_devices bir kez, liste yine serbest");
  print_log(log);
  fx.ndevs_override = 0;
  cap_begin();
  motion_p(127, 25.0);
  log = cap_end();
  check(feq(P(), 0.25f) && count_lines(log) == 2,
        "(b4) bos tablodan sonra kimlik 127 olayi tabloyu tazeledi ve isledi: p=%.6f (stderr %d satir: -4/128 retleri)",
        P(), count_lines(log));

  /* negatif aygit sayisi suruyorken kimlik 127 (tablo bos): tek tarama + tek satir, ret raporu tekrar yazilmaz */
  fx.ndevs_override = -2;
  cap_begin();
  send_event(OPCODE, XI_HierarchyChanged);
  q0 = cnt.query_devices;
  for (i = 0; i < 5; i++) motion_p(127, 25.0);
  log = cap_end();
  check(cnt.query_devices == q0 + 1 && tok(log, "reason", "negative_device_count") == 1
        && tok(log, "reason", "unknown_device_id") == 1 && count_lines(log) == 2,
        "(b6) negatif sayi sonrasi kimlik 127'den 5 olay: tek yeniden tarama (sorgu +%d); negative_device_count yalniz "
        "HierarchyChanged taramasinda, unknown_device_id bir kez (%d satir)", cnt.query_devices - q0, count_lines(log));
  print_log(log);
  fx.ndevs_override = 0;
  cap_begin();
  send_event(OPCODE, XI_HierarchyChanged);
  motion_p(127, 50.0);
  log = cap_end();
  check(feq(P(), 0.5f) && count_lines(log) == 2 && tok(log, "reason", "device_id_out_of_range") == 2,
        "(b7) sayi duzelince XI_HierarchyChanged: 127 yeniden kalem (p=%.6f), -4/128 retleri rapor degistigi icin "
        "yeniden yazildi (%d satir)", P(), count_lines(log));

  fx.query_null = 1;
  q0 = cnt.free_devices;
  cap_begin();
  send_event(OPCODE, XI_HierarchyChanged);
  log = cap_end();
  check(count_lines(log) == 1 && tok(log, "reason", "query_failed") == 1 && tok(log, "fallback", "no_devices") == 1
        && cnt.free_devices == q0,
        "(b5) XIQueryDevice NULL: query_failed/no_devices bir kez, tablo bos, serbest birakma yok (%d satir)",
        count_lines(log));
  print_log(log);
  q0 = cnt.query_devices;
  cap_begin();
  send_event(OPCODE, XI_DeviceChanged);
  log = cap_end();
  fx.query_null = 0;
  check(cnt.query_devices == q0 + 1 && count_lines(log) == 0,
        "(b8) ikinci NULL sorgu (XI_DeviceChanged): tarandi (sorgu +%d), ayni ret tekrar yazilmadi (%d satir)",
        cnt.query_devices - q0, count_lines(log));

  /* ---------------------------------------------------------------- (r) CARD16 aralik retleri */
  use_devs(EDGE_DEVS, 3);
  fx.ndevs_override = 70000;
  q0 = cnt.free_devices;
  cap_begin();
  send_event(OPCODE, XI_HierarchyChanged);
  log = cap_end();
  check(tok(log, "reason", "device_count_out_of_range") == 1 && tok(log, "fallback", "no_devices") == 1
        && count_lines(log) == 1 && cnt.free_devices == q0 + 1,
        "(r1) aygit sayisi 70000 (> CARD16): device_count_out_of_range/no_devices bir kez, aygit okunmadi, liste serbest "
        "(%d satir)", count_lines(log));
  print_log(log);
  fx.ndevs_override = 0;
  use_devs(RANGE_DEVS, 3);
  cap_begin();
  send_event(OPCODE, XI_HierarchyChanged);
  motion_p(60, 50.0);
  i = feq(P(), input_get_default_pressure());
  motion_p(61, 50.0);
  log = cap_end();
  check(i && feq(P(), input_get_default_pressure()) && count_lines(log) == 2
        && tok(log, "reason", "class_count_out_of_range") == 1 && tok(log, "fallback", "no_valuators") == 1
        && tok(log, "reason", "axis_number_out_of_range") == 1 && tok(log, "fallback", "default_pressure") == 1,
        "(r2) sinif sayisi 70000 ve eksen no 70000: class_count_out_of_range/no_valuators ve "
        "axis_number_out_of_range/default_pressure birer kez; iki kalem varsayilan basincla (p=%.6f, %d satir)",
        P(), count_lines(log));
  print_log(log);
  cap_begin();
  motion_p(8, 65535.0 * 0.75);
  raw_event(XI_RawMotion, 8, 300000, M_XYP, 3, (const double[]){ 1, 2, 3 });
  i = feq(P(), 0.75f);
  raw_event(XI_RawMotion, 8, 262140, M_XYP, 3, (const double[]){ 1, 2, 65535.0 * 0.5 });
  log = cap_end();
  check(i, "(r3) mask_len=300000 (> 4 * CARD16): maske reddedildi, son deger p=0.75 korundu");
  check(feq(P(), 0.5f) && count_lines(log) == 0,
        "(r4) mask_len=262140 (ust sinir) kabul: p=%.6f, olay yolu sessiz (%d satir)", P(), count_lines(log));

  /* ---------------------------------------------------------------- (u) beklenmeyen Xlib/libc donusleri */
  /* Bilgi tasimayan donusler (XFree 1 degil, memcpy hedefi dondurmedi): taramada ret raporuna RejXlibReturn
     (xi2_scan/unexpected_return), ham olay kopyasinda tek satir (xi2_raw_event/unexpected_return). Veri yine
     kopyalanir/serbest birakilir: davranis degismez, yalniz gorunur ret. */
  {
    static const DevSpec ONE_PEN[] = {
      { 8, XISlavePointer, "Wacom Intuos Pro M Pen stylus", 4, 4,
        { BTN, VAL(0, A_ABS_X, 0, 44800), VAL(1, A_ABS_Y, 0, 29600), VAL(2, A_PRESSURE, 0, 65535) } },
    };
    static DevSpec far_devs[40];
    int x0, n_lines, m0;
    use_devs(ONE_PEN, 1);
    cap_begin();
    send_event(OPCODE, XI_HierarchyChanged); /* temiz rapor (bos) */
    log = cap_end();
    fx.xfree_ret0 = 1;
    x0 = cnt.xfree;
    cap_begin();
    send_event(OPCODE, XI_HierarchyChanged);
    log = cap_end();
    fx.xfree_ret0 = 0;
    check(cnt.xfree - x0 == 3 && count_lines(log) == 3 && tok(log, "reason", "unexpected_return") == 3
          && count_sub(log, "\"event\":\"xi2_scan\"") == 3 && tok(log, "fallback", "ignored") == 3,
          "(u1) XFree 0 dondurdu (3 etiket atomu): xi2_scan/unexpected_return/ignored %d kez (%d satir; XFree %d)",
          count_sub(log, "\"event\":\"xi2_scan\""), count_lines(log), cnt.xfree - x0);
    print_log(log);
    motion_p(8, 65535.0 * 0.5);
    check(feq(P(), 0.5f), "(u2) XFree retine ragmen kalem tarandi ve islendi: p=%.6f", P());

    fx.memcpy_odd_size = sizeof(XIDeviceInfo);
    m0 = cnt.memcpy_odd;
    cap_begin();
    send_event(OPCODE, XI_HierarchyChanged);
    log = cap_end();
    fx.memcpy_odd_size = 0;
    check(cnt.memcpy_odd - m0 == 1 && count_lines(log) == 1 && count_sub(log, "\"event\":\"xi2_scan\"") == 1
          && tok(log, "reason", "unexpected_return") == 1,
          "(u3) aygit kaydi kopyasi (memcpy) hedefi dondurmedi: xi2_scan/unexpected_return bir kez (%d satir, kopya %d)",
          count_lines(log), cnt.memcpy_odd - m0);
    print_log(log);

    cap_begin();
    send_event(OPCODE, XI_HierarchyChanged); /* rapor yeniden bos */
    log = cap_end();
    fx.memcpy_odd_size = sizeof(XIRawEvent);
    m0 = cnt.memcpy_odd;
    cap_begin();
    motion_p(8, 65535.0 * 0.25);
    motion_p(8, 65535.0 * 0.75);
    log = cap_end();
    fx.memcpy_odd_size = 0;
    n_lines = count_lines(log);
    check(cnt.memcpy_odd - m0 == 2 && n_lines == 2 && count_sub(log, "\"event\":\"xi2_raw_event\"") == 2
          && tok(log, "reason", "unexpected_return") == 2 && tok(log, "fallback", "ignored") == 2,
          "(u4) ham olay kopyasi (memcpy) hedefi dondurmedi, 2 olay: xi2_raw_event/unexpected_return olay basina bir "
          "satir (%d satir, kopya %d)", n_lines, cnt.memcpy_odd - m0);
    print_log(log);
    check(g_free_mismatch == 0 && cnt.live_raw == 0,
          "(u5) beklenmeyen kopya donusunde RAW_LIVE yine tam bir kez serbest (uyumsuz olay=%d, canli=%d)",
          g_free_mismatch, cnt.live_raw);

    /* Ret raporu tavani XI2_REJ_CAP (32): 40 aralik disi kimlik -> ilk 32 ret + tek too_many_rejections satiri. */
    for (i = 0; i < 40; i++)
      far_devs[i] = (DevSpec){ 200 + i, XISlavePointer, "Far Away Pen", 1, 1, { VAL(2, A_PRESSURE, 0, 1000) } };
    use_devs(far_devs, 40);
    cap_begin();
    send_event(OPCODE, XI_HierarchyChanged);
    log = cap_end();
    check(count_lines(log) == 33 && tok(log, "reason", "device_id_out_of_range") == 32
          && tok(log, "reason", "too_many_rejections") == 1 && tok(log, "fallback", "rest_not_logged") == 1
          && count_sub(log, "\"event\":\"xi2_query_devices\"") == 1,
          "(u6) 40 aralik disi kimlik (tavan 32): 32 device_id_out_of_range + too_many_rejections/rest_not_logged bir "
          "kez (%d satir)", count_lines(log));
    {
      const char *last = log + strlen(log);
      while (last > log && last[-1] == '\n') last--;
      while (last > log && last[-1] != '\n') last--;
      printf("       stderr (son satir): %.*s", (int)strcspn(last, "\n") , last);
      printf("\n");
    }
    cap_begin();
    send_event(OPCODE, XI_DeviceChanged);
    log = cap_end();
    check(count_lines(log) == 0, "(u7) ayni tasan rapor tekrar yazilmadi (%d satir)", count_lines(log));
  }

  /* ---------------------------------------------------------------- (m) bellek ve RAW_LIVE dengesi */
  use_devs(MAIN_DEVS, NMAIN);
  send_event(OPCODE, XI_HierarchyChanged); /* retler loglanir; stdout'a gitmesin */
  cap_begin();
  for (i = 0; i < 1000; i++) {
    motion_p(8, (double)(i % 100) * 655.35);
    if (i % 100 == 0) send_event(OPCODE, XI_DeviceChanged);
  }
  log = cap_end();
  check(count_lines(log) == 0, "(m2) 10 XI_DeviceChanged taramasi, liste degismedi: retler tekrar yazilmadi (%d satir)",
        count_lines(log));
  check(g_free_mismatch == 0 && cnt.live_raw == 0 && cnt.get_data_ok == cnt.free_data,
        "(m3) RAW_LIVE: her olayda veri tam bir kez serbest (XGetEventData basarili=%d, XFreeEventData=%d, "
        "uyumsuz olay=%d)", cnt.get_data_ok, cnt.free_data, g_free_mismatch);
  check(cnt.query_devices == cnt.free_devices + 2 /* (b5, b8) NULL sorgu */ && cnt.atom_get == cnt.xfree,
        "(m4) XIQueryDevice=%d (2'si NULL), XIFreeDeviceInfo=%d; XGetAtomName=%d, XFree=%d",
        cnt.query_devices, cnt.free_devices, cnt.atom_get, cnt.xfree);

  xi2_state_free(g_xs);
  input_state_free(g_inp);
  /* Sizinti denetimi (eski (d0)/(s5)/(m1)/(m5) canli-blok iddialari): surec sonunda LeakSanitizer (xi2_tests.sh --san). */

  printf("xi2_harness: total=%d fail=%d\n", g_total, g_fail);
  return g_fail ? 1 : 0;
}
