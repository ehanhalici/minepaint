// src/gfx_cpu/raster_pure.sats
// SAF (`:<!wrt>`: yalniz odunc diziye yazar): arayuz komutlarinin (gfx/draw_cmd.sats DrawCmd) tarayicisi. Ilkeller ucgene
// bolunur. Koseler 1/256 piksele oturtulmus TAMSAYIDIR ve bir piksel merkezinin kenarin hangi yaninda oldugu 64 bit
// tamsayi carpimiyla sinanir (edge_pure.sats; dogrulugu tiptedir): ortak kenarli ucgenler, koseler piksel merkezine
// dusse bile, her pikseli tam bir kez boyar.
staload "win/image_box.sats"
staload "gfx/draw_cmd.sats"
staload "gfx_cpu/frame_pure.sats"
staload "gfx_cpu/edge_pure.sats"

// Kose: konum ve duz (alfayla carpilmamis) renk.
typedef VtxI(x:int, y:int) = @{vx = int(x), vy = int(y), r = float, g = float, b = float, a = float}
typedef Vtx = [x,y:int | ~Q8_MAX <= x; x <= Q8_MAX; ~Q8_MAX <= y; y <= Q8_MAX] VtxI(x, y)

// Yorumlayicinin durumu: olcek, pencere, acik ilkel ve bekleyen koseleri (n: ilkelin basindan beri, 3'te doyar ya da
// ilkel bitince 0'a doner), gecerli renk, bu gecisin boyadigi alan.
typedef UiPen = @{
    scale = float,
    win = Clip,
    prim = Prim,
    n = natLte(3),
    p0 = Vtx,
    p1 = Vtx,
    p2 = Vtx,
    cr = float,
    cg = float,
    cb = float,
    ca = float,
    touched = Clip
}

fun pen_none():<> UiPen
// Gecis basi: olcek ve pencere kurulur, boyanan alan bosalir.
fun pen_begin(scale: float, win: Clip):<> UiPen

// Tek komut. CmdTexOn dock onbellegini (dock, dockr dikdortgeni) yerine kopyalar; ardindan gelen dokulu dortgen ayni
// dikdortgendir (ui/widgets.dats dock_key_same: yerlesim degismedi) ve ayrica cizilmez.
fun pen_cmd{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}(
    fr: !ImagePx(n),
    dock: !ImagePx(n),
    d: ImageDim(w, h, n),
    dockr: Clip,
    p: &UiPen,
    c: DrawCmd
):<!wrt> void
