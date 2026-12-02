// src/window/input.dats
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "window/input.sats"

#define INPUT_DEFAULT_PRESSURE 0.8f
#define INPUT_TOOL_TIMEOUT 0.5

implement mouse_btn_of_code(code) =
    if code = 1 then
        BtnLeft()
    else if code = 2 then
        BtnMiddle()
    else if code = 3 then
        BtnRight()
    else if code = 4 then
        BtnWheelUp()
    else if code = 5 then
        BtnWheelDown()
    else
        BtnNone()

implement mouse_btn_code(b) =
    case+ b of
    | BtnNone() => 0
    | BtnLeft() => 1
    | BtnMiddle() => 2
    | BtnRight() => 3
    | BtnWheelUp() => 4
    | BtnWheelDown() => 5

// Girdi durumu (G25: surec omurlu global yok): dogrusal kutu (window/input.sats InputState), kabuk
// (window/events.dats run_app) acar ve kapatir.
implement input_state_new() =
    INPUT_STATE(@{tool = ToolMouse(), pressure = INPUT_DEFAULT_PRESSURE, last_time = 0.0})

implement input_state_free(is) = let
    val+ ~INPUT_STATE(_) = is
in
    ()
end

fn input_snapshot(is: !InputState):<> InputRec = let
    val+ INPUT_STATE(r) = is
in
    r
end

// --- Basınç Değeri Yardımcıları ---
implement input_get_default_pressure() = INPUT_DEFAULT_PRESSURE

fn input_clamp_pressure(p: float):<> float =
    if p < 0.01f then
        0.01f
    else if p > 1.0f then
        1.0f
    else
        p

// --- Kalem ve Silgi Durumu Güncelleme ---
fn input_set_tool_pressure(
    tool: InputTool,
    p: float,
    now: double,
    is: !InputState
):<!wrt> void = let
    val+ @INPUT_STATE(r) = is
    val () = r := @{tool = tool, pressure = input_clamp_pressure(p), last_time = now}
    prval () = fold@(is)
in
    ()
end

implement input_set_stylus_pressure(p, now, is) = input_set_tool_pressure(ToolStylus(), p, now, is)

implement input_set_eraser_pressure(p, now, is) = input_set_tool_pressure(ToolEraser(), p, now, is)

// --- Araç ve Basınç Sorgulama ---
fn tool_is_mouse(t: InputTool):<> bool =
    case+ t of
    | ToolMouse() => true
    | ToolStylus() => false
    | ToolEraser() => false

fn tool_is_eraser(t: InputTool):<> bool =
    case+ t of
    | ToolMouse() => false
    | ToolStylus() => false
    | ToolEraser() => true

implement input_is_stylus_active(now, is) = let
    val st = input_snapshot(is)
    val diff = now - st.last_time
in
    (not(tool_is_mouse(st.tool))) && (diff < INPUT_TOOL_TIMEOUT)
end

implement input_is_eraser_active(now, is) = let
    val st = input_snapshot(is)
    val diff = now - st.last_time
in
    tool_is_eraser(st.tool) && (diff < INPUT_TOOL_TIMEOUT)
end

implement input_stylus_tip(now, is) =
    if input_is_eraser_active(now, is) then
        TipEraser()
    else
        TipNib()

implement input_get_pressure(now, is) = let
    val st = input_snapshot(is)
in
    if input_is_stylus_active(now, is) then
        st.pressure
    else
        INPUT_DEFAULT_PRESSURE
end

// --- Buton Eşleme ve Ayrıştırma (Pan / Silgi Önceliği) ---

fn btn_is_pan_hold(b: MouseBtn):<> bool =
    case+ b of
    | BtnMiddle() => true
    | BtnRight() => true
    | BtnNone() => false
    | BtnLeft() => false
    | BtnWheelUp() => false
    | BtnWheelDown() => false

implement btn_is_none(b) =
    case+ b of
    | BtnNone() => true
    | BtnLeft() => false
    | BtnMiddle() => false
    | BtnRight() => false
    | BtnWheelUp() => false
    | BtnWheelDown() => false

implement btn_is_middle(b) =
    case+ b of
    | BtnMiddle() => true
    | BtnNone() => false
    | BtnLeft() => false
    | BtnRight() => false
    | BtnWheelUp() => false
    | BtnWheelDown() => false

fn btn_is_right(b: MouseBtn):<> bool =
    case+ b of
    | BtnRight() => true
    | BtnNone() => false
    | BtnLeft() => false
    | BtnMiddle() => false
    | BtnWheelUp() => false
    | BtnWheelDown() => false

implement btn_is_left(b) =
    case+ b of
    | BtnLeft() => true
    | BtnNone() => false
    | BtnMiddle() => false
    | BtnRight() => false
    | BtnWheelUp() => false
    | BtnWheelDown() => false

fn remap_left(active_btn: MouseBtn, tip: StylusTip):<> MouseBtn =
    case+ tip of
    | TipEraser() => BtnRight()
    | TipNib() =>
        if btn_is_pan_hold(active_btn) then
            active_btn
        else
            BtnLeft()

// Fiziksel silgi ucu veya basılı tuşlara göre buton remapping
implement input_remap_button(raw_btn, active_btn, tip) =
    if btn_is_left(raw_btn) then
        remap_left(active_btn, tip)
    else
        raw_btn

fn motion_held_left(active_btn: MouseBtn):<> MouseBtn =
    if btn_is_none(active_btn) then
        BtnLeft()
    else
        active_btn

// Hareket esnasında geçerli fare / kalem butonu seçimi
implement input_motion_button(held, active_btn) =
    case+ held of
    | HeldMiddle() => BtnMiddle()
    | HeldRight() => BtnRight()
    | HeldLeft() => motion_held_left(active_btn)
    | HeldNone() => active_btn

// Tuş bırakıldığında sonraki aktif buton durumu: basılı tutma tuşları (orta/sağ) yalnız kendi tuşları
// bırakılınca düşer; diğer her durumda aktif tuş kalmaz.
implement input_release_next_button(released_raw_btn, active_btn) =
    case+ active_btn of
    | BtnMiddle() =>
        if btn_is_middle(released_raw_btn) then
            BtnNone()
        else
            active_btn
    | BtnRight() =>
        if btn_is_right(released_raw_btn) then
            BtnNone()
        else
            active_btn
    | BtnNone() => BtnNone()
    | BtnLeft() => BtnNone()
    | BtnWheelUp() => BtnNone()
    | BtnWheelDown() => BtnNone()

// Çizginin sonlandırılıp sonlandırılmayacağı kararı
implement input_should_release_stroke(released_raw_btn, active_btn) =
    if btn_is_middle(active_btn) then
        btn_is_middle(released_raw_btn)
    else
        true
