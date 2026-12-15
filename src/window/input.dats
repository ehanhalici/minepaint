// src/window/input.dats
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/nzfloat.sats"
staload "sys/time_units.sats"
staload "window/input.sats"

// Fare ya da basincsiz aygitin acik basinci (sensor yok; libmypaint'in fare varsayilani ile ayni sayi).
#define INPUT_MOUSE_PRESSURE 0.8f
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
// (window/events.dats run_app) acar ve kapatir. Fare basinci burada BIR kez UnitF yapilir.
implement input_state_new() = let
    val mp = unitf_clamp(INPUT_MOUSE_PRESSURE)
in
    INPUT_STATE(@{tool = ToolMouse(), pressure = mp, mouse_p = mp, last_time = @{clk = 0.0}})
end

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
implement input_get_default_pressure() = INPUT_MOUSE_PRESSURE

// Ham sensor ornegi -> UnitF: [0.01, 1] (alt taban 0.01: dokunus sifir basincla kaybolmaz). NaN ornek (NaN eksen
// araligi) sensor degeri degildir: fare basinci yazilir (eskiden canvas'in `basinc > 0 degilse 0.8` nobetcisi ayni sonucu
// verirdi; artik karar burada ve acik).
fn input_clamp_pressure(p: float, mouse_p: UnitF):<> UnitF =
    if p >= 0.01f then
        unitf_clamp(p)
    else if p < 0.01f then
        unitf_clamp(0.01f)
    else
        mouse_p

// --- Kalem ve Silgi Durumu Güncelleme ---
fn input_set_tool_pressure(
    tool: InputTool,
    p: float,
    now: ClockSec,
    is: !InputState
):<!wrt> void = let
    val+ @INPUT_STATE(r) = is
    val () = r := @{tool = tool, pressure = input_clamp_pressure(p, r.mouse_p), mouse_p = r.mouse_p, last_time = now}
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

// Son kalem orneginden beri gecen saat suresi [0, INPUT_TOOL_TIMEOUT) icinde mi (geri giden saat: etkin degil).
fn tool_recent(now: ClockSec, last: ClockSec):<> bool = let
    val d = now.clk - last.clk
in
    (d >= 0.0) && (d < INPUT_TOOL_TIMEOUT)
end

implement input_is_stylus_active(now, is) = let
    val st = input_snapshot(is)
in
    (not(tool_is_mouse(st.tool))) && tool_recent(now, st.last_time)
end

implement input_is_eraser_active(now, is) = let
    val st = input_snapshot(is)
in
    tool_is_eraser(st.tool) && tool_recent(now, st.last_time)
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
        st.mouse_p
end

implement btn_is_left(b) =
    case+ b of
    | BtnLeft() => true
    | BtnNone() => false
    | BtnMiddle() => false
    | BtnRight() => false
    | BtnWheelUp() => false
    | BtnWheelDown() => false
