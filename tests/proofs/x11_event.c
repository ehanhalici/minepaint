/* tests/proofs/x11_event.c: win_x11/x11_events.dats olay cozucusu (decode_xevent, decode_peek, client_atom, button_number),
   patsopt'un URETTIGI C uzerinde (win_x11_x11_events_dats.c; win/win_event_pure.dats win_input_blank icin ayri birim). Eski
   event.cats okuyuculari (mp_xevent_*) artik ATS alan erisimidir (`ev.xbutton.x`, win_x11/event.sats $extype_struct).
   GUVENILEN TABAN: Xlib. XLookupKeysym C sembol duzeyinde belgelenmis sozlesmesiyle modellenir (olay okunabilir, index 0;
   sonuc belirlenimsiz ama ayni olay + index icin AYNI: keysym olayin keycode'u ve sabit eslem tablosunun islevidir; kosum
   g_ks'yi her cozumden once bir kez secer). XEvent'in icerigi KEYFI bayt desenidir (CBMC belirlenimsiz yerel birlik); yalniz X protokolunun
   iki alan genisligi sozlesmesi varsayilir (her biri tek MP_ASSUME_EXTERNAL satiri): buton numarasi CARD8
   (xbutton.button = u.u.detail) ve ClientMessage atomu CARD32 (data.l[0] long'a sifir genisletilir). Beklenen sonuc
   (kehanet) ham alanlardan bagimsiz bir C zinciriyle hesaplanir; kurucu etiketleri bildirim sirasidir (TAG). */
#include "proof.h"
#include <X11/Xlib.h>
#include <X11/keysym.h>

static KeySym g_ks;
static int g_ks_calls;
KeySym XLookupKeysym(XKeyEvent *ev, int idx) {
  MP_CHECK(__CPROVER_r_ok(ev, sizeof *ev) && idx == 0, "XLookupKeysym: olay okunabilir, index 0");
  g_ks_calls++;
  return g_ks;
}

#include "win_x11_x11_events_dats.c"

/* win_event_pure.sats / input.sats kurucu sirasi */
enum { XK_CONF, XK_CLIENT, XK_KPRESS, XK_KREL, XK_GEN, XK_BPRESS, XK_BREL, XK_MOTION, XK_OTHER, XK_OOR, XK_FOCUSOUT, XK_EXPOSE };
enum { KN_ESC, KN_SPACE, KN_UNDO, KN_REDO, KN_OTHER }; /* win_event_pure.sats KeyName kurucu sirasi */
enum { CM_DELETE, CM_OTHER };
enum { HB_NONE, HB_LEFT, HB_MIDDLE, HB_RIGHT };

/* Yazilan karakter (x11_events.dats char_of_keysym): '0'-'9', 'a'-'f' ASCII; BackSpace 8; Return/KP_Enter 13; baska 0. */
static int kchar(unsigned long ks) {
  if ((ks >= XK_0 && ks <= XK_9) || (ks >= XK_a && ks <= XK_f)) return (int)ks;
  if (ks == XK_BackSpace) return 8;
  if (ks == XK_Return || ks == XK_KP_Enter) return 13;
  return 0;
}
/* Bagimsiz kehanet: Escape, bosluk; z + Control -> geri al, z + Control + Shift -> ileri al (yalniz bu iki bit). */
static int kname(unsigned long ks, unsigned st) {
  if (ks == XK_Escape) return KN_ESC;
  if (ks == XK_space) return KN_SPACE;
  if (ks == XK_z && (st & ControlMask)) return (st & ShiftMask) ? KN_REDO : KN_UNDO;
  return KN_OTHER;
}
static int in_ext(int v) { return v >= 0 && v <= 65535; }
static int in_pos(int v) { return v >= -65535 && v <= 65535; }

void p_event_readers(void) {
  XEvent ev;
  unsigned long wm = nondet_ulong();
  double now = nondet_double();
  if (ev.type == ClientMessage) MP_ASSUME_EXTERNAL(ev.xclient.data.l[0] >= 0 && ev.xclient.data.l[0] <= 0xffffffffL);
  if (ev.type == ButtonPress || ev.type == ButtonRelease) MP_ASSUME_EXTERNAL(ev.xbutton.button <= 255u);
  int t = ev.type;
  g_ks_calls = 0;
  g_ks = nondet_ulong();
  __typeof__(L_win_x11_x11_events__decode_xevent(&ev, wm, now)) r = L_win_x11_x11_events__decode_xevent(&ev, wm, now);

  int kind, w = 0, h = 0, x = 0, y = 0, button = 0, held = HB_NONE, key = KN_OTHER, client = CM_OTHER, ch = 0;
  unsigned long ktime = 0;
  double xt = 0.0; /* X olay zamani (s): yalniz ButtonPress/ButtonRelease/MotionNotify; Time CARD32 ms */
  int keyed = 0; /* XLookupKeysym cagri sayisi: KeyPress 2 (key ve ch), KeyRelease 1 */
  if (t == ConfigureNotify) {
    kind = XK_CONF;
    if (in_ext(ev.xconfigure.width) && in_ext(ev.xconfigure.height)) w = ev.xconfigure.width, h = ev.xconfigure.height;
    else kind = XK_OOR;
  } else if (t == ClientMessage) {
    kind = XK_CLIENT;
    client = ((unsigned long)ev.xclient.data.l[0] == wm) ? CM_DELETE : CM_OTHER;
  } else if (t == KeyPress || t == KeyRelease) {
    kind = t == KeyPress ? XK_KPRESS : XK_KREL;
    keyed = t == KeyPress ? 2 : 1;
    key = kname(g_ks, ev.xkey.state);
    if (t == KeyPress) ch = kchar(g_ks);
    ktime = ev.xkey.time;
  } else if (t == GenericEvent) {
    kind = XK_GEN;
  } else if (t == ButtonPress || t == ButtonRelease) {
    kind = t == ButtonPress ? XK_BPRESS : XK_BREL;
    button = (int)ev.xbutton.button;
    if (ev.xbutton.time <= 0xffffffffUL) xt = (double)ev.xbutton.time / 1000.0;
    else kind = XK_OOR; /* CARD32 disi zaman (dis veri): olay reddi, etime 0 */
    if (in_pos(ev.xbutton.x) && in_pos(ev.xbutton.y)) x = ev.xbutton.x, y = ev.xbutton.y;
    else kind = XK_OOR;
  } else if (t == MotionNotify) {
    kind = XK_MOTION;
    if (ev.xmotion.time <= 0xffffffffUL) xt = (double)ev.xmotion.time / 1000.0;
    else kind = XK_OOR; /* CARD32 disi zaman (dis veri): olay reddi, etime 0 */
    unsigned st = ev.xmotion.state;
    held = (st & Button2Mask) ? HB_MIDDLE : (st & Button3Mask) ? HB_RIGHT : (st & Button1Mask) ? HB_LEFT : HB_NONE;
    if (in_pos(ev.xmotion.x) && in_pos(ev.xmotion.y)) x = ev.xmotion.x, y = ev.xmotion.y;
    else kind = XK_OOR;
  } else if (t == FocusOut) {
    kind = XK_FOCUSOUT; /* odak kaybi: alan okunmaz */
  } else if (t == Expose) {
    kind = XK_EXPOSE; /* pencere icerigi kayboldu: alan okunmaz */
  } else {
    kind = XK_OTHER;
  }
  MP_CHECK(r.atslab__kind == TAG(kind), "cozulen tur = olay turu (aralik disi boyut/konum/CARD32 zaman WevOutOfRange)");
  MP_CHECK(r.atslab__w == w && r.atslab__h == h && r.atslab__x == x && r.atslab__y == y,
           "w/h/x/y: yalniz ilgili alan ve aralikta ise, yoksa 0");
  /* 1..5 kendi tusu (input.sats WinButton kurucu sirasi = X numarasi), 0 ve 6..255 BtnNone */
  MP_CHECK(r.atslab__button == TAG(button >= 1 && button <= 5 ? button : 0), "buton: 1..5 kendi tusu, digerleri BtnNone");
  MP_CHECK(r.atslab__held == TAG(held) && r.atslab__key == TAG(key) && r.atslab__client == TAG(client),
           "held/key/client kehanetle ayni");
  MP_CHECK(r.atslab__ch == ch, "ch: yalniz KeyPress'te yazilan karakter (rakam, a-f, 8, 13), yoksa 0");
  MP_CHECK(r.atslab__key_time == ktime, "key_time = xkey.time (yalniz tus olayi)");
  MP_CHECK(g_ks_calls == keyed, "XLookupKeysym yalniz tus olayinda (KeyPress 2, KeyRelease 1 kez)");
  MP_CHECK(d_bits(r.atslab__now) == d_bits(now), "now degismeden tasinir");
  MP_CHECK(d_bits(r.atslab__etime) == d_bits(xt), "etime = (CARD32 ms) / 1000 saniye (yalniz buton/hareket olayi ve zaman CARD32 icinde; digerleri 0.0)");

  /* decode_peek: yalniz KeyPress tus alanlarini okur; digerleri present=true, is_press=false */
  g_ks_calls = 0;
  g_ks = nondet_ulong();
  __typeof__(L_win_x11_x11_events__decode_peek(&ev)) p = L_win_x11_x11_events__decode_peek(&ev);
  int press = (t == KeyPress);
  MP_CHECK(p.atslab__present, "peek: olay var");
  MP_CHECK((p.atslab__is_press ? 1 : 0) == press, "peek: is_press <-> KeyPress");
  MP_CHECK(p.atslab__key == TAG(press ? kname(g_ks, ev.xkey.state) : KN_OTHER), "peek: key");
  MP_CHECK(p.atslab__key_time == (press ? (unsigned long)ev.xkey.time : 0UL), "peek: key_time");
  MP_CHECK(g_ks_calls == press, "peek: XLookupKeysym yalniz KeyPress'te");
  MP_END();
}
