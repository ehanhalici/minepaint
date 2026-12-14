/* tests/proofs/x11.c: x11/xi2.dats, patsopt'un URETTIGI C uzerinde (x11_xi2_dats.c; sys/ret.dats, sys/libc.dats,
   x11/xi2_pure.dats ayri birimler). Eski xi2_raw.cats'in kurulum isi artik ATS (mask_set, xi2_select_root_events).
   p_xi2_setup (x11.xi2_setup): xi2_init, XIQueryDevice NULL doner. KOSULUR VE GECER.
   p_xi2_devices (x11.xi2_devices / x11.xi2_label): xi2_inspect_device_list; BEKLIYOR (proofs.list): CBMC bellek asar (OOM),
   bu dosyadaki model yalniz kesif durumudur. xcopy_* burada x11/xlib_copy.sats arayuzunun TIPLI MODELIDIR (gercek
   xlib_copy.dats/memcpy BAGLI DEGIL); gercek xlib_copy.dats yalniz x11.xi2_raw'da baglidir.
   GUVENILEN TABAN: Xlib/XI2/libc islevleri, C SEMBOL duzeyinde belgelenmis sozlesmeleriyle modellenir (on kosul iddia,
   sonuc belirlenimsiz). Her X sunucusu/libc sozlesmesi tek bir MP_ASSUME_EXTERNAL / MP_CHECK satiridir. */
#include "proof.h"
#include <X11/extensions/XInput2.h>
#include <X11/Xutil.h>

/* SINIR (manifestte -D ile ayarlanir): XIQueryDevice en cok NDEV_MAX aygit, aygit basina en cok NCLS_MAX sinif, atom adi
   en cok ATOM_MAX bayt (>= 129: etiket 128 baytlik tampondan uzun, strncpy NUL koymaz, text_seal koyar). */
#ifndef NDEV_MAX
#define NDEV_MAX 2
#endif
#ifndef NCLS_MAX
#define NCLS_MAX 2
#endif
#ifndef ATOM_MAX
#define ATOM_MAX 4
#endif

static int g_nodev;     /* 1: XIQueryDevice basarisiz (NULL) */
static int g_force_ok;  /* 1: XQueryExtension 1, XIQueryVersion Success (kurulum tarama ve secime ulassin) */
static XIDeviceInfo *g_live; /* XIQueryDevice'in verdigi ve henuz birakilmamis liste */
static int g_queries, g_frees;
static int g_vq;        /* XIQueryVersion cagri sayisi */
static int g_vreq[2][2];
static int g_select;    /* XISelectEvents cagri sayisi */
static Window g_root;
static int g_root_calls;

/* --- libc: strcasestr (string.h'taki bildirimle uyumlu). Sozlesme: iki arguman NUL ile biten dizgedir; sonuc NULL ya da
   haystack icinde. ATS'in etiket tamponuna (st.label) uygulanmasi icin haystack'in NUL'u TAMPON ICINDE olmalidir:
   strncpy 128 bayt yazar ve NUL koymayabilir; NUL'u text_seal (ATS) koyar. */
char *strcasestr(const char *h, const char *n) {
  /* sinirli tarama (__CPROVER_is_zero_string niceleyicileri CBMC'nin bellegini asar): ilk 129 bayttan biri NUL ve oraya kadar
     her bayt okunabilir (tampon icinde); needle sabit dizgedir */
  int nul = 0;
  for (int i = 0; i < 129; i++) {
    MP_CHECK(__CPROVER_r_ok(h + i, 1), "strcasestr: haystack NUL'a kadar tampon icinde okunabilir");
    if (!__CPROVER_r_ok(h + i, 1)) break;
    if (h[i] == 0) { nul = 1; break; }
  }
  MP_CHECK(nul, "strcasestr: haystack NUL ile biter (tampon icinde)");
  MP_CHECK(n != NULL, "strcasestr: needle NULL degil");
  return nondet_bool() ? NULL : (char *)h;
}

/* --- Xlib / XI2 --- */
#define DPY_OK(d) MP_CHECK((d) != NULL, "Xlib: Display NULL degil")

int XQueryExtension(Display *d, const char *name, int *op, int *ev, int *err) {
  DPY_OK(d);
  MP_CHECK(name != NULL && strcmp(name, "XInputExtension") == 0, "XQueryExtension: uzanti adi XInputExtension");
  MP_CHECK(__CPROVER_w_ok(op, sizeof *op) && __CPROVER_w_ok(ev, sizeof *ev) && __CPROVER_w_ok(err, sizeof *err),
           "XQueryExtension: cikti isaretcileri");
  *op = nondet_int(), *ev = nondet_int(), *err = nondet_int();
  if (g_force_ok) return 1;
  return nondet_int();
}
/* XIQueryVersion: inout (major, minor) istenen surumdur; sunucu desteklenen surumu geri yazar. Cagri sirasi iz olarak
   tutulur (ATS: once (2,2), basarisizsa (2,0), baska yok). */
int XIQueryVersion(Display *d, int *maj, int *min) {
  DPY_OK(d);
  MP_CHECK(__CPROVER_r_ok(maj, sizeof *maj) && __CPROVER_w_ok(maj, sizeof *maj) && __CPROVER_r_ok(min, sizeof *min) &&
               __CPROVER_w_ok(min, sizeof *min),
           "XIQueryVersion: inout");
  MP_CHECK(g_vq < 2, "XIQueryVersion en cok 2 kez cagrilir");
  if (g_vq < 2) {
    g_vreq[g_vq][0] = *maj;
    g_vreq[g_vq][1] = *min;
  }
  g_vq++;
  *maj = nondet_int(), *min = nondet_int();
  if (g_force_ok && g_vq == 1) return Success;
  return nondet_int();
}
Window XDefaultRootWindow(Display *d) {
  DPY_OK(d);
  g_root = nondet_ulong();
  g_root_calls++;
  return g_root;
}
/* XISelectEvents: maske num_masks=1 girdi, mask_len bayt okunabilir. ATS'in kurdugu maske, beklenen bitlerin
   (XI_DeviceChanged, XI_HierarchyChanged, XI_RawButtonPress, XI_RawButtonRelease, XI_RawMotion) BAGIMSIZ hesabina
   esit olmali (bayt bayt) ve mask_len = XIMaskLen(XI_LASTEVENT). */
int XISelectEvents(Display *d, Window w, XIEventMask *m, int n) {
  DPY_OK(d);
  MP_CHECK(n == 1 && __CPROVER_r_ok(m, sizeof *m), "XISelectEvents: tek maske, okunabilir");
  MP_CHECK(m->deviceid == XIAllDevices, "XISelectEvents: tum aygitlar");
  MP_CHECK(w == g_root && g_root_calls == 1, "XISelectEvents: pencere = XDefaultRootWindow");
  MP_CHECK(m->mask_len == XIMaskLen(XI_LASTEVENT), "XISelectEvents: mask_len = XIMaskLen(XI_LASTEVENT)");
  MP_CHECK(m->mask_len >= 0 && __CPROVER_r_ok(m->mask, (size_t)m->mask_len), "XISelectEvents: maske mask_len bayt okunabilir");
  static const int ev[5] = {XI_DeviceChanged, XI_HierarchyChanged, XI_RawButtonPress, XI_RawButtonRelease, XI_RawMotion};
  for (int i = 0; i < XIMaskLen(XI_LASTEVENT); i++) {
    unsigned char want = 0;
    for (int k = 0; k < 5; k++)
      if ((ev[k] >> 3) == i) want |= (unsigned char)(1u << (ev[k] & 7));
    MP_CHECK(m->mask[i] == want, "XISelectEvents: maske baytlari beklenen olay bitleri");
  }
  g_select++;
  MP_CHECK(g_select == 1, "XISelectEvents tek kez");
  return nondet_int();
}

/* XGetAtomName: sozlesme NULL ya da NUL ile biten, Xlib'in ayirdigi dizge; Atom None (0) gecersizdir. */
char *XGetAtomName(Display *d, Atom a) {
  DPY_OK(d);
  MP_CHECK(a != 0, "XGetAtomName: Atom None sorgulanmaz");
  if (nondet_bool()) return NULL;
  /* sabit boyutlu nesne (simgesel boyutlu nesne CBMC'yi bogar): ATOM_MAX bayt, icerik keyfi, son bayt NUL; ilk NUL
     herhangi bir yerde olabilir (ad 0..ATOM_MAX-1 karakter) */
  char *s = malloc(ATOM_MAX);
  __CPROVER_assume(s != NULL);
  s[ATOM_MAX - 1] = 0;
  return s;
}
int XFree(void *p) {
  MP_CHECK(p != NULL, "XFree: NULL degil");
  free(p);
  return 1;
}

/* XIQueryDevice: sozlesme: basarida ndev elemanli XIDeviceInfo dizisi (her aygitin classes dizisi num_classes
   elemanli, her sinif nesnesi kendi turunun boyunda) ve *n = ndev; basarisizlikta NULL. Liste XIFreeDeviceInfo ile
   TAM BIR KEZ birakilir. */
XIDeviceInfo *XIQueryDevice(Display *d, int id, int *n) {
  DPY_OK(d);
  MP_CHECK(__CPROVER_w_ok(n, sizeof *n), "XIQueryDevice: sayi cikti");
  MP_CHECK(id == XIAllDevices, "XIQueryDevice: tum aygitlar");
  MP_CHECK(g_live == NULL, "XIQueryDevice: onceki liste birakilmis");
  MP_CHECK(g_queries < 1, "XIQueryDevice tek kez");
  g_queries++;
  if (g_nodev || nondet_bool()) {
    *n = nondet_int();
    return NULL;
  }
  int ndev = NDEV_MAX; /* SINIR: aygit sayisi tam NDEV_MAX (sabit: simgesel boyutlu nesne/dongu CBMC'yi bogar) */
  XIDeviceInfo *devs = malloc((size_t)(ndev > 0 ? ndev : 1) * sizeof(XIDeviceInfo));
  __CPROVER_assume(devs != NULL);
  for (int i = 0; i < NDEV_MAX; i++) { /* sabit sinir: simgesel sinirli dongu CBMC'yi bogar */
    if (i >= ndev) break;
    /* SINIR: aygit kimligi sabit {127 (tablonun son gecerli yuvasi), 128 (ilk gecersiz: RejDeviceId)}: simgesel indeksli yazimlar
       (128 yuvali tablo) CBMC'yi bellekte bogar; indeks tipte ix_try ile [0,128)'e ayristirilir. */
    devs[i].deviceid = 127 + i;
    devs[i].use = nondet_int();
    int nc = NCLS_MAX; /* SINIR: sinif sayisi tam NCLS_MAX */
    devs[i].num_classes = nc;
    devs[i].classes = nondet_bool() ? NULL : malloc((size_t)(nc > 0 ? nc : 1) * sizeof(XIAnyClassInfo *));
    if (nondet_bool()) {
      devs[i].name = NULL;
    } else {
      char *nm = malloc(4); /* SINIR: aygit adi en cok 3 karakter + NUL (icerik keyfi) */
      __CPROVER_assume(nm != NULL);
      nm[3] = 0;
      devs[i].name = nm;
    }
    if (devs[i].classes)
      for (int c = 0; c < NCLS_MAX; c++) {
        if (c >= nc) break;
        if (nondet_bool()) {
          devs[i].classes[c] = NULL;
          continue;
        }
        int ty = nondet_int();
        XIAnyClassInfo *ci = malloc(ty == XIValuatorClass ? sizeof(XIValuatorClassInfo) : sizeof(XIAnyClassInfo));
        __CPROVER_assume(ci != NULL);
        ci->type = ty;
        devs[i].classes[c] = ci;
      }
  }
  *n = ndev;
  g_live = devs;
  return devs;
}
void XIFreeDeviceInfo(XIDeviceInfo *info) {
  MP_CHECK(info != NULL && info == g_live, "XIFreeDeviceInfo: XIQueryDevice'in verdigi liste, bir kez");
  g_live = NULL;
  g_frees++;
  free(info);
}

/* x11/xlib_copy.sats: TEK guvenilen okuma baglamasinin (memcpy(dst, src, sizeof(a))) ARAYUZ duzeyinde tipli modeli. Gerekce:
   CBMC'nin memcpy modeli isaretci tasiyan yapilari bayt dizisi olarak kopyalar ve isaretci alanlarinin hedef bilgisini
   kaybeder (okunan name/classes isaretcisi PROGRAMDAKI HER NESNEYI gosterebilir): tarama 16 sn'de bellek asar (bisect:
   XIQueryDevice+kopya GECER, inspect_device_list ASAR). Sozlesme (xlib_copy.sats): indeks i tipte i < n; kaynak adresi
   base + i * sizeof(a) bu nesnede sizeof(a) bayt okunabilir. Model ikisini de IDDIA eder (okunabilirlik gercek bellege karsi)
   ve tipli atama yapar; donus hedefin adresi (CopyOk = etiket 0). x11/xlib_copy.dats'in kendisi (ptr_add + memcpy)
   x11.xi2_raw ispatinda gercek C olarak baglidir (uchar/double kopyalari). */
#define XCOPY_AT(NAME, T)                                                                              \
  void *NAME(T *dst, void *base, int i, int n) {                                                      \
    MP_CHECK(i >= 0 && i < n, "xcopy: indeks tipte i < n");                                           \
    MP_CHECK(__CPROVER_r_ok((char *)base + (size_t)i * sizeof(T), sizeof(T)), "xcopy: kaynak okunabilir"); \
    *dst = ((T *)base)[i];                                                                             \
    return TAG(0);                                                                                     \
  }
XCOPY_AT(mp_xcopy_device_at, XIDeviceInfo)
XCOPY_AT(mp_xcopy_ptr_at, void *)
#define XCOPY_ONE(NAME, T)                                                                             \
  void *NAME(T *dst, void *src) {                                                                     \
    MP_CHECK(__CPROVER_r_ok(src, sizeof(T)), "xcopy: kaynak okunabilir");                             \
    *dst = *(T *)src;                                                                                  \
    return TAG(0);                                                                                     \
  }
XCOPY_ONE(mp_xcopy_any_class, XIAnyClassInfo)
XCOPY_ONE(mp_xcopy_valuator_class, XIValuatorClassInfo)

/* sys/log_io.sats log_error: yalniz mesaj gecerli olmali. */
void log_error(void *msg) { MP_CHECK(msg != NULL, "log_error: mesaj NULL degil"); }

#include "x11_xi2_dats.c"

static void *new_display(void) {
  void *d = malloc(1);
  __CPROVER_assume(d != NULL);
  return d;
}

/* Aygit taramasi (xi2_inspect_device_list; xi2_refresh_devices'in XIQueryDevice sonrasi kismi): durum kaydi x11/xi2.dats
   Xi2Rec'in elle kurulmus hali (xi2_state_new'un ilk degerleri: etiket tamponu 128 bayt, son bayt NUL; 128 yuvali aygit
   tablosu; 32 kayitli ret raporu; rej_n = rej_prev_n = 0). Tablo ve rapor icerigi belirlenimsizdir (yalniz tarama
   kimligi 127'nin yuvasi okunmadan once yazilir). 128 yinelemeli temizleme dongusu burada
   atlanir. BEKLIYOR: bu giris ISPATLANMADI ve kosulmaz (proofs.list x11.xi2_devices). */
static void init_state(postiats_tyrec_4 *stp) {
  postiats_tyrec_4 st;
  char *label = malloc(128);
  __CPROVER_assume(label != NULL);
  label[127] = 0; /* Text(128) degismezi: son bayt NUL (text_new) */
  st.atslab__label = label;
  st.atslab__devs = malloc(128 * sizeof(postiats_tyrec_2));
  st.atslab__rejs = malloc(32 * sizeof(postiats_tyrec_3));
  __CPROVER_assume(st.atslab__devs != NULL && st.atslab__rejs != NULL);
  st.atslab__opcode = nondet_int();
  st.atslab__active = nondet_int();
  st.atslab__rej_n = 0;
  st.atslab__rej_over = 0;
  st.atslab__rej_prev_n = 0;
  st.atslab__rej_prev_over = 0;
  st.atslab__rej_same = 1;
  *stp = st;
}

void p_xi2_devices(void) {
  g_force_ok = 1;
  g_nodev = 0;
  void *d = new_display();
  postiats_tyrec_4 st;
  init_state(&st);
  int n = 0;
  XIDeviceInfo *raw = XIQueryDevice(d, XIAllDevices, &n);
  if (raw != NULL) L_x11_xi2__xi2_inspect_device_list(d, &st, raw, n);
  MP_CHECK(g_live == NULL && g_frees == (raw != NULL), "XIQueryDevice listesi tam bir kez birakildi (sizinti ve cift birakma yok)");
  MP_END();
}

/* Etiket kopyalama (xi2_label_is_pressure; aygit taramasindan ayri, x11.xi2_label / x11.xi2_label_long): atom adi
   (XGetAtomName modeli: ATOM_MAX baytlik nesne, ilk NUL herhangi bir yerde) 128 baytlik etiket tamponuna strncpy ile
   kopyalanir (en cok 128 bayt: tampon icinde), text_seal son bayta NUL koyar (ATOM_MAX >= 129: ad tampondan uzun,
   strncpy NUL koymaz), strcasestr NUL'a kadar tampon icinde okur (modelin MP_CHECK'leri), ad XFree ile tam bir kez
   birakilir (CBMC --memory-leak-check / cift birakma). */
void p_xi2_label(void) {
  void *d = new_display();
  postiats_tyrec_4 st;
  init_state(&st);
  unsigned long atom = nondet_ulong();
  int did = nondet_int();
  (void)L_x11_xi2__xi2_label_is_pressure(d, &st, atom, did);
  MP_CHECK(((char *)st.atslab__label)[127] == 0, "etiket tamponu muhurlu: son bayt NUL");
  free(st.atslab__label); free(st.atslab__devs); free(st.atslab__rejs); free(d);
  MP_END();
}

void p_xi2_setup(void) {
  g_force_ok = 1;
  g_nodev = 1;
  void *d = new_display();
  void *xs = xi2_state_new();
  (void)xi2_init(d, xs);
  MP_CHECK(g_vq == 1 && g_vreq[0][0] == 2 && g_vreq[0][1] == 2, "XIQueryVersion: ilk istek (2,2), basarida baska sorgu yok");
  MP_CHECK(g_select == 1, "XISelectEvents cagrildi");
  xi2_state_free(xs);
  MP_END();
}

