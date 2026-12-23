// src/canvas/view_pure.sats
// SAF (etki kaniti yok, GL yok; M008): tuval kamerasi ve girdi esleme hesabi. Ekran -> dunya donusumu, gorunen dunya
// dikdortgeni, tekerlek yakinlastirmasi ve imlec altinda sabit kalan kamera kaymasi, pan, etkin basinc, vurus suresi,
// pencere ortografisi ve fare olayinin yonlendirilmesi (pan / vurus / yok sayma). Canvas GL kabugu
// (canvas/canvas.dats) bu sonuclari yalniz GL'e ve vurus kuyruguna iletir. Gerceklemesi canvas/view_pure.dats.
staload "canvas/surface_target.sats"
staload "canvas/layer_box.sats"
staload "canvas/tile_pure.sats"
staload "sys/screen_px.sats"
staload "sys/nzfloat.sats"

// --- Girdi ayristirma (cv_* sinirinda BIR kez; canvas/canvas.dats). Pencere boyutu, imlec konumu ve tekerlek adimi
// sys/bounded_int.hats screen_extent_try / screen_pos_try / wheel_step_try ile ayristirilir. ---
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

// Gorunumun ortasindaki tile (canvas/tile_pure.sats Focus). Kamera sayi degilse known = false; TILE_COORD_MAX'tan uzak
// kamera sinirdaki tile'a oturur.
fun view_focus(l: LIx, cam: Camera, w: ScreenExtent, h: ScreenExtent):<> Focus

// Son kabul edilen kamera ve gorunum boyutu. Kamera ancak odagin halkasina bellek ayrilabildiyse kabul edilir
// (canvas/canvas.dats cv_settle_camera); ayrilamadiysa buraya doner: kaydirma durur, cizim surer. told: bu tikaniklik
// bildirildi (kamera yeni bir kareye gecene dek ikinci kez bildirilmez; ayni kare icinde kaydirmak saymaz).
typedef CamHold = @{
    cam = Camera,
    vw = ScreenExtent,
    vh = ScreenExtent,
    told = bool
}
fun hold_first(cam: Camera):<> CamHold
// slide: ayni kare icinde. accept: yeni bir karenin ustune gecildi (bellek alindi): sonraki tikaniklik yeniden bildirilir.
fun hold_slide(p: CamHold, cam: Camera):<> CamHold
fun hold_accept(p: CamHold, cam: Camera):<> CamHold
fun hold_refuse(p: CamHold):<> CamHold
fun hold_view(p: CamHold, w: ScreenExtent, h: ScreenExtent):<> CamHold

// Vurus girdisi: dunya koordinati ve basinc. Basinc birim araliktadir (UnitF): kaynagi pencerenin girdi durumudur
// (window/input.sats input_get_pressure: kalem ornegi ya da fare/basincsiz aygit icin acik INPUT_MOUSE_PRESSURE); canvas
// "0 ya da NaN ise 0.8" gibi bir nobetci yorumlamaz (tests/negative/stroke_input_raw_pressure.dats).
typedef StrokeInput = @{
    wx = float,
    wy = float,
    pressure = float
}

fun stroke_input(
    mx: float,
    my: float,
    pressure: UnitF,
    cam_x: float,
    cam_y: float,
    zoom: PosF
):<> StrokeInput
// Birakma noktasi: yalniz konum. Basinc alani okunmaz (canvas/stroke_pure.dats stroke_window_finish ve
// stroke_settle_target birakmada penceredeki son noktanin basincini kullanir); 0 yazilir.
fun stroke_release_input(mx: float, my: float, cam_x: float, cam_y: float, zoom: PosF):<> StrokeInput
// Vurus basindan beri gecen sure (vurus kuyrugu noktasinin zamani).
fun stroke_elapsed(now: double, start: double):<> double

