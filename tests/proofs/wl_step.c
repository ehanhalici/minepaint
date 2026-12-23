/* tests/proofs/wl_step.c: Wayland durum makinesinin adimi, kuyrugu ve soket sayaclari (win_wl/wl_pure.dats), patsopt'un URETTIGI
   C uzerinde. Durum KEYFIDIR. Isleyiciler (wl_dispatch, wl_zombie) sozlesmeleriyle modellenir: wl_handler.c. */
#include "proof.h"
#include "win_wl_wl_pure_dats.c"
#define UNIT_REC(a) R_win_wl_wl_pure__##a
#define WIRE_HEAD
typedef R_win_wl_wl_pure__iface__pressure Ent;
typedef R_win_wl_wl_pure__obj__busy Buf;
typedef R_win_wl_wl_pure__name__ver Glob;
#include "wl_model.h"

typedef __typeof__(wl_ev_at(0, 0)) Ev;
static Ev LOG[EV_ROOM], HEADEV;
static int log_n0, log_n, at_i = -1;
atstkind_t0ype(atstype_int) wl_ev_push(atsrefarg0_type(atstkind_type(atstype_ptrk)) b, atstkind_t0ype(atstype_int) n, Ev ev) {
  MP_CHECK(b == (void *)q && n >= 0 && n < EVQ_CAP, "ev_push on kosulu");
  if (n - log_n0 >= 0 && n - log_n0 < EV_ROOM) LOG[n - log_n0] = ev;
  return log_n = n + 1;
}
Ev wl_ev_at(atsrefarg0_type(atstkind_type(atstype_ptrk)) b, atstkind_t0ype(atstype_int) i) {
  MP_CHECK(b == (void *)q && i >= 0 && i < EVQ_CAP, "ev_at on kosulu");
  at_i = i;
  return HEADEV;
}
static int calls, zcalls, c_s, c_z, c_opc, c_n, c_m, c_n2, c_m2, c_act;
static unsigned c_id;
static void *c_f;
typedef R_win_wl_wl_pure__n__act Prog;
static Prog handled(int n, int m) {
  Prog p;
  int a = nondet_int();
  c_n = n, c_m = m, c_n2 = nondet_int(), c_m2 = nondet_int(), c_act = a;
  MP_ASSUME_TYPE(c_n2 >= n && c_n2 <= n + EV_ROOM && c_m2 >= m && c_m2 <= m + OUT_STEP && a >= 0 && a <= 5);
  p.atslab__n = c_n2, p.atslab__m = c_m2, p.atslab__act = TAG(a);
  return p;
}
Prog wl_dispatch(atsrefarg1_type(Rec) r, atstype_boxed f, atstkind_t0ype(atstype_uint) id, atstkind_t0ype(atstype_int) s,
                 atstkind_t0ype(atstype_int) z, atstkind_t0ype(atstype_int) opc, atstkind_t0ype(atstype_int) n, atstkind_t0ype(atstype_int) m) {
  MP_CHECK(s >= 0 && z >= 8 && s + z <= IN_CAP && n >= 0 && n + EV_ROOM <= EVQ_CAP && m >= 0 && m + OUT_STEP <= OUT_CAP, "wl_dispatch on kosulu");
  calls++, c_f = f, c_id = id, c_s = s, c_z = z, c_opc = opc;
  return handled(n, m);
}
Prog wl_zombie(atstype_boxed f, atstkind_t0ype(atstype_int) opc, atstkind_t0ype(atstype_int) n, atstkind_t0ype(atstype_int) m) {
  zcalls++, c_f = f, c_opc = opc;
  return handled(n, m);
}

/* Tek adim: ilerleme, tam tuketim, yer denetimi ve dogru isleyici. */
void p_wl_step(void) {
  Rec r;
  any_rec(&r);
  Rec o = r;
  int s = o.atslab__rx.atslab__0, e = o.atslab__rx.atslab__1, h = o.atslab__qs.atslab__0, n = o.atslab__qs.atslab__1, m = o.atslab__olen;
  int wh = o.atslab__ptr.atslab__wheel, avail = e - s, size = (int)(W[1] >> 16), opc = (int)(W[1] & 0xffff);
  unsigned id = W[0];
  int ix = id < 64 ? (int)id : id >= 0xff000000u && id < 0xff000020u ? (int)(id - 0xff000000u) + 64 : -1;
  if (ix >= 0) MP_ASSUME_TYPE((size_t)objs[ix].atslab__life <= 2);
  log_n0 = log_n = n;
  __typeof__(wl_step(&r)) a = wl_step(&r);
  int fate = (int)(size_t)a.atslab__fate, act = (int)(size_t)a.atslab__act, n2 = r.atslab__qs.atslab__1;
  _Bool room = n + EV_ROOM <= EVQ_CAP, wheel = wh >= 120 || wh <= -120;
  if (room && wheel) {
    int b = wh > 0 ? 5 : 4; /* input.sats MouseBtn: BtnWheelUp 4, BtnWheelDown 5 */
    MP_CHECK(fate == StDone && act == WaNone && r.atslab__ptr.atslab__wheel == (wh > 0 ? wh - 120 : wh + 120) && n2 == n + 2, "tekerlek: bir centik");
    MP_CHECK(LOG[0].atslab__inp.atslab__kind == TAG(XK_BPRESS) && LOG[1].atslab__inp.atslab__kind == TAG(XK_BREL)
             && LOG[0].atslab__inp.atslab__button == TAG(b) && LOG[1].atslab__inp.atslab__button == TAG(b), "basma + birakma, dogru yon");
    MP_CHECK(calls + zcalls == 0 && r.atslab__rx.atslab__0 == s && r.atslab__olen == m, "tekerlek bitmeden mesaj okunmaz");
  } else {
    int want = !room ? StBlocked : avail < 8 ? StIdle : (size < 8 || size % 4) ? StBad : size > avail ? StIdle : m + OUT_STEP > OUT_CAP ? StBlocked : StDone;
    MP_CHECK(fate == want, "sonuc: eksik / bozuk / yer yok / islendi");
    MP_CHECK(r.atslab__ptr.atslab__wheel == wh, "tekerlek birikimi degismez");
    if (fate == StDone) {
      int lf = ix >= 0 ? life(ix) : FREE;
      MP_CHECK(calls == (lf == LIVE) && zcalls == (lf == ZOMBIE), "canli nesne isleyicisine, yok edilmis nesne atlayiciya, bos numara hicbirine");
      if (calls) MP_CHECK(c_s == s && c_z == size && c_id == id && c_n == n && c_m == m, "isleyici tam bu mesaji alir");
      if (calls + zcalls) MP_CHECK(c_f == objs[ix].atslab__iface && c_opc == opc && n2 == c_n2 && r.atslab__olen == c_m2 && act == c_act, "sonucu aynen islenir");
      else MP_CHECK(n2 == n && r.atslab__olen == m && act == WaNone, "bos numaranin olayi atlanir");
      MP_CHECK(r.atslab__rx.atslab__0 == s + size, "tam bir mesaj tuketilir: bayt atlanmaz, iki kez okunmaz");
    } else {
      MP_CHECK(calls + zcalls == 0 && r.atslab__rx.atslab__0 == s && n2 == n && r.atslab__olen == m && act == WaNone, "islenmeyen mesaj: hicbir sey degismez");
    }
  }
  MP_CHECK(r.atslab__rx.atslab__1 == e && r.atslab__qs.atslab__0 == h, "okunan uc ve kuyruk basi degismez");
  MP_CHECK(r.atslab__rx.atslab__0 <= e && n2 <= EVQ_CAP && r.atslab__olen <= OUT_CAP, "sayaclar araliginda");
  MP_END();
}

/* Kuyruktan alma: bastaki olay, tam bir kez; bosalinca basa doner; kopuk baglanti kapatma olayi verir. */
void p_wl_pop(void) {
  Rec r;
  any_rec(&r);
  Rec o = r;
  __CPROVER_havoc_object(&HEADEV);
  int h = o.atslab__qs.atslab__0, n = o.atslab__qs.atslab__1;
  log_n0 = 0;
  int c = wl_queued(&r);
  MP_CHECK(c == (h < n ? n - h : o.atslab__lost ? 1 : 0), "bekleyen olay sayisi");
  if (h == n && o.atslab__lost) MP_CHECK(LOG[0].atslab__inp.atslab__kind == TAG(XK_CLIENT) && LOG[0].atslab__inp.atslab__client == TAG(0), "kopuk baglanti: kapatma istegi");
  if (c > 0) {
    int at = r.atslab__qs.atslab__0;
    MP_CHECK(at == (h < n ? h : 0), "sira degismez");
    wl_pop(&r);
    Ev ev = wl_cur(&r);
    MP_CHECK(at_i == at && ev.atslab__inp.atslab__kind == HEADEV.atslab__inp.atslab__kind && ev.atslab__inp.atslab__x == HEADEV.atslab__inp.atslab__x
             && ev.atslab__inp.atslab__y == HEADEV.atslab__inp.atslab__y && ev.atslab__pen == HEADEV.atslab__pen, "bastaki olay aynen");
    int h2 = r.atslab__qs.atslab__0, n2 = r.atslab__qs.atslab__1;
    MP_CHECK(n2 - h2 == c - 1 && (n2 == h2 ? n2 == 0 : h2 == at + 1), "bir olay azalir");
  }
  MP_END();
}

/* Soket sayaclari: alinan bayt kaybolmaz, gonderilen bayt ikinci kez gonderilmez. */
atstkind_t0ype(atstype_int) wl_bytes_compact(atsrefarg0_type(atstkind_type(atstype_ptrk)) b, atstkind_t0ype(atstype_int) s, atstkind_t0ype(atstype_int) e) { return e - s; }
atstkind_t0ype(atstype_int) wl_out_compact(atsrefarg0_type(atstkind_type(atstype_ptrk)) b, atstkind_t0ype(atstype_int) s, atstkind_t0ype(atstype_int) e) { return e - s; }
void p_wl_socket(void) {
  Rec r;
  any_rec(&r);
  Rec o = r;
  int k = nondet_int(), t = nondet_int(), left = o.atslab__rx.atslab__1 - o.atslab__rx.atslab__0;
  MP_ASSUME_TYPE(0 <= k && k <= IN_CAP && 0 <= t && t <= OUT_CAP);
  int f = wl_rx_start(&r);
  MP_CHECK(f == left && r.atslab__rx.atslab__0 == 0 && r.atslab__rx.atslab__1 == left, "islenmemis baytlar basta");
  wl_rx_add(&r, k);
  MP_CHECK(r.atslab__rx.atslab__1 == (left + k <= IN_CAP ? left + k : left), "alinan k bayt eklenir");
  wl_tx_sent(&r, t);
  MP_CHECK(r.atslab__olen == (t <= o.atslab__olen ? o.atslab__olen - t : o.atslab__olen) && r.atslab__olen >= 0, "gonderilen t bayt duser");
  MP_END();
}
