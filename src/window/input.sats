// src/window/input.sats
// Girdi durumu yuzu: fare tusu / kalem ucu turleri, basinc ve tus eslemesi (gerceklemesi window/input.dats).

// Kalem ucunun hangi yüzü (silgi ucu sol tuşu sağ tuşa çevirir)
datatype StylusTip =
      TipNib
    | TipEraser

// Hareket olayında basılı tutulan fare tuşu (öncelik: orta > sağ > sol)
datatype HeldButton =
      HeldNone
    | HeldLeft
    | HeldMiddle
    | HeldRight

// X11 buton numarası sınırında ayrıştırılan tuş türü
datatype MouseBtn =
      BtnNone
    | BtnLeft
    | BtnMiddle
    | BtnRight
    | BtnWheelUp
    | BtnWheelDown

fun mouse_btn_of_code(code: int): MouseBtn = "ext#mouse_btn_of_code"
// X11 buton numarasi (0 = tus yok, 1..5); canvas/ui sinirina int olarak verilir.
fun mouse_btn_code(b: MouseBtn): [c:nat | c <= 5] int(c) = "ext#mouse_btn_code"
fun input_get_default_pressure(): float = "ext#input_get_default_pressure"
fun input_set_stylus_pressure(p: float, now: double): void = "ext#input_set_stylus_pressure"
fun input_set_eraser_pressure(p: float, now: double): void = "ext#input_set_eraser_pressure"
fun input_is_stylus_active(now: double): bool = "ext#input_is_stylus_active"
fun input_is_eraser_active(now: double): bool = "ext#input_is_eraser_active"
fun input_stylus_tip(now: double): StylusTip = "ext#input_stylus_tip"
fun input_get_pressure(now: double): float = "ext#input_get_pressure"
fun btn_is_none(b: MouseBtn): bool = "ext#btn_is_none"
fun btn_is_middle(b: MouseBtn): bool = "ext#btn_is_middle"
fun btn_is_left(b: MouseBtn): bool = "ext#btn_is_left"
fun input_remap_button(
    raw_btn: MouseBtn,
    active_btn: MouseBtn,
    tip: StylusTip
): MouseBtn = "ext#input_remap_button"
fun input_motion_button(
    held: HeldButton,
    active_btn: MouseBtn
): MouseBtn = "ext#input_motion_button"
fun input_release_next_button(
    released_raw_btn: MouseBtn,
    active_btn: MouseBtn
): MouseBtn = "ext#input_release_next_button"
fun input_should_release_stroke(
    released_raw_btn: MouseBtn,
    active_btn: MouseBtn
): bool = "ext#input_should_release_stroke"
