// src/window/input.sats
// Girdi durumu yuzu: fare tusu / kalem ucu turleri, basinc (gerceklemesi window/input.dats).
staload "sys/nzfloat.sats"
staload "sys/time_units.sats"

// Kalem ucunun hangi yüzü (silgi ucu sol tuşu silgi jestine çevirir)
datatype StylusTip =
      TipNib
    | TipEraser

// Hareket olayında basılı tutulan fare tuşu (öncelik: orta > sağ > sol)
datatype HeldButton =
      HeldNone
    | HeldLeft
    | HeldMiddle
    | HeldRight

// Pencere arka ucunun sınırda ayrıştırdığı tuş. Statik indeks X11 düzenindeki numaradır; BtnNone (indeks 0) tuvale ve arayüze
// gitmeyen her numaradır (0 ve 6..255: yatay tekerlek 6/7, başparmak tuşları 8/9 ...). Kurucular argümansızdır (kutusuz).
datatype WinButton(int) =
      BtnNone(0)
    | BtnLeft(1)
    | BtnMiddle(2)
    | BtnRight(3)
    | BtnWheelUp(4)
    | BtnWheelDown(5)

typedef MouseBtn = [b:int | 0 <= b; b <= 5] WinButton(b)
// Tuvalde jest başlatabilen GERÇEK tuşlar (sol, orta, sağ). BtnNone ve tekerlek bu tipe giremez: jest seçimi
// (window/step_pure.dats gesture_of) yalnız bunu alır (tests/negative/canvas_button_zero.dats).
typedef CanvasButton = [b:int | 1 <= b; b <= 3] WinButton(b)

// Kalem/silgi araci ve son basinc (pencere arka ucunun kalem orneklerinden): dogrusal sahip (G25: surec omurlu global yok). Kabuk
// (window/events.dats run_app) input_state_new ile acar, olay dongusune ve pencere arka ucuna `!` ile odunc verir, kapanista
// input_state_free ile birakir. Saydam datavtype'tir (assume yok): icerigi duz veridir (arac, basinc, zaman), tutamac
// ya da kaynak tasimaz; okuma/yazma bu yuzun islevleriyle yapilir (window/input.dats).
// Basinc anlami: `tool` sensor kaynagidir. ToolMouse = basinc sensoru YOK (fare ya da basincsiz aygit): okunan basinc acik
// fare degeridir (`mouse_p`, INPUT_MOUSE_PRESSURE 0.8, durum kurulurken BIR kez UnitF yapilir). ToolStylus / ToolEraser =
// sensor ornegi (`pressure`, [0.01, 1] UnitF; ham ornek NaN ise sensor degeri yok sayilir ve fare degeri yazilir).
datatype InputTool =
    | ToolMouse
    | ToolStylus
    | ToolEraser

typedef InputRec = @{
    tool = InputTool,
    pressure = UnitF,
    mouse_p = UnitF,
    last_time = ClockSec
}

datavtype InputState =
    INPUT_STATE of (InputRec)

fun input_state_new():<!wrt> InputState = "ext#input_state_new"
fun input_state_free(is: InputState):<!wrt> void = "ext#input_state_free"

fun mouse_btn_of_code(code: int):<> MouseBtn = "ext#mouse_btn_of_code"
// X11 duzenindeki buton numarasi (statik indeks; 0 = tuvale gitmeyen tus).
fun mouse_btn_code{b:int}(b: WinButton(b)):<> int(b) = "ext#mouse_btn_code"
// Basinc ekseni olmayan kalem icin arka ucun yazdigi ham varsayilan (INPUT_MOUSE_PRESSURE ile ayni sayi).
fun input_get_default_pressure():<> float = "ext#input_get_default_pressure"
// Ham sensor ornegi (normalize deger): [0.01, 1]'e kirpilip UnitF olarak saklanir; NaN ornek sensor degeri degildir.
fun input_set_stylus_pressure(
    p: float,
    now: ClockSec,
    is: !InputState
):<!wrt> void = "ext#input_set_stylus_pressure"
fun input_set_eraser_pressure(
    p: float,
    now: ClockSec,
    is: !InputState
):<!wrt> void = "ext#input_set_eraser_pressure"
fun input_is_stylus_active(now: ClockSec, is: !InputState):<> bool = "ext#input_is_stylus_active"
fun input_is_eraser_active(now: ClockSec, is: !InputState):<> bool = "ext#input_is_eraser_active"
fun input_stylus_tip(now: ClockSec, is: !InputState):<> StylusTip = "ext#input_stylus_tip"
// Kalem/silgi etkin: son ornekten beri gecen saat suresi [0, INPUT_TOOL_TIMEOUT) icinde. Saat geri gittiyse (negatif
// sure; duvar saati, S4) kalem etkin SAYILMAZ: eskiden negatif sure zaman asimini hic dolmuyor gosteriyor, silgi ucundan
// sonra saat geri atladiginda fare sol tusu o sure boyunca silgi oluyordu. Sonraki kalem ornegi durumu yeniler.
// Etkin basinc: kalem son INPUT_TOOL_TIMEOUT icinde ornek verdiyse sensor degeri, degilse acik fare degeri.
fun input_get_pressure(now: ClockSec, is: !InputState):<> UnitF = "ext#input_get_pressure"
fun btn_is_left{b:int}(b: WinButton(b)):<> bool(b == 1) = "ext#btn_is_left"
