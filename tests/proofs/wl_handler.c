/* tests/proofs/wl_handler.c: Wayland olay isleyicileri (win_wl/handler_pure.dats wl_dispatch, wl_zombie), patsopt'un URETTIGI C
   uzerinde. Durum, mesaj sozcukleri, islem numarasi ve boy KEYFIDIR; varsayim yalniz tip araliklaridir. IFACE: hedef nesnenin
   arayuzu (proto_pure.sats K_ - 1); 26 kosu birlikte butun arayuzleri kapsar. */
#include "proof.h"
#include "win_wl_handler_pure_dats.c"
#define UNIT_REC(a) R_win_wl_handler_pure__##a
#define WIRE_IN
typedef R_win_wl_handler_pure__iface__pressure Ent;
typedef R_win_wl_handler_pure__obj__busy Buf;
typedef R_win_wl_handler_pure__name__ver Glob;
#include "wl_model.h"

typedef R_win_wl_handler_pure__inp__pen Ev;
static Ev LOG[EV_ROOM]; /* kuyruga yazilan olaylar */
static int log_n0, log_n;

/* wl.evq: ev_push yalniz n. yeri yazar. */
atstkind_t0ype(atstype_int) wl_ev_push(atsrefarg0_type(atstkind_type(atstype_ptrk)) b, atstkind_t0ype(atstype_int) n, Ev ev) {
  MP_CHECK(b == (void *)q && n == log_n && n < EVQ_CAP && n - log_n0 < EV_ROOM, "olaylar sirayla kuyrugun sonuna");
  if (n - log_n0 >= 0 && n - log_n0 < EV_ROOM) LOG[n - log_n0] = ev;
  return log_n = n + 1;
}
/* keymap_pure.sats key_hit: KeyHit tipinin her degeri. */
R_win_wl_handler_pure__name__ch wl_key_hit(atsrefarg0_type(atstkind_type(atstype_ptrk)) t, atstkind_t0ype(atstype_uint) k, atstkind_t0ype(atstype_int) mods, atstkind_t0ype(atstype_uint) g) {
  R_win_wl_handler_pure__name__ch h;
  int c = nondet_int(), i = nondet_int();
  MP_CHECK(t == (void *)keys && mods >= 0 && mods <= 5, "key_hit on kosulu");
  MP_ASSUME_TYPE(i >= 0 && i <= 4 && c >= 0 && c <= 127);
  h.atslab__name = TAG(i), h.atslab__ch = c;
  return h;
}
/* open_pure.dats glob_name: ad karsilastirmasi wl_bytes_are modelindedir. */
atstkind_type(atstype_ptrk) wl_glob_name(atstkind_t0ype(atstype_int) i) {
  MP_CHECK(i >= 0 && i < 9, "glob_name on kosulu");
  return (void *)"g";
}
/* present_pure.dats set_cursor (wl.set_cursor): ya hicbir sey ya 24 bayt. */
atstkind_t0ype(atstype_int) wl_set_cursor(atsrefarg1_type(Rec) r, atstkind_t0ype(atstype_int) m) {
  MP_CHECK(m == out_n && m + 24 <= OUT_CAP, "set_cursor on kosulu");
  if (nondet_bool()) out_n = m + 24;
  return out_n;
}

void p_wl_dispatch(void) {
  Rec r;
  any_rec(&r);
  Rec o = r;
  int s = nondet_int(), z = nondet_int(), opc = nondet_int(), n = nondet_int(), m = o.atslab__olen;
  unsigned id = nondet_uint();
  MP_ASSUME_TYPE(0 <= s && s <= IN_CAP && 8 <= z && z <= 65535);
  MP_ASSUME_TYPE(s + z <= IN_CAP && z % 4 == 0);
  MP_ASSUME_TYPE(0 <= opc && opc <= 65535);
  MP_ASSUME_TYPE(0 <= n && n <= EVQ_CAP - EV_ROOM && m <= OUT_CAP - OUT_STEP);
  msg_s = s, msg_z = z, log_n0 = log_n = n;
  __typeof__(wl_dispatch(&r, TAG(IFACE), id, s, z, opc, n, m)) a = wl_dispatch(&r, TAG(IFACE), id, s, z, opc, n, m);
  int n2 = a.atslab__n, m2 = a.atslab__m, act = (int)(size_t)a.atslab__act;
  MP_CHECK(n2 == log_n && n2 >= n && n2 <= n + EV_ROOM, "olay sayisi = yazilan olaylar");
  MP_CHECK(m2 == out_n && m2 >= m && m2 <= m + OUT_STEP, "doluluk = yazilan son bayt: arada bosluk yok");
  MP_CHECK(act == WaNone || (act == WaKeymap && IFACE == K_keyboard && opc == 0) || (act == WaBareWindow && IFACE == K_deco)
           || (act == WaError && IFACE == K_display && opc == 0) || act == WaBad, "kabuga birakilan is yalniz kendi olayindan");
  if (act == WaBad) MP_CHECK(n2 == n && m2 == m, "bicimsiz mesaj olay ve istek uretmez");
  MP_CHECK(r.atslab__q4 == o.atslab__q4 && r.atslab__lost == o.atslab__lost && r.atslab__olen == o.atslab__olen
           && r.atslab__rx.atslab__0 == o.atslab__rx.atslab__0 && r.atslab__rx.atslab__1 == o.atslab__rx.atslab__1
           && r.atslab__qs.atslab__0 == o.atslab__qs.atslab__0 && r.atslab__qs.atslab__1 == o.atslab__qs.atslab__1, "tampon ve kuyruk sayaclari adimindir");
  MP_CHECK(pos(r.atslab__ptr.atslab__x) && pos(r.atslab__ptr.atslab__y) && pos(r.atslab__pen.atslab__x) && pos(r.atslab__pen.atslab__y)
           && r.atslab__ptr.atslab__wheel >= -7680 && r.atslab__ptr.atslab__wheel <= 7680 && r.atslab__pen.atslab__p >= 0 && r.atslab__pen.atslab__p <= PX
           && r.atslab__kb.atslab__mods >= 0 && r.atslab__kb.atslab__mods <= 5 && r.atslab__kb.atslab__rate >= 0 && r.atslab__kb.atslab__rate <= 1000
           && ext(r.atslab__cfg.atslab__np.atslab__w) && ext(r.atslab__cfg.atslab__np.atslab__h) && ext(r.atslab__cfg.atslab__nl.atslab__w) && ext(r.atslab__cfg.atslab__nl.atslab__h),
           "tip araliklari korunur");
  MP_CHECK((r.atslab__cfg.atslab__acked != 0) == (o.atslab__cfg.atslab__acked != 0), "onay yalniz wl_commit'te verilir");
  MP_CHECK(r.atslab__cfg.atslab__pend || !o.atslab__cfg.atslab__pend, "bekleyen configure dusmez");
#if IFACE == 9 /* wl_pointer.motion / button: anlam */
  if (opc == 2 && z >= 20) {
    int fx = wl_int_of_word(W[3]), fy = wl_int_of_word(W[4]); /* wl.word_int */
    int64_t px = ((int64_t)fx * o.atslab__q4) >> 10, py = ((int64_t)fy * o.atslab__q4) >> 10; /* floor */
    _Bool ok = px >= -PX && px <= PX && py >= -PX && py <= PX && fx >= -16776960 && fx <= 16776960 && fy >= -16776960 && fy <= 16776960;
    MP_CHECK(n2 == n + 1 && LOG[0].atslab__inp.atslab__kind == TAG(ok ? XK_MOTION : XK_OOR), "hareket: tek olay, aralik disi ret");
    if (ok) MP_CHECK(LOG[0].atslab__inp.atslab__x == px && LOG[0].atslab__inp.atslab__y == py, "konum = floor (24.8 * q / 1024)");
  }
  if (opc == 3 && z >= 24) {
    uint32_t b = W[4], st = W[5];
    int tag = b == 0x110 ? 1 : b == 0x112 ? 2 : b == 0x111 ? 3 : 0; /* input.sats MouseBtn: None, Left, Middle, Right */
    int at = st == 1 ? n + 1 : n;
    MP_CHECK(n2 == at + 1 && LOG[at - n].atslab__inp.atslab__kind == TAG(st == 1 ? XK_BPRESS : XK_BREL) && LOG[at - n].atslab__inp.atslab__button == TAG(tag),
             "tus: basma ya da birakma, dogru dugme");
    if (st == 1) MP_CHECK(LOG[0].atslab__inp.atslab__kind == TAG(XK_PEN) && LOG[0].atslab__pen == -1, "basmadan once basincsiz ornek");
  }
#endif
#if IFACE == 24 /* zwp_tablet_tool_v2 */
#define PENDING(p) ((size_t)(p).atslab__left != 0) + ((size_t)(p).atslab__mid != 0) + ((size_t)(p).atslab__right != 0)
  if (id > 0 && (opc == 8 || opc == 9 || opc == 17 && z >= 20))
    MP_CHECK(n2 > n ? n2 == n + 1 + (o.atslab__pen.atslab__moved ? 1 : 0) + PENDING(o.atslab__pen) : PENDING(r.atslab__pen) >= PENDING(o.atslab__pen),
             "birikmis basma/birakma dusmez: ya durur ya kuyruga yazilir");
  if (id > 0 && opc == 18 && z >= 12) {
    MP_CHECK(n2 == n + 1 + (o.atslab__pen.atslab__moved ? 1 : 0) + PENDING(o.atslab__pen), "kare: ornek, hareket ve her tus degisimi");
    MP_CHECK(LOG[0].atslab__inp.atslab__kind == TAG(XK_PEN) && LOG[0].atslab__pen >= -1 && LOG[0].atslab__pen <= PX, "kare once kalem ornegi yazar");
    MP_CHECK(PENDING(r.atslab__pen) == 0 && !r.atslab__pen.atslab__moved, "kare birikenleri bitirir");
  }
#endif
  MP_END();
}

/* Yok edilmis nesne: olay ve istek uretmez; yalniz klavye haritasinin dosya taniticisi kapatilir. */
void p_wl_zombie(void) {
  int f = nondet_int(), opc = nondet_int(), n = nondet_int(), m = nondet_int();
  MP_ASSUME_TYPE(0 <= f && f < 26 && 0 <= opc && opc <= 65535);
  __typeof__(wl_zombie(TAG(f), opc, n, m)) a = wl_zombie(TAG(f), opc, n, m);
  MP_CHECK(a.atslab__n == n && a.atslab__m == m, "olay ve istek yok");
  MP_CHECK((int)(size_t)a.atslab__act == (f == K_keyboard && opc == 0 ? WaDropFd : WaNone), "haritanin taniticisi kapatilir");
  MP_END();
}
