/* tests/proofs/wl_present.c: kare gonderimi, configure onayi ve imlec (win_wl/present_pure.dats), patsopt'un URETTIGI C uzerinde. */
#include "proof.h"
#include "win_wl_present_pure_dats.c"
#define UNIT_REC(a) R_win_wl_present_pure__##a
typedef R_win_wl_present_pure__obj__busy Buf;
typedef struct { void *atslab__iface, *atslab__life; int atslab__eraser, atslab__pressure; } Ent; /* yalniz obj_pure okur/yazar: burada model */
typedef unsigned Glob;
#include "wl_model.h"
typedef R_win_wl_present_pure__w__h Size;
typedef R_win_wl_present_pure__x0__y1 Dmg;
typedef R_win_wl_present_pure__iface__id Obj;

/* obj_pure (wl.obj_*): obj_room dogruysa iki numara da alinir. */
static _Bool room;
static int taken, retired;
atstkind_t0ype(atstype_bool) wl_obj_room(atsrefarg0_type(atstkind_type(atstype_ptrk)) t) { return room = nondet_bool(); }
Obj wl_obj_new(atsrefarg0_type(atstkind_type(atstype_ptrk)) t, atstype_boxed f) {
  Obj o;
  MP_CHECK(room && taken < 2, "numara yalniz obj_room dogruysa istenir");
  o.atslab__iface = f, o.atslab__id = 40 + taken++;
  return o;
}
atsvoid_t0ype wl_obj_retire(atsrefarg0_type(atstkind_type(atstype_ptrk)) t, Obj o) { MP_CHECK(o.atslab__id > 0, "NULL nesne yok edilmez"); retired++; }
Obj wl_obj_null(atstype_boxed f) { Obj o; o.atslab__iface = f, o.atslab__id = 0; return o; }
atstkind_t0ype(atstype_bool) wl_obj_some(Obj o) { return o.atslab__id > 0; }

/* Kare gonderimi: yuzeye tampon ancak onaydan sonra baglanir; onay ancak goruntu yeni boydaysa ya da eski boyda da degilse. */
void p_wl_commit(void) {
  Rec r;
  any_rec(&r);
  Rec o = r;
  int k = nondet_int(), m = o.atslab__olen;
  Size img;
  Dmg a, b;
  MP_ASSUME_TYPE(0 <= k && k < 4 && ext(img.atslab__w) && ext(img.atslab__h));
#define DMG(d) MP_ASSUME_TYPE(ext(d.atslab__x0) && ext(d.atslab__y0) && ext(d.atslab__x1) && ext(d.atslab__y1))
  DMG(a);
  DMG(b);
  Buf bk = bufs[k];
  _Bool sent = wl_commit(&r, k, img, a, b) != 0;
  int m2 = r.atslab__olen;
  _Bool same_new = img.atslab__w == o.atslab__cfg.atslab__np.atslab__w && img.atslab__h == o.atslab__cfg.atslab__np.atslab__h;
  _Bool same_old = img.atslab__w == o.atslab__cfg.atslab__cp.atslab__w && img.atslab__h == o.atslab__cfg.atslab__cp.atslab__h;
  if (sent) {
    MP_CHECK(r.atslab__cfg.atslab__acked, "tampon yalniz onaylanmis pencereye baglanir");
    MP_CHECK(bufs[k].atslab__busy && bk.atslab__obj.atslab__id > 0, "gonderilen yer bilesimcidedir: release'e dek yazilmaz");
    MP_CHECK(m2 >= m + 28 && m2 <= m + 128 && OW[(m2 - m) / 4 - 2] == o.atslab__ids.atslab__surface.atslab__id && OW[(m2 - m) / 4 - 1] == (8u << 16 | 6u),
             "son istek pencere yuzeyinin commit'idir");
  } else {
    MP_CHECK(m2 == m && bufs[k].atslab__busy == bk.atslab__busy, "gonderilmeyen kare hicbir sey yazmaz");
  }
  if (r.atslab__cfg.atslab__pend != o.atslab__cfg.atslab__pend) {
    MP_CHECK(o.atslab__cfg.atslab__pend && (same_new || !same_old), "onay kosulu");
    MP_CHECK(OW[0] == o.atslab__ids.atslab__xdg.atslab__id && OW[1] == (12u << 16 | 4u) && OW[2] == o.atslab__cfg.atslab__ser,
             "ilk istek o configure'un ack'i");
  }
  MP_END();
}

/* Tampon acma: yerdeki eski tampon yok edilir, havuz + tampon + havuzun birakilmasi; olmazsa numara tuketilmez. */
void p_wl_shm(void) {
  Rec r;
  any_rec(&r);
  Rec o = r;
  int k = nondet_int(), m = o.atslab__olen, w = nondet_int(), h = nondet_int();
  R_win_wl_present_pure__1__2 d;
  MP_ASSUME_TYPE(0 <= k && k < 4 && 1 <= w && w <= 8192 && 1 <= h && h <= 8192);
  d.atslab__1 = w, d.atslab__2 = h;
  Buf bk = bufs[k];
  _Bool ok = wl_shm_buffer(&r, k, d) != 0;
  int old8 = bk.atslab__obj.atslab__id > 0 ? 8 : 0, at = old8 / 4;
  if (ok) {
    MP_CHECK(r.atslab__olen == m + old8 + 56 && taken == 2, "istekler: eski tamponun yok edilmesi, create_pool, create_buffer, destroy");
    MP_CHECK(OW[at] == o.atslab__ids.atslab__shm.atslab__id && OW[at + 2] == 40 && OW[at + 3] == 4u * ((unsigned)h * (unsigned)w), "havuz boyu = 4 w h");
    MP_CHECK(OW[at + 4] == 40 && OW[at + 6] == 41 && OW[at + 7] == 0 && OW[at + 8] == (unsigned)w && OW[at + 9] == (unsigned)h && OW[at + 10] == 4u * (unsigned)w && OW[at + 11] == 1,
             "tampon: w x h, satir 4 w, XRGB8888");
    MP_CHECK(bufs[k].atslab__obj.atslab__id == 41 && !bufs[k].atslab__busy, "yer yeni tampona aittir ve bostur");
  } else {
    MP_CHECK(taken == 0 || o.atslab__ids.atslab__shm.atslab__id == 0, "basarisizlikta numara tuketilmez");
    MP_CHECK(r.atslab__olen == m || (r.atslab__olen == m + 8 && old8), "basarisizlikta en cok eski tampon yok edilir");
  }
  MP_END();
}

/* Ekran karti tamponu: create_params, add, create_immed ve params'in birakilmasi; olmazsa numara tuketilmez. */
void p_wl_dma(void) {
  Rec r;
  any_rec(&r);
  Rec o = r;
  int k = nondet_int(), m = o.atslab__olen;
  R_win_wl_present_pure__size__lo b;
  MP_ASSUME_TYPE(0 <= k && k < 4 && ext(b.atslab__size.atslab__w) && ext(b.atslab__size.atslab__h));
  Buf bk = bufs[k];
  _Bool ok = wl_dma_buffer(&r, k, b) != 0;
  int old8 = bk.atslab__obj.atslab__id > 0 ? 8 : 0, at = old8 / 4;
  unsigned g = o.atslab__ids.atslab__dmabuf.atslab__id;
  if (ok) {
    MP_CHECK(r.atslab__olen == m + old8 + 76 && taken == 2 && retired == (old8 ? 2 : 1), "istekler: eski tamponun yok edilmesi, create_params, add, create_immed, destroy");
    MP_CHECK(OW[at] == g && g > 0 && OW[at + 1] == (12u << 16 | 1u) && OW[at + 2] == 40, "params ekran karti nesnesinden dogar");
    MP_CHECK(OW[at + 3] == 40 && OW[at + 4] == (28u << 16 | 1u) && OW[at + 5] == 0 && OW[at + 6] == b.atslab__offset && OW[at + 7] == b.atslab__stride && OW[at + 8] == b.atslab__hi && OW[at + 9] == b.atslab__lo,
             "tek duzlem: yer, satir ve duzen aynen");
    MP_CHECK(OW[at + 10] == 40 && OW[at + 11] == (28u << 16 | 3u) && OW[at + 12] == 41 && OW[at + 13] == (unsigned)b.atslab__size.atslab__w && OW[at + 14] == (unsigned)b.atslab__size.atslab__h && OW[at + 15] == 0x34325258u && OW[at + 16] == 0,
             "tampon: w x h, XRGB8888, bayrak yok");
    MP_CHECK(OW[at + 17] == 40 && OW[at + 18] == (8u << 16), "params hemen birakilir");
    MP_CHECK(bufs[k].atslab__obj.atslab__id == 41 && !bufs[k].atslab__busy, "yer yeni tampona aittir ve bostur");
  } else {
    MP_CHECK(taken == 0, "basarisizlikta numara tuketilmez");
    MP_CHECK(r.atslab__olen == m || (r.atslab__olen == m + 8 && old8), "basarisizlikta en cok eski tampon yok edilir");
  }
  MP_END();
}

void p_wl_set_cursor(void) {
  Rec r;
  any_rec(&r);
  int m = out_n;
  MP_ASSUME_TYPE(m + 24 <= OUT_CAP);
  int k = wl_set_cursor(&r, m);
  MP_CHECK((k == m || k == m + 24) && k == out_n, "ya hicbir sey ya 24 bayt yazar");
  if (k == m + 24) MP_CHECK(OW[2] == r.atslab__ptr.atslab__serial && OW[3] == r.atslab__ids.atslab__cursor.atslab__id && OW[4] == 12 && OW[5] == 12, "set_cursor: giris serisi, imlec yuzeyi, orta nokta");
  MP_END();
}

/* Imlec: her olcekte goruntu havuza sigar, piksel tanimli ve saga-sola / yukari-asagi bakisimli. */
void p_wl_cursor(void) {
  int q4 = nondet_int(), x = nondet_int(), y = nondet_int();
  MP_ASSUME_TYPE(4 <= q4 && q4 <= 12);
  int c = 6 * q4; /* cursor_side: 6 q ya da 24 */
  MP_ASSUME_TYPE(0 <= x && x < c && 0 <= y && y < c);
  unsigned p = wl_cursor_word(c, x, y);
  MP_CHECK(4 * c * c <= 20736, "4 c c <= CURSOR_BYTES");
  MP_CHECK(p == 0xff000000u || p == 0xffffffffu || p == 0, "siyah, beyaz ya da saydam");
  MP_CHECK(p == wl_cursor_word(c, c - 1 - x, y) && p == wl_cursor_word(c, x, c - 1 - y) && p == wl_cursor_word(c, y, x), "arti bakisimli");
  if (2 * x == c || 2 * y == c) MP_CHECK(p == 0xff000000u, "orta cizgi siyah");
  MP_END();
}
