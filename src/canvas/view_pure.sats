// src/canvas/view_pure.sats
// SAF (etki kaniti yok, GL yok; M008): tuval kamerasi ve girdi esleme hesabi. Ekran -> dunya donusumu, gorunen dunya
// dikdortgeni, tekerlek yakinlastirmasi ve imlec altinda sabit kalan kamera kaymasi, pan, etkin basinc, vurus suresi,
// pencere ortografisi ve fare olayinin yonlendirilmesi (pan / vurus / yok sayma). Canvas GL kabugu
// (canvas/canvas.dats) bu sonuclari yalniz GL'e ve vurus kuyruguna iletir. Gerceklemesi canvas/view_pure.dats.
staload "canvas/surface_target.sats"
staload "canvas/tile_pure.sats"
staload "sys/screen_px.sats"
staload "sys/nzfloat.sats"

// --- Girdi ayristirma (cv_* sinirinda BIR kez; canvas/canvas.dats). Pencere boyutu, imlec konumu ve tekerlek adimi
// sys/bounded_int.hats screen_extent_try / screen_pos_try / wheel_step_try ile ayristirilir. ---
// Fare dugmesi: X dugme numarasi (0 = dugmesiz hareket; XI2 dugme numarasi 8 bitliktir). Aralik disi @(false, 0).
#define BUTTON_CODE_MAX 255
typedef ButtonCode = [b:nat | b <= BUTTON_CODE_MAX] int(b)

// Ret kolunda dolgu degeri bayrakla tipte bagli: bayrak `bool(b)`, deger `int(k)`, b || k == 0 (sys/arena.hats NatTry kalibi).
typedef ButtonCodeTry = [b:bool][k:nat | k <= BUTTON_CODE_MAX; b || k == 0] @(bool(b), int(k))

fun button_code_try(btn: int):<> ButtonCodeTry

// Pencere (canvas_w x canvas_h) icin glOrtho genislik/yukseklik argumanlari.
fun canvas_ortho_extent(w: ScreenExtent, h: ScreenExtent):<> @(double, double)
// Kameradan (cam_x, cam_y, zoom) gorunen dunya dikdortgeni.
fun view_rect(cam_x: float, cam_y: float, zoom: PosF, w: ScreenExtent, h: ScreenExtent):<> ViewRect

// Tekerlek: bir adim yakinlastirma (dy < 0 ise x1.15, degilse x0.85; [0.02, 50] araligina oturtulur) ve imlecin
// (mx, my) altindaki tuval noktasi ayni kalacak sekilde kamera kaymasi.
typedef Camera = @{
    cam_x = float,
    cam_y = float,
    zoom = PosF
}

fun wheel_camera(
    cam_x: float,
    cam_y: float,
    zoom: PosF,
    mx: ScreenPos,
    my: ScreenPos,
    dy: WheelStep
):<> Camera
// Pan: kamera fare hareketi kadar kayar (bir eksen).
fun pan_cam(cam: float, mouse: float, last_mouse: float):<> float

// Vurus girdisi: dunya koordinati ve etkin basinc (basinc <= 0 ya da NaN ise 0.8: fare / basincsiz aygit).
typedef StrokeInput = @{
    wx = float,
    wy = float,
    pressure = float
}

fun stroke_input(
    mx: float,
    my: float,
    pressure: float,
    cam_x: float,
    cam_y: float,
    zoom: PosF
):<> StrokeInput
// Vurus basindan beri gecen sure (vurus kuyrugu noktasinin zamani).
fun stroke_elapsed(now: double, start: double):<> double

// Fare dugmesinden kip: sag dugme (3) silgi, digerleri boya.
fun mode_of_button(btn: ButtonCode):<> DrawMode

// Pan dugmesi (modifiye tusu) tutuluyor mu; cv_* sinirinda `is_pan > 0` ile pan_key_of'tan gelir.
datatype PanKey =
    | PanHeld
    | PanFree

fun pan_key_of(is_pan: int):<> PanKey

// Fare olayinin yonu: pan (pan tusu tutuluyor ya da orta dugme 2), vurus ya da yok sayma.
datatype PointerRoute =
    | RoutePan
    | RouteStroke
    | RouteIgnore

// Basma: pan ya da vurus baslangici.
fun route_down(btn: ButtonCode, pan: PanKey):<> PointerRoute
// Hareket: pan, vurus (dugme 1 ya da 3) ya da yok sayma.
fun route_move(btn: ButtonCode, pan: PanKey):<> PointerRoute
// Birakma: pan (islem yok) ya da vurus sonu.
fun route_up(btn: ButtonCode, pan: PanKey):<> PointerRoute
