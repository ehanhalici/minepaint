/* tests/proofs/w32_model.h: Win32 pencere birimlerinin ispatlarinda ortak durum ve kuyruk modeli. Once birimin uretilen C'si,
   sonra bu baslik alinir; UNIT_REC(a) birimin kayit adi. Durum (W32Rec) KEYFIDIR: varsayim yalniz tipteki araliklardir
   (win_win32/w32_pure.sats). Olay kuyrugunun dizisi (win_win32/evq_pure.dats) SOZLESMESIYLE modellenir: w32.evq. */
#define EVQ_CAP 2048
#define PX 65535
enum { XK_CONF, XK_CLIENT, XK_KPRESS, XK_KREL, XK_PEN, XK_BPRESS, XK_BREL, XK_MOTION, XK_OTHER, XK_OOR, XK_FOCUSOUT, XK_EXPOSE };
enum { MkMove, MkPress, MkRelease, MkWheel, MkKeyDown, MkKeyUp, MkSysKeyDown, MkSysKeyUp, MkPointer, MkPaint, MkNote, MkQuit, MkOther };
enum { NoteNone, NoteClose, NoteBlur, NoteExpose, NotePenLost, NoteSave };
enum { CapKeep, CapTake, CapDrop };
#define TAG_OF(p) ((int)(size_t)(p))

typedef UNIT_REC(q__pen) Rec;
typedef UNIT_REC(inp__touch) Ev;
typedef UNIT_REC(wl__lh) Words;
static unsigned char q[1]; /* yalniz evq_pure okur/yazar: burada model */

/* Kuyruga yazilan olaylar, sirayla; `last`: her tusun kuyruktaki son hali (1 basma, 0 birakma, -1 olay yok). */
#ifndef LOG_N
#define LOG_N 8
#endif
static struct { int kind, button, x, y, w, h, pen, touch, tip, key, ch, client; } LOG[LOG_N];
static int log_n0, log_c, ups;
static signed char last[4] = {-1, -1, -1, -1};
static int press_ok = 1; /* ev.press <-> WevKeyPress */
static int shape_ok = 1; /* ayni tusa iki kez basilmaz, basilmamis tus birakilmaz */
static signed char held0[4];

atstkind_t0ype(atstype_int) w32_ev_push(atsrefarg0_type(atstkind_type(atstype_ptrk)) b, atstkind_t0ype(atstype_int) n, Ev ev) {
  MP_CHECK(b == (void *)q && n == log_n0 + log_c && n >= 0 && n < EVQ_CAP, "olaylar sirayla kuyrugun sonuna");
  int kind = TAG_OF(ev.atslab__inp.atslab__kind), btn = TAG_OF(ev.atslab__inp.atslab__button);
  if (log_c < LOG_N) {
    LOG[log_c].kind = kind, LOG[log_c].button = btn, LOG[log_c].x = ev.atslab__inp.atslab__x, LOG[log_c].y = ev.atslab__inp.atslab__y;
    LOG[log_c].w = ev.atslab__inp.atslab__w, LOG[log_c].h = ev.atslab__inp.atslab__h, LOG[log_c].pen = ev.atslab__pen;
    LOG[log_c].touch = ev.atslab__touch, LOG[log_c].tip = TAG_OF(ev.atslab__tip), LOG[log_c].key = TAG_OF(ev.atslab__inp.atslab__key);
    LOG[log_c].ch = ev.atslab__inp.atslab__ch, LOG[log_c].client = TAG_OF(ev.atslab__inp.atslab__client);
  }
  if ((ev.atslab__press != 0) != (kind == XK_KPRESS)) press_ok = 0;
  if (btn >= 1 && btn <= 3 && (kind == XK_BPRESS || kind == XK_BREL)) {
    int now = last[btn] >= 0 ? last[btn] : held0[btn];
    if (now == (kind == XK_BPRESS)) shape_ok = 0;
    last[btn] = kind == XK_BPRESS;
    if (kind == XK_BREL) ups++;
  }
  log_c++;
  return n + 1;
}

static _Bool ext(int v) { return v >= 0 && v <= PX; }
static _Bool pos(int v) { return v >= -PX && v <= PX; }
static _Bool word(int v) { return v >= 0 && v <= 65535; }
#define BTNS_OK(d) ((size_t)(d).atslab__l <= 1 && (size_t)(d).atslab__m <= 1 && (size_t)(d).atslab__r <= 1)
#define TYPES_OK(r) \
  (pos((r).atslab__mouse.atslab__x) && pos((r).atslab__mouse.atslab__y) && (r).atslab__mouse.atslab__wheel >= -119 && (r).atslab__mouse.atslab__wheel <= 119 \
   && BTNS_OK((r).atslab__mouse.atslab__down) && word((r).atslab__pen.atslab__id) && pos((r).atslab__pen.atslab__x) && pos((r).atslab__pen.atslab__y) \
   && BTNS_OK((r).atslab__pen.atslab__down) && ext((r).atslab__size.atslab__w) && ext((r).atslab__size.atslab__h))
#define N_DOWN(d) (((d).atslab__l != 0) + ((d).atslab__m != 0) + ((d).atslab__r != 0))

/* room: isleyicinin tipindeki yer kosulu. */
static void any_rec(Rec *r, int room) {
  Rec n;
  int h = nondet_int(), e = nondet_int();
  *r = n;
  r->atslab__q = q;
  MP_ASSUME_TYPE(0 <= h && h <= e && e <= EVQ_CAP - room);
  r->atslab__qs.atslab__0 = h, r->atslab__qs.atslab__1 = e;
  MP_ASSUME_TYPE(TYPES_OK(*r));
  log_n0 = e, log_c = 0;
}
static Words any_words(void) {
  /* minwindef.h LOWORD / HIWORD: her 64 bitlik WPARAM ve LPARAM. */
  uint64_t w = nondet_ulong(), l = nondet_ulong();
  Words r;
  r.atslab__wl = (uint16_t)(w & 0xffff), r.atslab__wh = (uint16_t)((w >> 16) & 0xffff);
  r.atslab__ll = (uint16_t)(l & 0xffff), r.atslab__lh = (uint16_t)((l >> 16) & 0xffff);
  return r;
}
static int s16(int w) { return w < 32768 ? w : w - 65536; }
#define TRACK(d) (held0[1] = (d).atslab__l != 0, held0[2] = (d).atslab__m != 0, held0[3] = (d).atslab__r != 0)
/* Defter: uygulamanin kuyrukta gorecegi son hal ile ayni; olay yoksa degismez. */
#define LEDGER(d) \
  MP_CHECK(((d).atslab__l != 0) == (last[1] >= 0 ? last[1] : held0[1]) && ((d).atslab__m != 0) == (last[2] >= 0 ? last[2] : held0[2]) \
           && ((d).atslab__r != 0) == (last[3] >= 0 ? last[3] : held0[3]), "basili tus defteri kuyrukla ayni")
#define SHAPE() MP_CHECK(shape_ok, "tusa iki kez basilmaz, basilmamis tus birakilmaz")
#define SAME(f) (r.atslab__##f == o.atslab__##f)
#define SAME_BTNS(rec) (r.atslab__##rec.atslab__down.atslab__l == o.atslab__##rec.atslab__down.atslab__l && r.atslab__##rec.atslab__down.atslab__m == o.atslab__##rec.atslab__down.atslab__m \
                        && r.atslab__##rec.atslab__down.atslab__r == o.atslab__##rec.atslab__down.atslab__r)
#define QUEUE(room) \
  MP_CHECK(r.atslab__qs.atslab__1 == log_n0 + log_c && log_c <= (room) && r.atslab__qs.atslab__0 == o.atslab__qs.atslab__0 && TYPES_OK(r), "kuyruk sayaci = yazilan olaylar, yer siniri ve tip araliklari")
