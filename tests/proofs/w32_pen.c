/* tests/proofs/w32_pen.c: kalem ornekleri ve haberler (win_win32/pen_pure.dats), patsopt'un URETTIGI C uzerinde; keyfi durum, keyfi
   POINTER_PEN_INFO degerleri, keyfi ileti sozcukleri. */
#include "proof.h"
#include "win_win32_pen_pure_dats.c"
#define UNIT_REC(a) R_win_win32_pen_pure__##a
#include "w32_model.h"
typedef UNIT_REC(x__time) PenIn;
typedef UNIT_REC(ox__oy) Origin;

void p_w32_pen(void) {
  Rec r;
  any_rec(&r, 4);
  Rec o = r;
  TRACK(o.atslab__pen.atslab__down);
  PenIn s;
  Origin g;
  s.atslab__x = nondet_int(), s.atslab__y = nondet_int(), s.atslab__flags = nondet_uint(), s.atslab__pen = nondet_uint();
  s.atslab__mask = nondet_uint(), s.atslab__pressure = nondet_uint(), s.atslab__time = nondet_uint();
  g.atslab__ox = nondet_int(), g.atslab__oy = nondet_int();
  int64_t x = (int64_t)s.atslab__x - g.atslab__ox, y = (int64_t)s.atslab__y - g.atslab__oy;
  int ok = pos(s.atslab__x) && pos(s.atslab__y) && pos(g.atslab__ox) && pos(g.atslab__oy) && x >= -PX && x <= PX && y >= -PX && y <= PX;
  int same = o.atslab__pen.atslab__seen && o.atslab__pen.atslab__x == x && o.atslab__pen.atslab__y == y;
  int tip = (s.atslab__flags & 4) != 0, bar = (s.atslab__pen & 1) != 0;
  w32_pen(&r, s, g);
  QUEUE(4);
  LEDGER(r.atslab__pen.atslab__down);
  SHAPE();
  MP_CHECK((r.atslab__pen.atslab__down.atslab__l != 0) == tip && (r.atslab__pen.atslab__down.atslab__m != 0) == bar, "defter ornegin temas ve dugme bitidir: kaybolan basma ya da birakma sonraki ornekte duzelir");
  int want = !(s.atslab__mask & 1) ? -1 : s.atslab__pressure <= 1024 ? (int)s.atslab__pressure : 1024;
  MP_CHECK(LOG[0].kind == XK_PEN && LOG[0].pen == want && LOG[0].tip == ((s.atslab__pen & 6) != 0) && (LOG[0].touch != 0) == (tip && !held0[1]), "once ornek: basinc, uc ve dokunus ani");
  if (!ok) MP_CHECK(LOG[1].kind == XK_OOR && r.atslab__pen.atslab__x == o.atslab__pen.atslab__x && r.atslab__pen.atslab__y == o.atslab__pen.atslab__y, "aralik disi konum: ret, konum degismez");
  else {
    MP_CHECK(r.atslab__pen.atslab__x == x && r.atslab__pen.atslab__y == y, "istemci konumu");
    if (!same) MP_CHECK(LOG[1].kind == XK_MOTION && LOG[1].x == x && LOG[1].y == y, "hareket tustan once");
  }
  MP_CHECK(log_c == 1 + (!ok || !same) + (tip != held0[1]) + (bar != held0[2]), "baska olay yok");
  MP_CHECK(SAME_BTNS(mouse) && r.atslab__pen.atslab__id == o.atslab__pen.atslab__id, "fare degismez");
  MP_END();
}

void p_w32_pen_enter(void) {
  Rec r;
  any_rec(&r, 3);
  Rec o = r;
  TRACK(o.atslab__pen.atslab__down);
  int id = nondet_int(), t = nondet_bool();
  MP_ASSUME_TYPE(word(id));
  MP_CHECK((w32_pen_is_ours(&r, t, id) != 0) == (t || (id == o.atslab__pen.atslab__id && N_DOWN(o.atslab__pen.atslab__down) > 0)), "kalem ya da basili kalemin kendisi");
  w32_pen_enter(&r, id);
  QUEUE(3);
  LEDGER(r.atslab__pen.atslab__down);
  SHAPE();
  MP_CHECK(r.atslab__pen.atslab__id == id && log_c == ups, "yalniz birakma");
  if (id != o.atslab__pen.atslab__id) MP_CHECK(N_DOWN(r.atslab__pen.atslab__down) == 0 && ups == N_DOWN(o.atslab__pen.atslab__down), "eski kalemin basili tusu kalmaz");
  else MP_CHECK(log_c == 0, "ayni kalem: degisiklik yok");
  MP_END();
}

void p_w32_note(void) {
  Rec r;
  any_rec(&r, 3);
  Rec o = r;
  TRACK(o.atslab__pen.atslab__down);
  Words w = any_words();
  int k = nondet_int(), t = nondet_bool();
  MP_ASSUME_TYPE(k >= 0 && k <= NoteSave);
  w32_note(&r, TAG(k), w, t);
  QUEUE(3);
  LEDGER(r.atslab__pen.atslab__down);
  SHAPE();
  int mine = t || w.atslab__wl == o.atslab__pen.atslab__id;
  if (k == NoteClose) MP_CHECK(log_c == 1 && LOG[0].kind == XK_CLIENT && LOG[0].client == 0, "kapatma istegi");
  if (k == NoteSave) MP_CHECK(log_c == 1 && LOG[0].kind == XK_CLIENT && LOG[0].client == 2, "ayarlari yaz");
  if (k == NoteBlur) MP_CHECK(log_c == (o.atslab__focus != 0) && (!log_c || LOG[0].kind == XK_FOCUSOUT), "odak kaybi bir kez");
  if (k == NoteExpose) MP_CHECK(log_c == 1 && LOG[0].kind == XK_EXPOSE, "cizim");
  if (k == NoteNone) MP_CHECK(log_c == 0, "haber yok");
  if (k == NotePenLost) MP_CHECK(log_c == ups && (mine ? N_DOWN(r.atslab__pen.atslab__down) == 0 : log_c == 0), "ayrilan kalemin basili tusu kalmaz, baskasi etkilenmez");
  MP_END();
}

void p_w32_pen_nums(void) {
  unsigned u = nondet_uint();
  Words w = any_words();
  int c = w32_hist_count(u);
  MP_CHECK(c >= 0 && c <= 64 && c == (u <= 64 ? (int)u : 64) && (w32_has_history(u) != 0) == (u > 1), "ornek sayisi dizinin icinde");
  MP_CHECK(w32_word32(u) == u, "word32: 32 bitlik her deger aynen");
  PenIn s = w32_pen_of_words(w, u);
  MP_CHECK(s.atslab__x == s16(w.atslab__ll) && s.atslab__y == s16(w.atslab__lh) && s.atslab__time == u && !(s.atslab__mask & 1), "sozcuklerden konum; basinc bilinmez");
  MP_CHECK(((s.atslab__flags & 4) != 0) == ((w.atslab__wh & 4) != 0) && ((s.atslab__pen & 1) != 0) == ((w.atslab__wh & 32) != 0) && !(s.atslab__pen & 6), "temas ve govde dugmesi");
  MP_END();
}
