/* tests/proofs/wl_model.h: Wayland birimlerinin ispatlarinda ortak yer tutucular. Bir birim kanitlanirken komsusu KANITLANMIS
   SOZLESMESIYLE modellenir; sozlesmelerin kendisi ayri ispattir:
     tel birimi (win_wl/wire_pure.dats)  wl_wire.c: wl.word, wl.word_int, wl.msg_head, wl.arg_span, wl.bytes_are, wl.compact
     olay kuyrugu (win_wl/evq_pure.dats) wl_wire.c: wl.evq
   64 KB'lik tamponun ham baytlari yerine mesajin sozcukleri (W) belirlenimsizdir. Model gercek islevin on kosulunu iddia eder;
   ustelik her okumanin ISLENEN MESAJIN icinde kaldigini (komsu mesajin baytina bakilmaz) ve her yazmanin yazma tamponunun
   sonuna eklendigini denetler. Once birimin uretilen C'si, sonra bu baslik alinir; UNIT_REC(a) birimin kayit adi. */
#define IN_CAP 65536
#define OUT_CAP 8192
#define EVQ_CAP 512
#define EV_ROOM 8
#define OUT_STEP 512
#define ALL 96
#define PX 65535
enum { FREE, LIVE, ZOMBIE };                   /* ObjLife */
enum { StIdle, StBlocked, StDone, StBad };     /* StepFate */
enum { WaNone, WaKeymap, WaDropFd, WaBareWindow, WaBad, WaError, WaFormatTable, WaNoImport }; /* WlAct */
enum { K_display, K_registry, K_callback, K_compositor, K_shm, K_pool, K_buffer, K_surface, K_seat, K_pointer, K_keyboard,
       K_output, K_wm_base, K_xdg_surface, K_toplevel, K_decomgr, K_deco, K_viewporter, K_viewport, K_fracmgr, K_frac,
       K_tabmgr, K_tabseat, K_tablet, K_tool, K_pad, K_dmabuf, K_params, K_feedback }; /* Iface */
enum { XK_CONF, XK_CLIENT, XK_KPRESS, XK_KREL, XK_PEN, XK_BPRESS, XK_BREL, XK_MOTION, XK_OTHER, XK_OOR, XK_FOCUSOUT, XK_EXPOSE };

typedef UNIT_REC(inb__lost) Rec;
static unsigned char inb[1], outb[1]; /* baytlari yalniz tel birimi okur/yazar: burada model */
static Ent objs[ALL];
static unsigned char q[1]; /* yalniz evq_pure okur/yazar: burada model */
static Buf bufs[4];
static Glob globs[10];
#define MOD_N 64
static unsigned char mods[1]; /* ekran karti duzenleri: yalniz gpu_pure okur/yazar */
static unsigned char keys[1], names[1]; /* yalniz keymap_pure okur/yazar */

/* --- Tel biriminin sozlesmesi (yalniz birimin kullandigi kadari: WIRE_IN okuma, WIRE_OUT yazma) --- */
#define WORDS 16
static uint32_t W[WORDS]; /* mesajin sozcukleri: W[0] nesne, W[1] boy << 16 | islem */
static int msg_s, msg_z;  /* islenen mesaj [msg_s, msg_s + msg_z) */
#define OUTW 130
static uint32_t OW[OUTW]; /* yazilan sozcukler (baslangic dolulugu out_m'ye gore) */
static int out_m, out_n;  /* out_n: yazilan en ileri bayt */

#ifdef WIRE_IN
atstkind_t0ype(atstype_uint) wl_wire_word(atsrefarg0_type(atstkind_type(atstype_ptrk)) b, atstkind_t0ype(atstype_int) i) {
  MP_CHECK(b == (void *)inb && i >= msg_s && i + 4 <= msg_s + msg_z, "okuma islenen mesajin icinde");
  int k = (i - msg_s) / 4;
  return (i - msg_s) % 4 == 0 && k >= 0 && k < WORDS ? W[k] : nondet_uint();
}
#endif
atsvoid_t0ype wl_wire_put(atsrefarg0_type(atstkind_type(atstype_ptrk)) b, atstkind_t0ype(atstype_int) i, atstkind_t0ype(atstype_uint) w) {
  MP_CHECK(b == (void *)outb && i >= out_m && i + 4 <= OUT_CAP && (i - out_m) % 4 == 0, "yazma tampon sonunda ve icinde");
  int k = (i - out_m) / 4;
  if (k >= 0 && k < OUTW) OW[k] = w;
  if (i + 4 > out_n) out_n = i + 4;
}
atstkind_t0ype(atstype_uint) wl_word_of_int(atstkind_t0ype(atstype_int) i) { return i >= 0 ? (unsigned)i : 0xffffffffu - (unsigned)(-(i + 1)); }
atstkind_t0ype(atstype_int) wl_int_of_word(atstkind_t0ype(atstype_uint) w) { return w <= 0x7fffffffu ? (int)w : -(int)(0xffffffffu - w) - 1; }
#ifdef WIRE_HEAD
UNIT_REC(st__size) wl_msg_head(atsrefarg0_type(atstkind_type(atstype_ptrk)) b, atstkind_t0ype(atstype_int) s, atstkind_t0ype(atstype_int) e) {
  UNIT_REC(st__size) r;
  int avail = e - s, size = (int)(W[1] >> 16);
  r.atslab__obj = avail >= 8 ? W[0] : 0, r.atslab__opc = avail >= 8 ? (int)(W[1] & 0xffff) : 0;
  r.atslab__st = avail < 8 ? 0 : (size < 8 || size % 4) ? 1 : size > avail ? 0 : 2;
  r.atslab__size = r.atslab__st == 2 ? size : 0;
  if (r.atslab__st == 2) msg_s = s, msg_z = size;
  return r;
}
#endif
#ifdef WIRE_IN
UNIT_REC(ok__next) wl_arg_span(atsrefarg0_type(atstkind_type(atstype_ptrk)) b, atstkind_t0ype(atstype_int) i, atstkind_t0ype(atstype_int) e) {
  UNIT_REC(ok__next) r;
  uint64_t len = wl_wire_word(b, i), next = (uint64_t)i + 4 + (len + 3) / 4 * 4;
  MP_CHECK(e == msg_s + msg_z, "dizge siniri mesajin sonudur");
  r.atslab__ok = next <= (uint64_t)e;
  r.atslab__len = r.atslab__ok ? (int)len : 0, r.atslab__next = r.atslab__ok ? (int)next : e;
  return r;
}
/* wl.bytes_are: sonuc burada belirlenimsiz (ust yaklasim: ad hangisi olursa olsun). */
atstkind_t0ype(atstype_bool) wl_bytes_are(atsrefarg0_type(atstkind_type(atstype_ptrk)) b, atstkind_t0ype(atstype_int) i, atstkind_t0ype(atstype_int) len, atstkind_type(atstype_ptrk) s) {
  MP_CHECK(i >= msg_s && len >= 0 && i + len <= msg_s + msg_z, "ad mesajin icinde");
  return nondet_bool();
}
#endif

static _Bool ext(int v) { return v >= 0 && v <= PX; }
static _Bool pos(int v) { return v >= -PX && v <= PX; }
static int life(int i) { return (int)(size_t)objs[i].atslab__life; }

/* WlRec tip degismezleri (win_wl/wl_pure.sats). */
static void any_rec(Rec *r) {
  Rec n;
  __CPROVER_havoc_object(W);
  __CPROVER_havoc_object(globs);
  __CPROVER_havoc_object(bufs);
  __CPROVER_havoc_object(objs);
  *r = n;
  r->atslab__inb = inb, r->atslab__outb = outb, r->atslab__objs = objs, r->atslab__globs = globs, r->atslab__q = q;
  r->atslab__keys = keys, r->atslab__names = names, r->atslab__bufs = bufs, r->atslab__mods = mods;
  MP_ASSUME_TYPE(0 <= n.atslab__gpu.atslab__n && n.atslab__gpu.atslab__n <= MOD_N);
  MP_ASSUME_TYPE(0 <= n.atslab__rx.atslab__0 && n.atslab__rx.atslab__0 <= n.atslab__rx.atslab__1 && n.atslab__rx.atslab__1 <= IN_CAP);
  MP_ASSUME_TYPE(0 <= n.atslab__qs.atslab__0 && n.atslab__qs.atslab__0 <= n.atslab__qs.atslab__1 && n.atslab__qs.atslab__1 <= EVQ_CAP);
  MP_ASSUME_TYPE(0 <= n.atslab__olen && n.atslab__olen <= OUT_CAP);
  MP_ASSUME_TYPE(4 <= n.atslab__q4 && n.atslab__q4 <= 12);
  MP_ASSUME_TYPE(ext(n.atslab__cfg.atslab__tw) && ext(n.atslab__cfg.atslab__th));
  MP_ASSUME_TYPE(ext(n.atslab__cfg.atslab__nl.atslab__w) && ext(n.atslab__cfg.atslab__nl.atslab__h));
  MP_ASSUME_TYPE(ext(n.atslab__cfg.atslab__np.atslab__w) && ext(n.atslab__cfg.atslab__np.atslab__h));
  MP_ASSUME_TYPE(ext(n.atslab__cfg.atslab__cl.atslab__w) && ext(n.atslab__cfg.atslab__cl.atslab__h));
  MP_ASSUME_TYPE(ext(n.atslab__cfg.atslab__cp.atslab__w) && ext(n.atslab__cfg.atslab__cp.atslab__h));
  MP_ASSUME_TYPE(pos(n.atslab__ptr.atslab__x) && pos(n.atslab__ptr.atslab__y) && pos(n.atslab__pen.atslab__x) && pos(n.atslab__pen.atslab__y));
  MP_ASSUME_TYPE(-1048576 <= n.atslab__ptr.atslab__axis && n.atslab__ptr.atslab__axis <= 1048576);
  MP_ASSUME_TYPE(-1048576 <= n.atslab__ptr.atslab__a120 && n.atslab__ptr.atslab__a120 <= 1048576);
  MP_ASSUME_TYPE(-7680 <= n.atslab__ptr.atslab__wheel && n.atslab__ptr.atslab__wheel <= 7680);
  MP_ASSUME_TYPE(0 <= n.atslab__kb.atslab__mods && n.atslab__kb.atslab__mods <= 5);
  MP_ASSUME_TYPE(0 <= n.atslab__kb.atslab__rate && n.atslab__kb.atslab__rate <= 1000);
  MP_ASSUME_TYPE(0 <= n.atslab__kb.atslab__delay && n.atslab__kb.atslab__delay <= 10000);
  MP_ASSUME_TYPE(0 <= n.atslab__pen.atslab__p && n.atslab__pen.atslab__p <= PX);
#define EDGE(f) MP_ASSUME_TYPE((size_t)n.atslab__pen.atslab__##f <= 2)
  EDGE(left);
  EDGE(mid);
  EDGE(right);
#define HELD(rec, f) MP_ASSUME_TYPE((size_t)n.atslab__##rec.atslab__down.atslab__##f <= 1) /* BtnState */
  HELD(ptr, l);
  HELD(ptr, m);
  HELD(ptr, r);
  HELD(pen, l);
  HELD(pen, m);
  HELD(pen, r);
  out_m = out_n = n.atslab__olen;
}
