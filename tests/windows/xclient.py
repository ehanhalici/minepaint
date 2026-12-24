"""Testin X istemcisi: libX11 + libXtst (ctypes). Girdi XTest ile sunucudan gelir, yani uygulama gercek fare ve klavyeden ayirt edemez.

Kitapliklar xdotool'un baglandiklaridir (ldd). xdotool'un kendisi yerine ayni cagrilar surec baslatmadan yapilir: bir kosuda yuzlerce
girdi vardir. Pencere yoneticisi yoktur; onun iki isini (kapatma istegi, simge durumu) burasi ICCCM'e gore yapar.
"""
import ctypes as C
import re
import shutil
import subprocess

ButtonLeft, ButtonMiddle, ButtonRight, WheelUp, WheelDown = 1, 2, 3, 4, 5
_libs = None


class Attr(C.Structure):
    _fields_ = [("x", C.c_int), ("y", C.c_int), ("width", C.c_int), ("height", C.c_int), ("border_width", C.c_int), ("depth", C.c_int),
                ("visual", C.c_void_p), ("root", C.c_ulong), ("klass", C.c_int), ("bit_gravity", C.c_int), ("win_gravity", C.c_int),
                ("backing_store", C.c_int), ("backing_planes", C.c_ulong), ("backing_pixel", C.c_ulong), ("save_under", C.c_int),
                ("colormap", C.c_ulong), ("map_installed", C.c_int), ("map_state", C.c_int), ("pad", C.c_long * 8)]


class ClientMessage(C.Structure):
    _fields_ = [("type", C.c_int), ("serial", C.c_ulong), ("send_event", C.c_int), ("display", C.c_void_p), ("window", C.c_ulong),
                ("message_type", C.c_ulong), ("format", C.c_int), ("data", C.c_long * 5), ("pad", C.c_long * 24)]


def libs():
    global _libs
    if _libs is None:
        out = subprocess.run(["ldd", shutil.which("xdotool")], stdout=subprocess.PIPE, check=True).stdout.decode()
        x, t = (C.CDLL(re.search(r"=> (\S*/%s\.so\.6)" % n, out).group(1)) for n in ("libX11", "libXtst"))
        W, D, I, U, P = C.c_ulong, C.c_void_p, C.c_int, C.c_uint, C.POINTER
        for lib, name, res, args in (
                (x, "XOpenDisplay", D, [C.c_char_p]), (x, "XCloseDisplay", I, [D]), (x, "XDefaultRootWindow", W, [D]),
                (x, "XQueryTree", I, [D, W, P(W), P(W), P(P(W)), P(U)]), (x, "XFree", I, [D]), (x, "XFetchName", I, [D, W, P(D)]),
                (x, "XGetWindowAttributes", I, [D, W, P(Attr)]), (x, "XTranslateCoordinates", I, [D, W, W, I, I, P(I), P(I), P(W)]),
                (x, "XMoveResizeWindow", I, [D, W, I, I, U, U]), (x, "XSetInputFocus", I, [D, W, I, W]), (x, "XMapWindow", I, [D, W]),
                (x, "XUnmapWindow", I, [D, W]), (x, "XRaiseWindow", I, [D, W]), (x, "XSync", I, [D, I]),
                (x, "XGetWMProtocols", I, [D, W, P(P(W)), P(I)]),
                (x, "XInternAtom", W, [D, C.c_char_p, I]), (x, "XSendEvent", I, [D, W, I, C.c_long, D]),
                (x, "XChangeProperty", I, [D, W, W, W, I, I, D, I]), (x, "XCreateSimpleWindow", W, [D, W, I, I, U, U, U, W, W]),
                (x, "XStringToKeysym", W, [C.c_char_p]), (x, "XKeysymToKeycode", C.c_ubyte, [D, W]), (x, "XSetErrorHandler", D, [D]),
                (t, "XTestFakeMotionEvent", I, [D, I, I, I, W]), (t, "XTestFakeButtonEvent", I, [D, U, I, W]),
                (t, "XTestFakeKeyEvent", I, [D, U, I, W])):
            f = getattr(lib, name)
            f.restype, f.argtypes = res, args
        # Pencere iki cagri arasinda yikilabilir (uygulama kapaniyor): X hatasi testi dusurmez, sonuc cagrinin donusundedir.
        handler = C.CFUNCTYPE(C.c_int, C.c_void_p, C.c_void_p)(lambda d, e: 0)
        x.XSetErrorHandler(C.cast(handler, C.c_void_p))
        _libs = (x, t, handler)
    return _libs


class X:
    def __init__(self, name):
        self.x, self.t = libs()[:2]
        self.d = self.x.XOpenDisplay(name.encode())
        if not self.d:
            raise OSError("X ekrani acilmadi: " + name)
        self.root = self.x.XDefaultRootWindow(self.d)
        self.other = None
        self.held = False       # True: girdi yigilir (together)

    def close(self):
        if self.d:
            self.x.XCloseDisplay(self.d)
            self.d = None

    def sync(self):
        if not self.held:
            self.x.XSync(self.d, 0)

    def together(self, f):
        """f'in girdileri sunucuya tek seferde gider: yuklu makinede aralarina bekleme girmez (firca motoru beklemeyi gorur)."""
        self.held = True
        try:
            f()
        finally:
            self.held = False
            self.sync()

    def atom(self, name):
        return self.x.XInternAtom(self.d, name.encode(), 0)

    def attr(self, w):
        """Pencerenin ekrandaki yeri: (x, y, w, h, gorunur mu) ya da None."""
        a, x, y, c = Attr(), C.c_int(), C.c_int(), C.c_ulong()
        if not self.x.XGetWindowAttributes(self.d, w, C.byref(a)):
            return None
        if not self.x.XTranslateCoordinates(self.d, w, self.root, 0, 0, C.byref(x), C.byref(y), C.byref(c)):
            return None
        return x.value, y.value, a.width, a.height, a.map_state == 2

    def children(self, w):
        r, p, k, n = C.c_ulong(), C.c_ulong(), C.POINTER(C.c_ulong)(), C.c_uint()
        if not self.x.XQueryTree(self.d, w, C.byref(r), C.byref(p), C.byref(k), C.byref(n)):
            return []
        out = [k[i] for i in range(n.value)]
        if k:
            self.x.XFree(k)
        return out

    def title(self, w):
        p = C.c_void_p()
        if not self.x.XFetchName(self.d, w, C.byref(p)) or not p.value:
            return None
        s = C.string_at(p.value).decode(errors="replace")
        self.x.XFree(p)
        return s

    def find(self, title):
        """Basligi `title` olan gorunur ust duzey pencere."""
        for w in self.children(self.root):
            if self.title(w) == title:
                a = self.attr(w)
                if a and a[4]:
                    return w
        return None

    # --- girdi (ekran koordinati) ---
    def move(self, x, y):
        self.t.XTestFakeMotionEvent(self.d, -1, x, y, 0)
        self.sync()

    def button(self, b, down):
        self.t.XTestFakeButtonEvent(self.d, b, 1 if down else 0, 0)
        self.sync()

    def key(self, name, down):
        code = self.x.XKeysymToKeycode(self.d, self.x.XStringToKeysym(name.encode()))
        if not code:
            raise OSError("tus yok: " + name)
        self.t.XTestFakeKeyEvent(self.d, code, 1 if down else 0, 0)
        self.sync()

    # --- pencere yoneticisinin isleri ---
    def place(self, w, x, y, ww, hh):
        self.x.XMoveResizeWindow(self.d, w, x, y, ww, hh)
        self.sync()

    def protocols(self, w):
        p, n = C.POINTER(C.c_ulong)(), C.c_int()
        if not self.x.XGetWMProtocols(self.d, w, C.byref(p), C.byref(n)):
            return []
        out = [p[i] for i in range(n.value)]
        self.x.XFree(p)
        return out

    def tell(self, w, protocol):
        """WM_PROTOCOLS iletisi (ICCCM 4.2.8)."""
        e = ClientMessage(type=33, window=w, message_type=self.atom("WM_PROTOCOLS"), format=32)
        e.data[0] = self.atom(protocol)
        self.x.XSendEvent(self.d, w, 0, 0, C.byref(e))
        self.sync()

    def focus(self, w):
        """Odagi verir. WM_TAKE_FOCUS isteyen pencereye (wine) ileti de gider: o olmadan wine FocusIn'i yok sayar."""
        self.x.XSetInputFocus(self.d, w, 2, 0)
        self.sync()
        if self.atom("WM_TAKE_FOCUS") in self.protocols(w):
            self.tell(w, "WM_TAKE_FOCUS")

    def focus_other(self, at):
        """Odak baska bir (testin kendi) penceresine gecer."""
        if self.other is None:
            self.other = self.x.XCreateSimpleWindow(self.d, self.root, at[0], at[1], 20, 20, 0, 0, 0)
            self.x.XMapWindow(self.d, self.other)
            self.sync()
        self.focus(self.other)

    def ask_close(self, w):
        """Baslik cubugundaki kapatma dugmesi: WM_PROTOCOLS / WM_DELETE_WINDOW."""
        self.tell(w, "WM_DELETE_WINDOW")

    def set_state(self, w, iconic):
        """Simge durumuna kucultme / geri getirme: once WM_STATE, sonra eslemenin kaldirilmasi (ICCCM 4.1.3.1, 4.1.4)."""
        a = self.atom("WM_STATE")
        v = (C.c_long * 2)(3 if iconic else 1, 0)
        self.x.XChangeProperty(self.d, w, a, a, 32, 0, C.cast(v, C.c_void_p), 2)
        (self.x.XUnmapWindow if iconic else self.x.XMapWindow)(self.d, w)
        self.sync()

    def set_dpi(self, dpi):
        """Uygulamanin X11 surumu olcegi kok pencerenin RESOURCE_MANAGER ozelliginden okur (XA_RESOURCE_MANAGER 23, XA_STRING 31)."""
        s = b"Xft.dpi:\t%d\n" % dpi
        self.x.XChangeProperty(self.d, self.root, 23, 31, 8, 0, C.cast(C.c_char_p(s), C.c_void_p), len(s))
        self.sync()
