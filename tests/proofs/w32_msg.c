/* tests/proofs/w32_msg.c: ileti siniflanmasi (win_win32/msg_pure.dats), kuyruk dizisi (evq_pure.dats), basinc (event_pure.dats) ve
   acilis kararlari (open_pure.dats), patsopt'un URETTIGI C uzerinde. Ileti numarasi, WPARAM ve LPARAM KEYFIDIR. */
#include "proof.h"
#if defined(MSG)
#include "win_win32_msg_pure_dats.c"
#define UNIT_REC(a) R_win_win32_msg_pure__##a
enum { NoteNone, NoteClose, NoteBlur, NoteExpose, NotePenLost, NoteSave };
enum { MkMove, MkPress, MkRelease, MkWheel, MkKeyDown, MkKeyUp, MkSysKeyDown, MkSysKeyUp, MkPointer, MkPaint, MkNote, MkQuit, MkOther };
enum { ThenMinMax, ThenDpi, ThenDefault, ThenZero, ThenOne, ThenPaint, ThenGesture, ThenDefer };
#define TAG_OF(p) ((int)(size_t)(p))
typedef UNIT_REC(wl__lh) Words;
static Words any_words(void) {
  uint64_t w = nondet_ulong(), l = nondet_ulong();
  Words r;
  r.atslab__wl = (uint16_t)(w & 0xffff), r.atslab__wh = (uint16_t)((w >> 16) & 0xffff);
  r.atslab__ll = (uint16_t)(l & 0xffff), r.atslab__lh = (uint16_t)((l >> 16) & 0xffff);
  return r;
}
/* Pencere islevinin karari: butun 2^32 ileti numarasi ve her WPARAM. */
void p_w32_proc(void) {
  unsigned m = nondet_uint();
  Words w = any_words();
  __typeof__(w32_proc_plan(m, w)) p = w32_proc_plan(m, w);
  int act = TAG_OF(p.atslab__act), note = TAG_OF(p.atslab__note);
  MP_CHECK(act >= 0 && act <= ThenDefer && note >= 0 && note <= NoteSave, "karar tipte");
  MP_CHECK((act == ThenMinMax) == (m == 0x24) && (act == ThenDpi) == (m == 0x2E0), "LPARAM isaretcisi yalniz kendi iletisinde acilir");
  if (m == 0x10) MP_CHECK(act == ThenZero && note == NoteClose, "WM_CLOSE pencereyi yok etmez, haber olur");
  if (m == 0x08) MP_CHECK(act == ThenDefault && note == NoteBlur, "WM_KILLFOCUS");
  if (m == 0x16) MP_CHECK(act == ThenDefault && note == (w.atslab__wl ? NoteClose : NoteNone), "WM_ENDSESSION");
  if (m == 0x11) MP_CHECK(act == ThenDefault && note == NoteSave, "WM_QUERYENDSESSION: izin DefWindowProcW'nin, ayarlar icin haber");
  MP_CHECK((note == NoteSave) == (m == 0x11), "kayit istegi yalniz oturum sorusundan");
  if (m == 0x112) MP_CHECK(note == NoteNone && act == ((w.atslab__wl & 0xfff0) == 0xf100 ? ThenZero : ThenDefault), "yalniz SC_KEYMENU yutulur");
  if (m == 0x24A || m == 0x24C) MP_CHECK(act == ThenDefault && note == NotePenLost, "kalemin ayrilisi");
  if (m == 0x0F) MP_CHECK(act == ThenPaint && note == NoteExpose, "WM_PAINT");
  if (m >= 0x8001 && m <= 0x8005) MP_CHECK(act == ThenDefer && note == NoteNone, "haberimiz yeniden kuyruga konmaz (sonsuz dongu yok)");
  if (act == ThenZero) MP_CHECK(m == 0x10 || m == 0x112, "Windows'tan saklanan ileti yalniz ikisidir");
  if (m == 0x10 || (m >= 0x8001 && m <= 0x8005)) MP_CHECK(act != ThenDefault, "kapatma ve haber DefWindowProcW'ye gitmez");
  if (note != NoteNone && act != ThenDefer) MP_CHECK(m != 0x113, "zamanlayici haber uretmez");
  MP_END();
}
/* Kuyruktan okunan ileti: sinif, tus ve haber; haber numarasi gidis donus ayni. */
void p_w32_msg_kind(void) {
  unsigned m = nondet_uint();
  Words w = any_words();
  int k = TAG_OF(w32_msg_kind(m)), b = TAG_OF(w32_msg_button(m)), n = TAG_OF(w32_note_of(m, w));
  int want = m == 0x200 ? MkMove : (m == 0x201 || m == 0x204 || m == 0x207 || m == 0x20B) ? MkPress
           : (m == 0x202 || m == 0x205 || m == 0x208 || m == 0x20C) ? MkRelease : m == 0x20A ? MkWheel : m == 0x100 ? MkKeyDown
           : m == 0x101 ? MkKeyUp : m == 0x104 ? MkSysKeyDown : m == 0x105 ? MkSysKeyUp : (m >= 0x245 && m <= 0x247) ? MkPointer
           : m == 0x0F ? MkPaint : m == 0x12 ? MkQuit : (m == 0x113 || (m >= 0x8001 && m <= 0x8005)) ? MkNote : MkOther;
  MP_CHECK(k == want, "ileti sinifi");
  MP_CHECK(b == ((m == 0x201 || m == 0x202) ? 1 : (m == 0x207 || m == 0x208) ? 2 : (m == 0x204 || m == 0x205) ? 3 : 0), "tus");
  if (n != NoteNone) MP_CHECK(k == MkNote, "haber yalniz haber iletisinden");
  void *any = TAG(1 + nondet_uint() % 5);
  unsigned code = w32_note_code(any);
  MP_CHECK(code == 0x8000u + (unsigned)TAG_OF(any) && w32_note_of(code, w) == any, "haber -> ileti -> haber");
  MP_CHECK(w32_note_given(any) && !w32_note_given(TAG(NoteNone)) && w32_note_code(TAG(NoteNone)) == 0, "yalniz NoteNone kuyruga konmaz");
  w.atslab__wl = (int)code, w.atslab__wh = 0;
  MP_CHECK(w32_note_of(0x113, w) == any && w32_note_is_timer(0x113), "haber -> zamanlayici -> haber");
  MP_CHECK(w32_note_is_timer(m) == (m == 0x113), "zamanlayici");
  int left = nondet_int();
  MP_ASSUME_TYPE(left > 0 && left <= 65535);
  MP_CHECK(w32_pump_left(left, m, w) == ((m == 0x8005 || (m == 0x113 && w.atslab__wh == 0 && w.atslab__wl == 0x8005)) ? 0 : left - 1), "kayit isteginden sonra kuyruga bakilmaz");
  _Bool own = nondet_bool();
  MP_CHECK((w32_msg_is_ours(m, own) != 0) == (own || m == 0x12), "WM_QUIT pencereye bagli degildir");
  MP_END();
}
/* Sozcukler: WPARAM/LPARAM'in her bit deseni. */
void p_w32_words(void) {
  uint64_t v = nondet_ulong();
  int lo = (uint16_t)(v & 0xffff), hi = (uint16_t)((v >> 16) & 0xffff);
  MP_CHECK(lo >= 0 && lo <= 65535 && hi >= 0 && hi <= 65535, "Word16 tipi (win32.sats lo/hi baglamalari)");
  int s = w32_sign16(lo);
  MP_CHECK(s >= -32768 && s <= 32767 && ((unsigned)s & 0xffff) == (unsigned)lo, "sign16: ikiye tumleyen, butun 2^16 deger");
  unsigned u = nondet_uint();
  int mask = nondet_int();
  MP_ASSUME_TYPE(mask > 0);
  MP_CHECK((w32_has_flag(u, mask) != 0) == ((u & (unsigned)mask) != 0), "has_flag");
  MP_ASSUME_TYPE(mask <= 65535);
  MP_CHECK((w32_has_bit(lo, mask) != 0) == ((lo & mask) != 0), "has_bit");
  short ks = (short)s;
  unsigned long kind = nondet_ulong();
  int ret = nondet_int();
  MP_CHECK((w32_key_is_down(ks) != 0) == ((lo & 0x8000) != 0), "GetKeyState: en ust bit");
  MP_CHECK((w32_is_pen_type(ret, kind) != 0) == (ret != 0 && kind == 3), "GetPointerType: okunamayan tur kalem degildir");
  MP_END();
}
#elif defined(EVQ)
#include "win_win32_evq_pure_dats.c"
typedef __typeof__(w32_ev_at(0, 0)) Ev;
void p_w32_evq(void) {
  static Ev a[2048];
  __CPROVER_havoc_object(a);
  int n = nondet_int(), k = nondet_int();
  MP_ASSUME_TYPE(0 <= n && n < 2048 && 0 <= k && k < 2048);
  Ev ev, old = a[k];
  __CPROVER_havoc_object(&ev);
  MP_CHECK(w32_ev_push(a, n, ev) == n + 1, "sayac bir artar");
  Ev got = w32_ev_at(a, k), want = k == n ? ev : old;
  MP_CHECK(got.atslab__pen == want.atslab__pen && got.atslab__tip == want.atslab__tip && got.atslab__touch == want.atslab__touch && got.atslab__press == want.atslab__press
           && got.atslab__inp.atslab__kind == want.atslab__inp.atslab__kind && got.atslab__inp.atslab__x == want.atslab__inp.atslab__x
           && got.atslab__inp.atslab__y == want.atslab__inp.atslab__y && got.atslab__inp.atslab__button == want.atslab__inp.atslab__button
           && got.atslab__inp.atslab__key == want.atslab__inp.atslab__key && got.atslab__inp.atslab__key_time == want.atslab__inp.atslab__key_time,
           "yalniz n. yer yazilir, okunan aynidir");
  MP_END();
}
#elif defined(EVENT)
#include "win_win32_event_pure_dats.c"
/* Basinc ve zaman. */
void p_w32_pressure(void) {
  int p = nondet_int(), t = nondet_bool(), p2 = nondet_int();
  MP_ASSUME_TYPE(-1 <= p && p <= 1024 && -1 <= p2 && p2 <= 1024);
  float f = w32_pen_pressure(p, t), g = w32_pen_pressure(p2, t);
  MP_CHECK(f >= 0.0f && f <= 1.0f, "basinc [0, 1]");
  if (p >= 0) MP_CHECK(t && p < 52 ? f == 0.05f : f == (float)p / 1024.0f, "p / 1024 tam; dokunusta en az 0.05");
  if (p >= 0 && p2 >= p) MP_CHECK(g >= f, "artan");
  if (p < 0) MP_CHECK(f == input_get_default_pressure(), "basinc yok: varsayilan");
  MP_END();
}
void p_w32_time(void) {
  unsigned ms = nondet_uint();
  double a = w32_point_ev(TAG(5), 0, 0, TAG(1), ms).atslab__inp.atslab__etime;
  MP_CHECK(a == (double)ms / 1000.0, "zaman: her 32 bit deger, tek bolme");
  MP_END();
}
#elif defined(OPEN)
#include "win_win32_open_pure_dats.c"
void p_w32_open(void) {
  unsigned dpi = nondet_uint();
  __typeof__(w32_dpi_scale(dpi)) s = w32_dpi_scale(dpi);
  uint64_t want = ((uint64_t)dpi + 12) / 24;
  int ok = dpi != 0 && want >= 4 && want <= 12;
  MP_CHECK(s.atslab__q == (ok ? (int)want : 4) && s.atslab__seen == TAG(dpi == 0 ? 1 : ok ? 0 : 2), "olcek = (dpi + 12) / 24, [4, 12] disi ret");
  int r = nondet_int(), lo = nondet_int(), hi = nondet_int(), e = nondet_int();
  MP_ASSUME_TYPE(0 <= e && e <= 65535);
  int v = w32_span_or(r, lo, hi, e);
  int64_t d = (int64_t)hi - lo;
  int good = r != 0 && lo >= -65535 && lo <= 65535 && hi >= -65535 && hi <= 65535 && d > 0 && d <= 65535;
  MP_CHECK(v == (good ? (int)d : e), "kenar uzunlugu ya da yedek");
  long g = nondet_long();
  MP_CHECK(w32_extent_or0(g) == (g >= 0 && g <= 65535 ? (int)g : 0), "pencerenin kendi tamsayisi");
  MP_CHECK(w32_extent_of(lo) == (lo >= 0 && lo <= 65535 ? lo : 0), "istenen boyut");
  MP_END();
}
#endif
