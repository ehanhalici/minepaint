#ifndef MINEPAINT_EVENT_CATS
#define MINEPAINT_EVENT_CATS

#include <X11/Xlib.h>
#include <X11/Xutil.h>
#include <X11/keysym.h>
#include <X11/cursorfont.h>
#include <X11/extensions/XInput2.h>

/* XEvent alan okuyuculari: acik tipli, dalsiz, dongusuz salt okurlar (G18: makroya baglama yok).
   Imzalar x11/event.sats ile birebir: tampon ptr (Buf(KIND_XEV, 256)), int/long/unsigned long/unsigned int donus. */
static inline int mp_xevent_type(void *e) { return ((XEvent *)e)->type; }
static inline int mp_xevent_config_w(void *e) { return ((XEvent *)e)->xconfigure.width; }
static inline int mp_xevent_config_h(void *e) { return ((XEvent *)e)->xconfigure.height; }
/* X protokolu atomu (32 bit CARD32) ClientMessage data.l[0] (long) alaninda tasir: unsigned long olarak okunur. */
static inline unsigned long mp_xevent_client_atom(void *e) {
  return (unsigned long)((XEvent *)e)->xclient.data.l[0];
}
static inline unsigned long mp_xevent_key_time(void *e) { return (unsigned long)((XEvent *)e)->xkey.time; }
static inline unsigned long mp_xevent_keysym(void *e) {
  return (unsigned long)XLookupKeysym(&((XEvent *)e)->xkey, 0);
}
static inline int mp_xevent_btn_x(void *e) { return ((XEvent *)e)->xbutton.x; }
static inline int mp_xevent_btn_y(void *e) { return ((XEvent *)e)->xbutton.y; }
/* X buton numarasi (1..5 ve ustu) kucuk bir isaretsiz sayidir; ATS tarafi int olarak ayristirir (input.dats). */
static inline int mp_xevent_btn_button(void *e) { return (int)((XEvent *)e)->xbutton.button; }
static inline int mp_xevent_motion_x(void *e) { return ((XEvent *)e)->xmotion.x; }
static inline int mp_xevent_motion_y(void *e) { return ((XEvent *)e)->xmotion.y; }
static inline unsigned int mp_xevent_motion_state(void *e) { return (unsigned int)((XEvent *)e)->xmotion.state; }

static inline unsigned long mp_x_create_colormap(void *d, unsigned long root, void *vi) {
  return XCreateColormap((Display *)d, root, ((XVisualInfo *)vi)->visual, AllocNone);
}
static inline unsigned long mp_x_create_window(void *d, unsigned long root, unsigned int w, unsigned int h,
                                               void *vi, unsigned long mask, void *swa) {
  XVisualInfo *v = (XVisualInfo *)vi;
  return XCreateWindow((Display *)d, root, 0, 0, w, h, 0, v->depth, InputOutput, v->visual, mask,
                       (XSetWindowAttributes *)swa);
}
static inline int mp_glx_release(void *d) { return glXMakeCurrent((Display *)d, 0, 0); }

/* G26: donus degeri bilgi tasimayan Xlib cagrilari. Xlib kaynaginda (libX11 StName.c, XFree.c, FreeCurs.c, NextEvent.c,
   PeekEvent.c) XStoreName, XFree, XFreeCursor ve XPeekEvent kosulsuz 1, XNextEvent kosulsuz 0 dondurur; istek hatalari
   donus degeriyle degil, eszamansiz X hata isleyicisiyle bildirilir. Donus yalniz bu satirlarda atilir (denetlenen tek
   yer); ATS tipi void'dir (x11/x_io.sats). */
static inline void mp_x_store_name(void *d, unsigned long w, char *name) { XStoreName((Display *)d, w, name); }
static inline void mp_x_free_cursor(void *d, unsigned long c) { XFreeCursor((Display *)d, c); }
static inline void mp_x_next_event(void *d, void *ev) { XNextEvent((Display *)d, (XEvent *)ev); }
static inline void mp_x_peek_event(void *d, void *ev) { XPeekEvent((Display *)d, (XEvent *)ev); }
static inline void mp_x_free(void *p) { XFree(p); }

static inline void mp_swa_set(XSetWindowAttributes *swa, Colormap cmap, long mask) {
  swa->colormap = cmap;
  swa->event_mask = mask;
}

static inline void mp_hints_set_min(XSizeHints *h, int w, int ht) {
  h->flags = PMinSize;
  h->min_width = w;
  h->min_height = ht;
}

static inline void *mp_x_open_display(void) { return (void *)XOpenDisplay(NULL); }
static inline int mp_x_default_screen(void *d) { return DefaultScreen((Display *)d); }
static inline unsigned long mp_x_root_window(void *d, int s) { return RootWindow((Display *)d, s); }
static inline void mp_x_map_window(void *d, unsigned long w) { XMapWindow((Display *)d, w); }
static inline void mp_x_define_cursor(void *d, unsigned long w, unsigned long c) {
  XDefineCursor((Display *)d, w, c);
}
static inline void mp_x_destroy_window(void *d, unsigned long w) { XDestroyWindow((Display *)d, w); }
static inline void mp_x_close_display(void *d) { XCloseDisplay((Display *)d); }

#endif
