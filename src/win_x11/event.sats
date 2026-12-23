// src/win_x11/event.sats
// Xlib olay ve pencere yapilari: C yapilari ATS'te `$extype_struct` olarak bildirilir (C okuyucusu yoktur). Alan
// okumalari ATS alan erisimidir (uretilen C `ev.xbutton.x`); her alanin adi, tamsayi sinifi, genisligi ve isareti
// scripts/check_c_bindings.py B008 ile clang'in gordugu C yapisina karsi denetlenir. Yalniz kullanilan alanlar
// bildirilir; C yapisinin geri kalani ATS'e gorunmez (degerler C'nin kendisidir, kopya C yapisinin tamamidir).
// XEvent C'de bir birliktir (union): uyeleri burada alanlardir; hangi uyenin anlamli oldugu `type` alanindan
// (window/events.dats xev_kind_of) cozulur. Ham olay degeri yalniz kabukta (window, x11) yasar.

// Xlib `Time`, `Window`, `Atom` `unsigned long`'dur; `Bool` `int`'tir.
typedef XKeyEvent = $extype_struct "XKeyEvent" of {
    type = int,
    state = uint,
    time = ulint
}

typedef XButtonEvent = $extype_struct "XButtonEvent" of {
    type = int,
    x = int,
    y = int,
    time = ulint,
    button = uint
}

typedef XMotionEvent = $extype_struct "XMotionEvent" of {
    type = int,
    x = int,
    y = int,
    time = ulint,
    state = uint
}

typedef XConfigureEvent = $extype_struct "XConfigureEvent" of {
    type = int,
    width = int,
    height = int
}

// ClientMessage verisi C'de adsiz bir birliktir (`union { char b[20]; short s[10]; long l[5]; }`): yalniz `l` okunur.
typedef XClientMessageData = $extype_struct "union { char b[20]; short s[10]; long l[5]; }" of {
    l = @[lint][5]
}

typedef XClientMessageEvent = $extype_struct "XClientMessageEvent" of {
    type = int,
    data = XClientMessageData
}

// GenericEvent cerezi (XI2): `data` XGetEventData'dan XFreeEventData'ya kadar Xlib'in bellegidir (win_x11/x_io.sats).
typedef XGenericEventCookie = $extype_struct "XGenericEventCookie" of {
    type = int,
    extension = int,
    evtype = int,
    data = Ptr0
}

typedef XEvent = $extype_struct "XEvent" of {
    type = int,
    xkey = XKeyEvent,
    xbutton = XButtonEvent,
    xmotion = XMotionEvent,
    xconfigure = XConfigureEvent,
    xclient = XClientMessageEvent,
    xcookie = XGenericEventCookie
}

// XCreateWindow yalniz valuemask'teki alanlari okur (CWColormap | CWEventMask): ATS yalniz bunlari bilir ve kurar.
typedef XSetWindowAttributes = $extype_struct "XSetWindowAttributes" of {
    colormap = ulint,
    event_mask = lint
}

// XSetWMNormalHints yapinin TUM alanlarini mulke kopyalar: hepsi bildirilir ve kurulur (bayrak disindakiler 0).
typedef XSizeHintsAspect = $extype_struct "struct { int x; int y; }" of {
    x = int,
    y = int
}

typedef XSizeHints = $extype_struct "XSizeHints" of {
    flags = lint,
    x = int,
    y = int,
    width = int,
    height = int,
    min_width = int,
    min_height = int,
    max_width = int,
    max_height = int,
    width_inc = int,
    height_inc = int,
    min_aspect = XSizeHintsAspect,
    max_aspect = XSizeHintsAspect,
    base_width = int,
    base_height = int,
    win_gravity = int
}

// Gorsel bilgisi: XCreateColormap/XCreateWindow'un istedigi iki alan (Visual * ve derinlik) ve TrueColor gorselin
// arandigi sablon alanlari (win_x11/image.dats truecolor_visual).
typedef XVisualInfo = $extype_struct "XVisualInfo" of {
    visual = ptr,
    screen = int,
    depth = int,
    class = int,
    red_mask = ulint,
    green_mask = ulint,
    blue_mask = ulint
}

// Gorsel aramasinin ve goruntu bicimin C sabitleri (X11/X.h, X11/Xutil.h).
macdef TRUE_COLOR = $extval(int, "TrueColor")
macdef Z_PIXMAP = $extval(int, "ZPixmap")
macdef LSB_FIRST = $extval(int, "LSBFirst")
macdef TRUECOLOR_MASK = $extval(lint, "(VisualScreenMask | VisualDepthMask | VisualClassMask | VisualRedMaskMask | VisualGreenMaskMask | VisualBlueMaskMask)")

// Istemci goruntusu: XInitImage'in okudugu alanlar (libX11 ImUtil.c); `f` islev isaretcilerini XInitImage yazar.
typedef XImage = $extype_struct "XImage" of {
    width = int,
    height = int,
    xoffset = int,
    format = int,
    data = ptr,
    byte_order = int,
    bitmap_unit = int,
    bitmap_bit_order = int,
    bitmap_pad = int,
    depth = int,
    bytes_per_line = int,
    bits_per_pixel = int,
    red_mask = ulint,
    green_mask = ulint,
    blue_mask = ulint,
    obdata = ptr
}

// --- XInput2 yapilari (X11/extensions/XInput2.h). Xlib/XI2'nin dondurdugu bellek yalniz win_x11/xlib_copy.sats ile bu
// degerlere kopyalanarak okunur; isaretci alanlari (mask, values, classes ...) ham `Ptr0` ([l:agez] ptr(l)) kalir:
// gorunum iddia edilmez, NULL testi (ptr_isnot_null) l > null'u tipte verir.
typedef XIValuatorState = $extype_struct "XIValuatorState" of {
    mask_len = int,
    mask = Ptr0,
    values = Ptr0
}

typedef XIRawEvent = $extype_struct "XIRawEvent" of {
    deviceid = int,
    valuators = XIValuatorState,
    raw_values = Ptr0
}

typedef XIDeviceInfo = $extype_struct "XIDeviceInfo" of {
    deviceid = int,
    name = Stropt0,
    use = int,
    num_classes = int,
    classes = Ptr0
}

typedef XIAnyClassInfo = $extype_struct "XIAnyClassInfo" of {
    type = int,
    sourceid = int
}

typedef XIValuatorClassInfo = $extype_struct "XIValuatorClassInfo" of {
    type = int,
    sourceid = int,
    number = int,
    label = ulint,
    min = double,
    max = double
}

// XI2 olay maskesi: XIMaskLen(XI_LASTEVENT) bayt (bu baslikta 5) ve secilen olay numaralari. Degerler ATS tipinde
// sabittir (int(N)) ve scripts/check_c_bindings.py B007 her birinin C degerine esitligini derleme zamani
// _Static_assert ile denetler: maske dizisinin statik uzunlugu C'nin istedigiyle ayni, bit konumlari dogru.
#define XI2_EVMASK_LEN 5
macdef XI2_EVMASK_LEN_C = $extval(int(5), "XIMaskLen(XI_LASTEVENT)")
macdef XI_DEVICE_CHANGED_C = $extval(int(1), "XI_DeviceChanged")
macdef XI_HIERARCHY_CHANGED_C = $extval(int(11), "XI_HierarchyChanged")
macdef XI_RAW_BUTTON_PRESS_C = $extval(int(15), "XI_RawButtonPress")
macdef XI_RAW_BUTTON_RELEASE_C = $extval(int(16), "XI_RawButtonRelease")
macdef XI_RAW_MOTION_C = $extval(int(17), "XI_RawMotion")

typedef XIEventMask = $extype_struct "XIEventMask" of {
    deviceid = int,
    mask_len = int,
    // XISelectEvents icin ATS yigin dizisinin adresi (addr@): yalniz yazilir, okunmaz; C tipi unsigned char *.
    mask = ptr
}
