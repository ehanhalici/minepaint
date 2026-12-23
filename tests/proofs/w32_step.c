/* tests/proofs/w32_step.c: Win32 olay durum makinesi (win_win32/w32_pure.dats): bakis, fare, tekerlek, klavye, kuyruk; patsopt'un
   URETTIGI C uzerinde, keyfi durum ve keyfi iletiyle. */
#include "proof.h"
#ifdef WHEEL
#define LOG_N 2
#endif
#include "win_win32_w32_pure_dats.c"
#define UNIT_REC(a) R_win_win32_w32_pure__##a
#include "w32_model.h"

static int at_i = -1;
static Ev HEADEV;
Ev w32_ev_at(atsrefarg0_type(atstkind_type(atstype_ptrk)) b, atstkind_t0ype(atstype_int) i) {
  MP_CHECK(b == (void *)q && i >= 0 && i < EVQ_CAP, "ev_at on kosulu");
  at_i = i;
  return HEADEV;
}
static unsigned any_ms(void) { return nondet_uint(); }
#ifdef WHEEL
/* event_pure.dats'in iki kurucusu, yalniz iddialarda okunan alanlariyla (zaman bolmesi her olayda yeniden cozulmesin: w32.time). */
Ev w32_point_ev(atstype_boxed k, atstkind_t0ype(atstype_int) x, atstkind_t0ype(atstype_int) y, atstype_boxed b, atstkind_t0ype(atstype_uint) ms) {
  static const Ev zero;
  Ev e = zero;
  e.atslab__inp.atslab__kind = k, e.atslab__inp.atslab__x = x, e.atslab__inp.atslab__y = y, e.atslab__inp.atslab__button = b;
  return e;
}
Ev w32_plain_ev(atstype_boxed k) {
  static const Ev zero;
  Ev e = zero;
  e.atslab__inp.atslab__kind = k, e.atslab__inp.atslab__button = TAG(0);
  return e;
}
#endif

void p_w32_look(void) {
  Rec r;
  any_rec(&r, 5);
  Rec o = r;
  TRACK(o.atslab__mouse.atslab__down);
  UNIT_REC(w__capture) l;
  l.atslab__w = nondet_int(), l.atslab__h = nondet_int(), l.atslab__focus = nondet_bool(), l.atslab__capture = nondet_bool();
  int w = l.atslab__w, h = l.atslab__h, ok = ext(w) && ext(h);
  int conf = ok && w > 0 && h > 0 && (w != o.atslab__size.atslab__w || h != o.atslab__size.atslab__h), bad = !ok && !o.atslab__size_bad;
  int blur = o.atslab__focus && !l.atslab__focus, up = l.atslab__capture ? 0 : N_DOWN(o.atslab__mouse.atslab__down);
  w32_look(&r, l);
  QUEUE(5);
  LEDGER(r.atslab__mouse.atslab__down);
  SHAPE();
  MP_CHECK(log_c == (conf || bad) + blur + up && ups == up, "yalniz degisen boyut, odak kaybi ve birakmalar");
  if (conf) MP_CHECK(LOG[0].kind == XK_CONF && LOG[0].w == w && LOG[0].h == h, "yeni boyut");
  if (bad) MP_CHECK(LOG[0].kind == XK_OOR, "aralik disi boyut bir kez");
  if (blur) MP_CHECK(LOG[conf || bad].kind == XK_FOCUSOUT, "odak kaybi");
  if (ok && w > 0 && h > 0) MP_CHECK(r.atslab__size.atslab__w == w && r.atslab__size.atslab__h == h, "eski boyut kalmaz");
  if (!l.atslab__capture) MP_CHECK(N_DOWN(r.atslab__mouse.atslab__down) == 0, "yakalama yokken basili fare tusu kalmaz");
  MP_CHECK((r.atslab__focus != 0) == (l.atslab__focus != 0) && SAME_BTNS(pen), "odak okunan degerdir, kalem degismez");
  MP_END();
}

void p_w32_mouse(void) {
  Rec r;
  any_rec(&r, 4);
  Rec o = r;
  TRACK(o.atslab__mouse.atslab__down);
  Words w = any_words();
  int k = nondet_int(), b = nondet_int(), x = s16(w.atslab__ll), y = s16(w.atslab__lh);
  MP_ASSUME_TYPE(k >= 0 && k <= MkOther && b >= 0 && b <= 3); /* msg_button: w32.msg_kind */
  int cap = TAG_OF(w32_mouse(&r, TAG(k), TAG(b), w, any_ms()));
  QUEUE(4);
  LEDGER(r.atslab__mouse.atslab__down);
  SHAPE();
  int n0 = N_DOWN(o.atslab__mouse.atslab__down), n1 = N_DOWN(r.atslab__mouse.atslab__down), last_ev = log_c - 1;
  if (k == MkMove) {
    int m = w.atslab__wl, same = o.atslab__mouse.atslab__seen && o.atslab__mouse.atslab__x == x && o.atslab__mouse.atslab__y == y;
    MP_CHECK((!r.atslab__mouse.atslab__down.atslab__l || (m & 1)) && (!r.atslab__mouse.atslab__down.atslab__m || (m & 16)) && (!r.atslab__mouse.atslab__down.atslab__r || (m & 2)),
             "Windows'a gore basili olmayan tus basili kalmaz");
    MP_CHECK(log_c == ups + !same, "her gercek hareket tam bir olaydir");
    if (!same) MP_CHECK(LOG[last_ev].kind == XK_MOTION && LOG[last_ev].x == x && LOG[last_ev].y == y, "hareket iletinin konumundadir");
  } else if (k == MkPress) {
    MP_CHECK(LOG[last_ev].kind == XK_BPRESS && LOG[last_ev].button == b && LOG[last_ev].x == x && LOG[last_ev].y == y, "basma iletinin konumundadir");
    MP_CHECK(LOG[last_ev - 1].kind == XK_PEN && LOG[last_ev - 1].pen == -1 && LOG[last_ev - 1].tip == 0, "once basincsiz ornek");
    MP_CHECK(log_c == 2 + (b != 0 && held0[b]), "yalniz eksik birakma eklenir");
  } else if (k == MkRelease) {
    MP_CHECK(log_c == (b == 0 || held0[b]), "basilmamis tusun birakmasi yazilmaz");
    if (log_c) MP_CHECK(LOG[0].kind == XK_BREL && LOG[0].button == b && LOG[0].x == x && LOG[0].y == y, "birakma iletinin konumundadir");
  } else MP_CHECK(log_c == 0 && cap == CapKeep, "fare olmayan ileti");
  MP_CHECK(cap == CapDrop ? n0 > 0 && n1 == 0 : cap == CapTake ? n1 > 0 && k == MkPress : (n1 > 0) == (n0 > 0), "yakalama: ilk tusla alinir, son tusla birakilir");
  MP_CHECK(SAME_BTNS(pen) && SAME(mouse.atslab__wheel), "kalem ve tekerlek degismez");
  MP_END();
}

void p_w32_wheel(void) {
  Rec r;
  any_rec(&r, 549);
  Rec o = r;
  Words w = any_words();
  UNIT_REC(ox__oy) g;
  g.atslab__ox = nondet_int(), g.atslab__oy = nondet_int();
  int64_t x = (int64_t)s16(w.atslab__ll) - g.atslab__ox, y = (int64_t)s16(w.atslab__lh) - g.atslab__oy;
  int ok = pos(g.atslab__ox) && pos(g.atslab__oy) && x >= -PX && x <= PX && y >= -PX && y <= PX;
  int d = -s16(w.atslab__wh), l0 = o.atslab__mouse.atslab__wheel;
  MP_ASSUME_TYPE(d >= -600 && d <= 600); /* SINIR: ispat satirinda yazili; butun adimlar w32.wheel_turn */
  int turn = (d > 0 && l0 < 0) || (d < 0 && l0 > 0);
  w32_wheel(&r, w, g, any_ms());
  QUEUE(549);
  int l1 = r.atslab__mouse.atslab__wheel;
  if (!ok) MP_CHECK(log_c == 1 && LOG[0].kind == XK_OOR && l1 == l0, "aralik disi konum: ret");
  else {
    int up = log_c > 0 && LOG[0].button == 4, steps = log_c / 2;
    MP_CHECK(log_c % 2 == 0 && (up ? -120 : 120) * steps + l1 == (turn ? 0 : l0) + d, "donus kaybolmaz: centik * 120 + kalan = birikmis + gelen");
    if (log_c) MP_CHECK(LOG[0].kind == XK_BPRESS && LOG[1].kind == XK_BREL && LOG[0].button == LOG[1].button && (LOG[0].button == 4 || LOG[0].button == 5)
                        && LOG[0].x == x && LOG[0].y == y, "basma + birakma, istemci konumunda");
  }
  MP_CHECK(SAME_BTNS(mouse) && SAME_BTNS(pen), "tuslar degismez");
  MP_END();
}

/* Centik sayisi ve artik: butun 2^16 adim ve butun artiklar. */
void p_w32_wheel_turn(void) {
  int l0 = nondet_int(), d = nondet_int();
  MP_ASSUME_TYPE(l0 >= -119 && l0 <= 119 && d >= -32767 && d <= 32768);
  __typeof__(w32_wheel_turn(l0, d)) t = w32_wheel_turn(l0, d);
  int turn = (d > 0 && l0 < 0) || (d < 0 && l0 > 0), k = t.atslab__steps, l1 = t.atslab__left;
  MP_CHECK(k >= 0 && k <= 274 && l1 >= -119 && l1 <= 119, "centik ve artik siniri");
  MP_CHECK((t.atslab__down ? 120 : -120) * k + l1 == (turn ? 0 : l0) + d, "donus kaybolmaz: centik * 120 + kalan = birikmis + gelen");
  if (k > 0) MP_CHECK((t.atslab__down != 0) == (d > 0), "yon gelen adimindir");
  MP_END();
}

void p_w32_key(void) {
  Rec r;
  any_rec(&r, 2);
  Rec o = r;
  Words w = any_words();
  UNIT_REC(lctrl__shift) m;
  m.atslab__lctrl = nondet_bool(), m.atslab__rctrl = nondet_bool(), m.atslab__ralt = nondet_bool(), m.atslab__shift = nondet_bool();
  int down = nondet_bool(), vk = w.atslab__wl, rep = (w.atslab__lh & 0x4000) != 0;
  int ctrl = m.atslab__rctrl || (m.atslab__lctrl && !m.atslab__ralt);
  /* window/win_event_pure.sats KeyName: 0 Escape, 1 Space, 2 Undo, 3 Redo, 4 Other */
  int name = vk == 0x1B ? 0 : vk == 0x20 ? 1 : (vk == 'Z' && ctrl) ? (m.atslab__shift ? 3 : 2) : 4;
  int ch = vk >= '0' && vk <= '9' ? vk : vk >= 'A' && vk <= 'F' ? vk - 'A' + 'a' : vk >= 0x60 && vk <= 0x69 ? vk - 0x60 + '0' : vk == 8 ? 8 : vk == 13 ? 13 : 0;
  w32_key(&r, down, w, m, any_ms());
  QUEUE(2);
  MP_CHECK(log_c == 1 + (down && rep), "tekrar: birakma + basma cifti");
  if (down && rep) MP_CHECK(LOG[0].kind == XK_KREL && LOG[0].key == name, "ciftin birakmasi");
  MP_CHECK(LOG[log_c - 1].kind == (down ? XK_KPRESS : XK_KREL) && LOG[log_c - 1].key == name && LOG[log_c - 1].ch == ch, "ad ve karakter: her sanal tus ve degistirici");
  MP_CHECK(press_ok, "press yalniz basma olayinda (rec_peek)");
  MP_CHECK(SAME_BTNS(mouse) && SAME_BTNS(pen), "tuslar degismez");
  MP_END();
}

void p_w32_pop(void) {
  Rec r;
  any_rec(&r, 0);
  Rec o = r;
  __CPROVER_havoc_object(&HEADEV);
  int h = o.atslab__qs.atslab__0, n = o.atslab__qs.atslab__1, c = w32_rec_count(&r);
  MP_CHECK(c == n - h, "bekleyen olay sayisi");
  MP_CHECK((w32_rec_room(&r) != 0) == (n + 600 <= EVQ_CAP), "yer sinamasi tipteki kosuldur");
  __typeof__(w32_rec_peek(&r)) p = w32_rec_peek(&r);
  MP_CHECK((p.atslab__present != 0) == (c > 0), "bakis: olay var mi");
  if (c > 0) MP_CHECK(at_i == h && (p.atslab__is_press != 0) == (HEADEV.atslab__press != 0) && p.atslab__key == HEADEV.atslab__inp.atslab__key
                      && p.atslab__key_time == HEADEV.atslab__inp.atslab__key_time, "bakis bastaki olaydir");
  w32_rec_pop(&r);
  Ev ev = w32_rec_cur(&r);
  int h2 = r.atslab__qs.atslab__0, n2 = r.atslab__qs.atslab__1;
  if (c > 0) {
    MP_CHECK(at_i == h && ev.atslab__inp.atslab__kind == HEADEV.atslab__inp.atslab__kind && ev.atslab__inp.atslab__x == HEADEV.atslab__inp.atslab__x
             && ev.atslab__inp.atslab__y == HEADEV.atslab__inp.atslab__y && ev.atslab__pen == HEADEV.atslab__pen && ev.atslab__touch == HEADEV.atslab__touch, "bastaki olay aynen");
    MP_CHECK(n2 - h2 == c - 1 && (c > 1 ? h2 == h + 1 && n2 == n : n2 == 0), "tam bir olay alinir; bosalan kuyruk basa doner");
  } else MP_CHECK(ev.atslab__inp.atslab__kind == TAG(XK_OTHER) && n2 == h2, "bos kuyruk: WevOther");
  MP_END();
}
