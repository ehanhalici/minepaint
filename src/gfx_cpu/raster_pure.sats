// src/gfx_cpu/raster_pure.sats
// SAF (`:<!wrt>`: yalniz odunc diziye yazar): arayuz komutlarinin (gfx/draw_cmd.sats DrawCmd) tarayicisi. Ilkeller ucgene
// bolunur. Koseler 1/256 piksele oturtulmus TAMSAYIDIR ve bir piksel merkezinin kenarin hangi yaninda oldugu cift
// duyarlikta YUVARLAMASIZ carpimla sinanir (|carpim| < 2^53): ortak kenarli ucgenler, koseler piksel merkezine dusse
// bile, her pikseli tam bir kez boyar.
staload "x11/image_box.sats"
staload "gfx/draw_cmd.sats"
staload "gfx_cpu/frame_pure.sats"

// Fiziksel piksel konumu x 256; pencere disi koseler de tutulur (|konum| <= 65536 piksel).
#define Q8_MAX 16777216
typedef Q8 = [q:int | ~Q8_MAX <= q; q <= Q8_MAX] int(q)

// Kose: konum ve duz (alfayla carpilmamis) renk.
typedef Vtx = @{vx = Q8, vy = Q8, r = float, g = float, b = float, a = float}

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
