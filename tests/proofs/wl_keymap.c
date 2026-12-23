/* tests/proofs/wl_keymap.c: tus haritasi (win_wl/keymap_pure.dats), patsopt'un URETTIGI C uzerinde. Haritanin ANLAMCA dogru
   okundugu burada degil olcumledir: tests/wayland/keymap_test.c butun yaygin duzenleri libxkbcommon ile karsilastirir. */
#include "proof.h"
#include "win_wl_keymap_pure_dats.c"

typedef R_win_wl_keymap_pure__c0__c1 Key;
enum { KN_ESC, KN_SPACE, KN_UNDO, KN_REDO, KN_OTHER }; /* win_event_pure.sats KeyName */

static int class_ok(int c) { return c >= 0 && c <= 127; }

/* Tus cozumu toplamdir: keyfi tabloda her tus, her degistirici ve her grup icin bagimsiz kehanetle ayni sonuc. */
void p_wl_key_hit(void) {
  Key t[1024];
  unsigned key = nondet_uint(), g = nondet_uint();
  int m = nondet_int();
  MP_ASSUME_TYPE(m >= 0 && m <= 5);
  Key e;
  e.atslab__c0 = e.atslab__c1 = 0;
  if (key < 248) {
    int base = ((int)key + 8) * 4;
    for (int i = 0; i < 4; i++) MP_ASSUME_TYPE(class_ok(t[base + i].atslab__c0) && class_ok(t[base + i].atslab__c1));
    if (g < 4) e = t[base + (int)g];
    for (int i = 0; i < 4; i++)
      if (e.atslab__c0 == 0 && e.atslab__c1 == 0) e = t[base + i];
  }
  _Bool shift = m == 1 || m == 3 || m == 5, ctrl = m >= 4;
  int c = e.atslab__c0, d = e.atslab__c1;
  int name = c == 27 ? KN_ESC : c == 32 ? KN_SPACE : c == 'z' && ctrl ? (shift ? KN_REDO : KN_UNDO) : KN_OTHER;
  int ch = shift && d >= '0' && d <= '9' ? d : c == 27 || c == 32 || c == 'z' ? 0 : c;
  __typeof__(wl_key_hit(t, key, m, g)) h = wl_key_hit(t, key, m, g);
  MP_CHECK(h.atslab__name == TAG(name), "ad: Escape, bosluk, Ctrl+Z, Ctrl+Shift+Z");
  MP_CHECK(h.atslab__ch == ch && class_ok(h.atslab__ch), "yazilan karakter");
  MP_END();
}

/* Sozcuk tarayicisi her bayt dizisinde metnin icinde kalir ve ilerler (olcu n - i0): cozumleme biter. */
#ifdef SCAN_N
void p_wl_scan(void) {
  unsigned char b[SCAN_N];
  int i = nondet_int(), n = nondet_int();
  MP_ASSUME_TYPE(0 <= i && i <= n && n <= SCAN_N);
  __typeof__(L_win_wl_keymap_pure__scan(b, n, i)) k = L_win_wl_keymap_pure__scan(b, n, i);
  int at = k.atslab__at, len = k.atslab__len, next = k.atslab__next;
  MP_CHECK(at >= 0 && len >= 0 && at + len <= n && next <= n, "sozcuk metnin icinde");
  MP_CHECK(next > i || next == n, "her adim ilerler ya da metnin sonudur");
  MP_CHECK(at >= i || len == 0, "geri gitmez");
  MP_END();
}
#endif
