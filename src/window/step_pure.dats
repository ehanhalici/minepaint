// src/window/step_pure.dats
// Olay dongusunun saf adimi (yuz: window/step_pure.sats). Etki kaniti yoktur (M008): pencere olayi, saat ve bekleyen olay
// sayisi tipli yanit olarak gelir; GL eylemi, cizim duzeni, uyku, log satiri ve kayit karari plan olarak doner.
// Yonlendirme ve kip kararlari eski window/events.dats ile birebir aynidir (davranis korunur).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
staload "effect/need.sats"
staload "window/input.sats"
staload "canvas/canvas.sats"
staload "ui/ui.sats"
staload "sys/screen_px.sats"
staload "sys/nzfloat.sats"
staload "sys/time_units.sats"
staload "win/win_event_pure.sats"
staload "window/step_pure.sats"

fn i2f{i:int | ~F32_EXACT_INT <= i; i <= F32_EXACT_INT}(i: int(i)):<> float = int2float_exact(i)

fn i2d(i: int):<> double = g0int2float_int_double(i)

// Olay zamani tabaninda sifir: zamani okunmayan komut ve olay alanlari (CanvasIdle/Undo/Redo, zamani olmayan olay).
fn esec_zero():<> EventSec = @{esec = 0.0}

// Vurus ici zaman azalmaz (S7): a ile b'nin buyugu.
fn esec_max(a: EventSec, b: EventSec):<> EventSec = if a.esec < b.esec then b else a

// Ayni tabanda iki saat orneginin farki.
fn clock_since(now: ClockSec, t0: ClockSec):<> Dur = @{dur = now.clk - t0.clk}

// Pencere durumunun baslangic degeri (pencere app_create ile 1000x600 acilir; kenar cubugu 250 piksel).
implement app_model_init() =
    @{
        win_w = 1000,
        win_h = 600,
        sidebar_w = 250,
        phase = PhaseRunning(),
        surface = SurfaceSettled(),
        save = SaveIdle(),
        space_key = KeyUp(),
        held = @{gesture = GestureNone(), btn = BtnNone()},
        held_x = 0.0f,
        held_y = 0.0f,
        hold_etime = esec_zero(),
        hold_clock = @{clk = 0.0},
        hold_moved = false,
        stroke_last = esec_zero()
    }

// --- Kare basi ---
fn drain_count{n:nat}(n: int(n)):<> [k:nat | k <= MAX_EVENTS_PER_FRAME] int(k) =
    if n <= MAX_EVENTS_PER_FRAME then
        n
    else
        MAX_EVENTS_PER_FRAME

fn drain_accepted{n:nat}(n: int(n)):<> DrainPlan = let
    val c = drain_count(n)
in
    @{count = c, verdict = PendingAccepted()}
end

fn drain_rejected():<> DrainPlan = @{count = 0, verdict = PendingRejected()}

implement app_drain_plan(r) = let
    val @(ok, n) = r.body
in
    if ok then drain_accepted(n) else drain_rejected()
end

implement app_drain_next(i, k, o) =
    case+ o of
    | PeekKeep() => i + 1
    | PeekConsume() => if i + 2 <= k then i + 2 else k

// --- Yardimcilar ---
fn key_is_down(k: KeyState):<> bool =
    case+ k of
    | KeyDown() => true
    | KeyUp() => false

// Jest secimi: basmada BIR kez (S1). Bosluk basili ya da orta tus pan; sag tus ya da kalemin silgi ucu silgi; diger boya.
implement gesture_of(btn, tip, space) =
    if key_is_down(space) then
        GesturePan()
    else
        case+ btn of
        | BtnMiddle() => GesturePan()
        | BtnRight() => GestureErase()
        | BtnLeft() => (
            case+ tip of
            | TipEraser() => GestureErase()
            | TipNib() => GesturePaint()
        )

// Jest suruyor mu (tipte: true kolunda indeks >= 1).
fn gesture_live{g:int}(g: Gesture(g)):<> bool(g >= 1) =
    case+ g of
    | GestureNone() => false
    | GesturePan() => true
    | GesturePaint() => true
    | GestureErase() => true

// Vurus jesti mi (boya/silgi; bekleme tiki yalniz vurusta).
fn gesture_stroke{g:int}(g: Gesture(g)):<> bool =
    case+ g of
    | GestureNone() => false
    | GesturePan() => false
    | GesturePaint() => true
    | GestureErase() => true

fn held_none():<> HeldGesture = @{gesture = GestureNone(), btn = BtnNone()}

// --- HiDPI olcegi (fiziksel -> mantiksal) ---
// v * 4 / q: her q icin sabit bolen (cozucu sabit bolmenin araligini cikarir; degisken bolende cikaramaz). Kol k
// tam olarak q = k'dir (onceki kollar q < k'yi eler); degerin v * 4 / q'ya esitligi CBMC ispatidir (tests/proofs/ui_scale.c).
fn quarter_div{v:nat | v <= 131070}(v: int(v), q: ScaleQ):<> [r:nat | r <= v] int(r) = let
    val v4 = v * 4
in
    if q <= 4 then v4 / 4
    else if q <= 5 then v4 / 5
    else if q <= 6 then v4 / 6
    else if q <= 7 then v4 / 7
    else if q <= 8 then v4 / 8
    else if q <= 9 then v4 / 9
    else if q <= 10 then v4 / 10
    else if q <= 11 then v4 / 11
    else v4 / 12
end

// Isaretli donusum, sifira dogru kesme: |sonuc| <= |x|, isaret korunur.
fn quarter_signed{x:int | ~131070 <= x; x <= 131070}(
    x: int(x),
    q: ScaleQ
):<> [r:int | (0 <= x && 0 <= r && r <= x) || (x < 0 && x <= r && r <= 0)] int(r) =
    if x >= 0 then quarter_div(x, q) else ~quarter_div(~x, q)

implement scale_log_pos(x, q) = quarter_signed(x, q)

implement scale_log_local(x, q) = quarter_signed(x, q)

implement scale_log_extent(e, q) = quarter_div(e, q)

implement scale_log_xf(x, q) = nzf_div(i2f(x * 4), posf_of_pos(q))

// Tavan: ceil(v * 4 / q) = (v * 4 + q - 1) / q, her q icin sabit bolen (quarter_div gibi). v >= 0 ve q >= 4 iken
// sonuc <= v. Pencere boyutunu ORTER: mantiksal boyut * q / 4 >= fiziksel boyut (F6; taban bolme dock'un ve ayarlar
// golgesinin altinda q / 4 pikselden ince boyanmamis serit birakiyordu).
fn quarter_ceil{v:nat | v <= 131070}(v: int(v), q: ScaleQ):<> [r:nat | r <= v] int(r) = let
    val v4 = v * 4
in
    if q <= 4 then v4 / 4
    else if q <= 5 then (v4 + 4) / 5
    else if q <= 6 then (v4 + 5) / 6
    else if q <= 7 then (v4 + 6) / 7
    else if q <= 8 then (v4 + 7) / 8
    else if q <= 9 then (v4 + 8) / 9
    else if q <= 10 then (v4 + 9) / 10
    else if q <= 11 then (v4 + 10) / 11
    else (v4 + 11) / 12
end

implement scale_cover_extent(e, q) = quarter_ceil(e, q)

// Arayuz koordinati: fiziksel imlec konumu -> mantiksal (UiState olcegiyle). Arayuz girisleri yalniz bu etiketli
// mantiksal degerleri alir (ui.sats LogPos / LogLocal / LogExtent).
fn ui_pos(u: &UiState, p: ScreenPos):<> LogPos = @{lpos = scale_log_pos(p, widgets_ui_scale(u))}

fn ui_extent(u: &UiState, e: ScreenExtent):<> LogExtent = @{lext = scale_cover_extent(e, widgets_ui_scale(u))}

// Kenar cubugunun sol kenari: [-SCREEN_PX_MAX, SCREEN_PX_MAX] (iki ScreenExtent farki; tasmasiz).
typedef SidebarX = [s:int | ~SCREEN_PX_MAX <= s; s <= SCREEN_PX_MAX] int(s)

// Sol dock'ta kenar cubugu pencerenin solundadir (x = 0), sagda win_w - sidebar_w (fiziksel; widgets_dock_w fiziksel
// dock genisligi).
fn sidebar_x_of(m: &AppModel, u: &UiState):<> SidebarX =
    if widgets_dock_left(u) then
        0
    else
        m.win_w - widgets_dock_w(u)

// Imlecin kenar cubuguna gore MANTIKSAL konumu: (ScreenPos - SidebarX) * 4 / q; |deger| <= 2 * SCREEN_PX_MAX, tasmasiz.
fn sidebar_local_x(m: &AppModel, u: &UiState, bx: ScreenPos):<> LogLocal =
    @{lloc = scale_log_local(bx - sidebar_x_of(m, u), widgets_ui_scale(u))}

fn in_sidebar(m: &AppModel, x: int, u: &UiState):<> bool =
    if not(widgets_sidebar_shown(u)) then
        false
    else if widgets_dock_left(u) then
        x < widgets_dock_w(u)
    else
        x >= sidebar_x_of(m, u)

// Sol dock'ta yuzen dugme ve kenar bolgesi aynalanir (dugme sag dock'un dugmesinin ayna goruntusudur): x -> win_w - x.
fn mirror_x(bx: ScreenPos, win_w: ScreenExtent):<> ScreenPos = let
    val d = win_w - bx
in
    (* clamp: aynalanan konum ScreenPos araligina oturtulur (iki ScreenPos farki 2x araliga cikabilir) *)
    if d > SCREEN_PX_MAX then SCREEN_PX_MAX else d
end

// Kanvasin pencere icindeki sol kenari: yalniz sol ve acik dock'ta dock genisligi kadar kayar.
fn canvas_x_of(u: &UiState):<> ScreenExtent =
    if widgets_sidebar_shown(u) && widgets_dock_left(u) then
        widgets_dock_w(u)
    else
        0

// Imlecin kanvas yerel konumu (ScreenPos - kanvas sol kenari), ScreenPos araligina oturtulur.
fn canvas_local(u: &UiState, bx: ScreenPos):<> ScreenPos = let
    val d = bx - canvas_x_of(u)
in
    (* clamp: kanvas yerel konumu ScreenPos araligina oturtulur (kanvas kenari cikarilinca alt sinira inebilir) *)
    if d < ~SCREEN_PX_MAX then ~SCREEN_PX_MAX else d
end

// Ayar dugmesinin sol kenari, dock'un sol kenarina gore MANTIKSAL konum: dock basliginda, gizleme dugmesinin hemen ICINDE
// (MINEPAINT ile ayni hizada): sag dock'ta gizleme dugmesi sag uctadir ve ayar dugmesi 34 piksel solunda (DOCK_W - 72);
// sol dock'ta gizleme sol uctadir ve ayar dugmesi sagindadir (44).
fn gear_rel_x(u: &UiState):<> ScreenPos = if widgets_dock_left(u) then 44 else DOCK_W - 72

// Ayar dugmesi isabeti icin imlec: dock'a gore mantiksal konum ScreenPos araligina oturtulur.
fn gear_local_x(m: &AppModel, u: &UiState, bx: ScreenPos):<> LogLocal = let
    val d = (sidebar_local_x(m, u, bx)).lloc
in
    (* clamp: |d| > SCREEN_PX_MAX olan konum dugmeden (dock icinde, [0, DOCK_W]) uzaktir; isabet sonucu degismez *)
    @{lloc = (if d < ~SCREEN_PX_MAX then ~SCREEN_PX_MAX else if d > SCREEN_PX_MAX then SCREEN_PX_MAX else d): LocalPx}
end

// Isaretci disi eylemlerde basinc alani okunmaz: 0 (UnitF).
fn no_pressure():<> UnitF = unitf_clamp(0.0f)

fn canvas_idle():<> CanvasCmd =
    @{act = CanvasIdle(), x = 0.0f, y = 0.0f, gesture = GestureNone(), pressure = no_pressure(), now = esec_zero()}

fn plan_of(c: CanvasCmd, f: Follow, ev: WinInput):<> EventPlan =
    @{canvas = c, follow = f, key_time = ev.key_time, now = ev.now}

fn plan_idle(ev: WinInput):<> EventPlan = plan_of(canvas_idle(), FollowNone(), ev)

// --- Durum gecisleri ---
// Yalniz tasinan pencere (ayni boy) dock kopyasini gecersiz kilmaz.
fn on_configure(m: &AppModel, w: ScreenExtent, h: ScreenExtent):<!wrt> void = let
    val same = (w = m.win_w) * (h = m.win_h)
    val () = if same then () else m.surface := SurfaceResized()
in
    (m.win_w := w; m.win_h := h)
end

fn on_client_message(m: &AppModel, c: ClientMsg):<!wrt> void =
    case+ c of
    | ClientClose() => m.phase := PhaseQuit()
    | ClientOtherMsg() => ()
    | ClientSave() => m.save := SaveNow()

// Geri al / ileri al: tuvalde jest surerken (fare ya da kalem tusu basili) yok sayilir.
fn undo_cmd(m: &AppModel, act: CanvasAct(false)):<> CanvasCmd =
    if gesture_live(m.held.gesture) then
        canvas_idle()
    else
        @{act = act, x = 0.0f, y = 0.0f, gesture = GestureNone(), pressure = no_pressure(), now = esec_zero()}

fn on_key_press(m: &AppModel, key: KeyName, u: &UiState):<!wrt> CanvasCmd =
    case+ key of
    | KeyEscape() =>
        (
            if widgets_settings_open(u) then
                widgets_settings_close(u)
            else
                m.phase := PhaseQuit();
            canvas_idle()
        )
    | KeySpace() => (m.space_key := KeyDown(); canvas_idle())
    | KeyUndo() => undo_cmd(m, CanvasUndo())
    | KeyRedo() => undo_cmd(m, CanvasRedo())
    | KeyOtherName() => canvas_idle()

fn key_is_escape(k: KeyName):<> bool =
    case+ k of
    | KeyEscape() => true
    | KeySpace() => false
    | KeyUndo() => false
    | KeyRedo() => false
    | KeyOtherName() => false

// Hex alanina giden kod: Esc 27, diger tuslar yazilan karakter.
fn hex_key_code(ev: WinInput):<> int = if key_is_escape(ev.key) then 27 else ev.ch

// Ayarlar penceresi aciksa yazilan karakter hex alanina gider (Esc once duzenlemeyi, sonra pencereyi kapatir).
fn key_press{n,nb:int}(
    m: &AppModel,
    ev: WinInput,
    canvas: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> CanvasCmd =
    // Ayarlar: yazilan karakter hex alanina; Esc yalniz alan duzenlenirken (aksi halde Esc pencereyi kapatir).
    if widgets_settings_open(u) * ((if key_is_escape(ev.key) then widgets_hex_editing(u) else ev.ch > 0): bool) then
        (widgets_settings_key(hex_key_code(ev), u); canvas_idle())
    else if widgets_dock_hex_editing(u) * (key_is_escape(ev.key) || ev.ch > 0) then
        // Docktaki ana renk alani duzenleniyor: Esc ve yazilan karakter ona gider (Enter rengi uygular).
        (widgets_dock_hex_key(hex_key_code(ev), canvas, ca, u); canvas_idle())
    else
        on_key_press(m, ev.key, u)

// Bosluk birakildi: X basili tutulan tus icin ayni zaman damgali KeyRelease + KeyPress cifti uretir; karar kuyruga
// bakistan sonra (app_on_peek) verilir.
fn on_key_release(key: KeyName):<> Follow =
    case+ key of
    | KeySpace() => FollowPeekSpace()
    | KeyEscape() => FollowNone()
    | KeyUndo() => FollowNone()
    | KeyRedo() => FollowNone()
    | KeyOtherName() => FollowNone()

// --- Fare tekerlegi ---
fn on_wheel{n,nb:int}(
    m: &AppModel,
    canvas: CanvasIn(n),
    bx: ScreenPos,
    by: ScreenPos,
    dy: WheelStep,
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void =
    if not(in_sidebar(m, bx, u)) then
        cv_on_wheel(canvas, canvas_local(u, bx), by, dy, ca)
    else if widgets_on_wheel(sidebar_local_x(m, u, bx), ui_pos(u, by), dy, u) > 0 then
        ()
    else
        cv_on_wheel(canvas, canvas_local(u, bx), by, dy, ca)

// --- Tus basma ---
fn press_in_sidebar{n,nb:int}(
    m: &AppModel,
    canvas: CanvasIn(n),
    btn: CanvasButton,
    bx: ScreenPos,
    by: ScreenPos,
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void =
    // Sol tus disindaki basmalari widgets_on_mouse_down kendisi yok sayar (kod 1 yalniz BtnLeft).
    widgets_on_mouse_down(sidebar_local_x(m, u, bx), ui_pos(u, by), mouse_btn_code(btn), canvas, ca, u)

fn floating_toggle_clicked(
    m: &AppModel,
    bx: ScreenPos,
    by: ScreenPos,
    now: ClockSec,
    u: &UiState
):<!wrt> bool =
    if widgets_sidebar_shown(u) then
        false
    else if widgets_dock_left(u) then
        widgets_try_click_floating_toggle(ui_pos(u, mirror_x(bx, m.win_w)), ui_pos(u, by), ui_extent(u, m.win_w), now.clk, u) > 0
    else
        widgets_try_click_floating_toggle(ui_pos(u, bx), ui_pos(u, by), ui_extent(u, m.win_w), now.clk, u) > 0

// Tuvalde basma: jest burada BIR kez secilir ve modele yazilir (birakmaya dek degismez).
fn press_on_canvas(
    m: &AppModel,
    btn: CanvasButton,
    bx: ScreenPos,
    by: ScreenPos,
    now: ClockSec,
    etime: EventSec,
    inp: !InputState,
    u: &UiState
):<!wrt> CanvasCmd =
    if floating_toggle_clicked(m, bx, by, now, u) then
        canvas_idle()
    else let
        val g = gesture_of(btn, input_stylus_tip(now, inp), m.space_key)
        val () = m.held := @{gesture = g, btn = btn}
    in
        @{
            act = CanvasDown(),
            x = i2f(canvas_local(u, bx)),
            y = i2f(by),
            gesture = g,
            pressure = input_get_pressure(now, inp),
            now = etime
        }
    end

// Gercek tus basmasi: jest surerken yok sayilir (S1: bosluk ya da ikinci tus suren jesti degistirmez); ayar dugmesi
// (yalniz sol), kenar cubugu ya da tuval.
fn press_routed{n,nb:int}(
    m: &AppModel,
    canvas: CanvasIn(n),
    btn: CanvasButton,
    bx: ScreenPos,
    by: ScreenPos,
    now: ClockSec,
    etime: EventSec,
    ca: !CanvasArena(n, nb),
    inp: !InputState,
    u: &UiState
):<!wrt> CanvasCmd =
    if gesture_live(m.held.gesture) then
        canvas_idle()
    else if btn_is_left(btn) && (widgets_try_click_gear(gear_local_x(m, u, bx), ui_pos(u, by), gear_rel_x(u), u) > 0) then
        canvas_idle()
    else if in_sidebar(m, bx, u) then (
        press_in_sidebar(m, canvas, btn, bx, by, ca, u);
        canvas_idle()
    ) else (
        widgets_hex_cancel(u);
        press_on_canvas(m, btn, bx, by, now, etime, inp, u)
    )

// Ayarlar penceresi aciksa pencere modaldir: sol tus pencereye gider, tekerlek ve diger tuslar yok sayilir
// (kanvas ve dock bu kare olay almaz).
fn settings_modal_press(m: &AppModel, btn: MouseBtn, ev: WinInput, u: &UiState):<!wrt> void =
    if btn_is_left(btn) then
        widgets_settings_press(ui_pos(u, ev.x), ui_pos(u, ev.y), ui_extent(u, m.win_w), ui_extent(u, m.win_h), u)
    else
        ()

// Basilan tus: tekerlek adimi (yukari, asagi), gercek tus (sol, orta, sag) ya da yok sayilan tus (BtnNone;
// S2: yatay tekerlek ve basparmak tuslari tuvale gitmez). Kalemin silgi ucu jest seciminde (gesture_of) okunur.
fn on_button_press{n,nb:int}(
    m: &AppModel,
    ev: WinInput,
    canvas: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    inp: !InputState,
    u: &UiState
):<!wrt> CanvasCmd = let
    val now = ev.now
    val btn = ev.button
in
    if widgets_settings_open(u) then (
        settings_modal_press(m, btn, ev, u);
        canvas_idle()
    ) else
        case+ btn of
        | BtnWheelUp() => (on_wheel(m, canvas, ev.x, ev.y, ~1, ca, u); canvas_idle())
        | BtnWheelDown() => (on_wheel(m, canvas, ev.x, ev.y, 1, ca, u); canvas_idle())
        | BtnNone() => canvas_idle()
        | BtnLeft() => press_routed(m, canvas, btn, ev.x, ev.y, now, ev.etime, ca, inp, u)
        | BtnMiddle() => press_routed(m, canvas, btn, ev.x, ev.y, now, ev.etime, ca, inp, u)
        | BtnRight() => press_routed(m, canvas, btn, ev.x, ev.y, now, ev.etime, ca, inp, u)
end

// --- Tus birakma ---
// Tutulan jest onu baslatan tus birakilinca biter (pan ya da vurus sonu; S1: bosluk durumu okunmaz, vurus her zaman
// canvas_finish_stroke'a ulasir). Baska tusun birakilmasi yok sayilir.
fn release_gesture(m: &AppModel, raw: MouseBtn, x: float, y: float, etime: EventSec):<!wrt> CanvasCmd = let
    val h = m.held
in
    if gesture_live(h.gesture) then
        if mouse_btn_code(raw) = mouse_btn_code(h.btn) then (
            m.held := held_none();
            @{act = CanvasUp(), x = x, y = y, gesture = h.gesture, pressure = no_pressure(), now = etime}
        ) else
            canvas_idle()
    else
        canvas_idle()
end

// Arayuz suruklemesi (kaydirici) her gercek tus birakmasiyla biter; degilse tutulan jest.
fn release_plain(m: &AppModel, ev: WinInput, raw: MouseBtn, u: &UiState):<!wrt> CanvasCmd =
    if widgets_is_dragging(u) > 0 then (
        widgets_on_mouse_up(u);
        canvas_idle()
    ) else
        release_gesture(m, raw, i2f(canvas_local(u, ev.x)), i2f(ev.y), ev.etime)

fn on_button_release(m: &AppModel, ev: WinInput, u: &UiState):<!wrt> CanvasCmd = let
    val raw = ev.button
in
    case+ raw of
    | BtnWheelUp() => canvas_idle()
    | BtnWheelDown() => canvas_idle()
    | BtnNone() => canvas_idle()
    | BtnLeft() => release_plain(m, ev, raw, u)
    | BtnMiddle() => release_plain(m, ev, raw, u)
    | BtnRight() => release_plain(m, ev, raw, u)
end

// --- Fare hareketi ---
fn motion_drag_widget{n,nb:int}(
    m: &AppModel,
    canvas: CanvasIn(n),
    mx: ScreenPos,
    my: ScreenPos,
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void =
    if widgets_settings_open(u) then
        widgets_settings_drag(ui_pos(u, mx), ui_pos(u, my), ui_extent(u, m.win_w), ui_extent(u, m.win_h), u)
    else
        widgets_on_mouse_move(sidebar_local_x(m, u, mx), ui_pos(u, my), canvas, ca, u)

// Hareket yalniz tutulan jestle canvas'a gider (jest basmada sabit; bosluk ve basili tus maskesi okunmaz).
fn motion_on_canvas(m: &AppModel, u: &UiState, ev: WinInput, inp: !InputState):<> CanvasCmd = let
    val h = m.held
in
    if gesture_live(h.gesture) then
        @{
            act = CanvasMove(),
            x = i2f(canvas_local(u, ev.x)),
            y = i2f(ev.y),
            gesture = h.gesture,
            pressure = input_get_pressure(ev.now, inp),
            now = ev.etime
        }
    else
        canvas_idle()
end

fn on_motion{n,nb:int}(
    m: &AppModel,
    ev: WinInput,
    canvas: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    inp: !InputState,
    u: &UiState
):<!wrt> CanvasCmd = let
    val ex = (if widgets_dock_left(u) then mirror_x(ev.x, m.win_w) else ev.x): ScreenPos
    val () = widgets_on_edge_hover(ui_pos(u, ex), ui_pos(u, ev.y), ui_extent(u, m.win_w), ev.now.clk, u)
in
    if widgets_is_dragging(u) > 0 then (
        motion_drag_widget(m, canvas, ev.x, ev.y, ca, u);
        canvas_idle()
    ) else if widgets_settings_open(u) then
        canvas_idle()
    else
        motion_on_canvas(m, u, ev, inp)
end

// --- Bekleme tiki durumu ---
// Vurus ici zaman azalmaz (S7): vurus jestinin Move/Up komutu son vurus zamanindan (stroke_last) kucukse ona yukseltilir
// (kuyrukta gec okunan hareketin olay zamani onceki tikten once olabilir). Down yeni vurusu baslatir; pan zamani okumaz.
fn monotone_cmd(m: &AppModel, c: CanvasCmd):<> CanvasCmd =
    if gesture_stroke(c.gesture) && (c.now.esec < m.stroke_last.esec) then
        case+ c.act of
        | CanvasMove() => @{act = c.act, x = c.x, y = c.y, gesture = c.gesture, pressure = c.pressure, now = m.stroke_last}
        | CanvasUp() => @{act = c.act, x = c.x, y = c.y, gesture = c.gesture, pressure = c.pressure, now = m.stroke_last}
        | CanvasDown() => c
        | CanvasIdle() => c
        | CanvasUndo() => c
        | CanvasRedo() => c
        | CanvasTick() => c
    else
        c

// Planlanan canvas komutu bekleme tiki durumuna islenir: basma ve hareket kare bayragini kurar, jestin son konumunu
// (odak kaybi icin) ve vurus jestinde zaman ciftini ve son vurus zamanini yeniler. `now` olayin okundugu saat.
fn track_hold(m: &AppModel, c: CanvasCmd, now: ClockSec):<!wrt> void =
    case+ c.act of
    | CanvasDown() =>
        (
            m.held_x := c.x;
            m.held_y := c.y;
            m.hold_etime := c.now;
            m.hold_clock := now;
            m.hold_moved := true;
            m.stroke_last := c.now
        )
    | CanvasMove() => (
            m.hold_moved := true;
            m.held_x := c.x;
            m.held_y := c.y;
            if gesture_stroke(c.gesture) then
                (m.hold_etime := c.now; m.hold_clock := now; m.stroke_last := c.now)
            else
                ()
        )
    | CanvasUp() => ()
    | CanvasIdle() => ()
    | CanvasUndo() => ()
    | CanvasRedo() => ()
    | CanvasTick() => ()

fn tracked(m: &AppModel, p: EventPlan):<!wrt> EventPlan = let
    val c = monotone_cmd(m, p.canvas)
    val () = track_hold(m, c, p.now)
in
    @{canvas = c, follow = p.follow, key_time = p.key_time, now = p.now}
end

// --- Odak kaybi (S3) ---
// Pencere klavye odagini kaybedince (Alt+Tab, pencere yoneticisi kisayolu) bosluk ve basili tuslar kalkmis sayilir:
// bosluk birakilir, arayuz suruklemesi biter ve tutulan jest son konumunda ve son vurus zamaninda bitirilir (vurus
// canvas_finish_stroke'a ulasir, gecmis kaydi islenir). Kayip ButtonRelease/KeyRelease sonradan gelirse yok sayilir.
fn on_focus_out(m: &AppModel, u: &UiState):<!wrt> CanvasCmd = let
    val () = m.space_key := KeyUp()
    val () = if widgets_is_dragging(u) > 0 then widgets_on_mouse_up(u) else ()
    val h = m.held
in
    if gesture_live(h.gesture) then (
        m.held := held_none();
        @{act = CanvasUp(), x = m.held_x, y = m.held_y, gesture = h.gesture, pressure = no_pressure(), now = esec_max(m.hold_etime, m.stroke_last)}
    ) else
        canvas_idle()
end

// --- Olay dagitimi ---
fn dispatch_event{n,nb:int}(
    m: &AppModel,
    ev: WinInput,
    canvas: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    inp: !InputState,
    u: &UiState
):<!wrt> EventPlan =
    case+ ev.kind of
    | WevConfigure() => (on_configure(m, ev.w, ev.h); plan_idle(ev))
    | WevClient() => (on_client_message(m, ev.client); plan_idle(ev))
    | WevKeyPress() => plan_of(key_press(m, ev, canvas, ca, u), FollowNone(), ev)
    | WevKeyRelease() => plan_of(canvas_idle(), on_key_release(ev.key), ev)
    | WevPen() => plan_of(canvas_idle(), FollowPen(), ev)
    | WevButtonPress() => plan_of(on_button_press(m, ev, canvas, ca, inp, u), FollowNone(), ev)
    | WevButtonRelease() => plan_of(on_button_release(m, ev, u), FollowNone(), ev)
    | WevMotion() => plan_of(on_motion(m, ev, canvas, ca, inp, u), FollowNone(), ev)
    | WevOther() => plan_idle(ev)
    // Pencere icerigi kayboldu: model degismez; kabuk cizim katmanina bildirir (gfx/gfx.sats gfx_expose).
    | WevExpose() => plan_of(canvas_idle(), FollowExpose(), ev)
    | WevOutOfRange() => plan_of(canvas_idle(), FollowRejectInput(), ev)
    | WevFocusOut() => plan_of(on_focus_out(m, u), FollowNone(), ev)

implement app_on_event(m, r, canvas, ca, inp, u) =
    tracked(m, dispatch_event(m, r.body, canvas, ca, inp, u))

// Tik zamani: son hareketin olay zamani + o andan beri gecen saat suresi (saat geri giderse son hareketin zamani); en az son
// vurus zamani (S7).
fn tick_time(m: &AppModel, now: ClockSec):<> EventSec = let
    val d = clock_since(now, m.hold_clock)
    val t = (if d.dur > 0.0 then @{esec = m.hold_etime.esec + d.dur} else m.hold_etime): EventSec
in
    esec_max(t, m.stroke_last)
end

// Bekleme esigi (SPESIFIKASYON): son vurus olayindan (Down/Move) beri en az bu kadar saat suresi (saniye) gectiyse tik
// planlanir; daha once degil (hizli hareket arasindaki bos kareler tik almaz). Esikten sonra her bos karede tik surer.
#define HOLD_TICK_AFTER 0.030

fn hold_idle_long_enough(m: &AppModel, now: ClockSec):<> bool = let
    val d = clock_since(now, m.hold_clock)
in
    d.dur >= HOLD_TICK_AFTER
end

implement app_tick_plan(m, now) = let
    val due = gesture_stroke(m.held.gesture) && not(m.hold_moved) && hold_idle_long_enough(m, now)
    val () = m.hold_moved := false
in
    if due then let
        val t = tick_time(m, now)
        val () = m.stroke_last := t
    in
        @{
            act = CanvasTick(),
            x = 0.0f,
            y = 0.0f,
            gesture = GestureNone(),
            pressure = no_pressure(),
            now = t
        }
    end else
        canvas_idle()
end

implement event_reject_line() = "{\"level\":\"warn\",\"event\":\"x_event\",\"status\":\"rejected\",\"reason\":\"coord_out_of_range\",\"fallback\":\"skip_event\"}"

// --- Bosluk otomatik tekrari ---
fn key_is_space(k: KeyName):<> bool =
    case+ k of
    | KeySpace() => true
    | KeyEscape() => false
    | KeyUndo() => false
    | KeyRedo() => false
    | KeyOtherName() => false

// Kuyruktaki olay ayni zaman damgali bir bosluk basmasi mi (X'in otomatik tekrar cifti).
fn paired_press(release_time: ulint, p: PeekInfo):<> bool =
    p.present && p.is_press && (p.key_time = release_time) && key_is_space(p.key)

implement app_on_peek(m, release_time, r) =
    if paired_press(release_time, r.body) then
        PeekConsume()
    else
        (m.space_key := KeyUp(); PeekKeep())

// --- Kare sonu ---
// Dock'un sol kenari mantiksal birimde (cizim; glScalef(q / 4) fiziksel kenara geri goturur).
fn sidebar_x_log(m: &AppModel, u: &UiState):<> float = scale_log_xf(sidebar_x_of(m, u), widgets_ui_scale(u))

// Kenar cubugu acikken tuval kalan genislige cizilir (fiziksel; dock'un fiziksel genisligi); pencere cubuktan darsa en
// az 1 piksel (yerlesim politikasi).
fn canvas_width_beside_sidebar(m: &AppModel, u: &UiState):<> ScreenExtent = let
    val w = m.win_w
    val s = widgets_dock_w(u)
in
    if w > s then w - s else 1
end

// Kare hizi: her kare sonunda 10 ms uyku.
#define FRAME_SLEEP_USEC 10000u

// Dock'un yerlesimi (ui.sats DockGeom): fiziksel dikdortgen [sidebar_x_of, sag kenar) x [0, win_h); sag kenar solda
// dock genisligi, sagda pencere genisligi (sidebar_x_of = win_w - dock genisligi).
fn dock_geom(m: &AppModel, u: &UiState, sx: float):<> DockGeom = let
    val px1 = (if widgets_dock_left(u) then widgets_dock_w(u) else m.win_w): ScreenExtent
in
    @{
        log = @{
            sx = sx,
            sw = i2f(DOCK_W),
            lx1 = scale_log_xf(px1, widgets_ui_scale(u)),
            ly1 = scale_log_xf(m.win_h, widgets_ui_scale(u)),
            sh = (ui_extent(u, m.win_h)).lext
        },
        phys = @{px0 = sidebar_x_of(m, u), px1 = px1, pw = widgets_dock_w(u), ph = m.win_h, win_w = m.win_w}
    }
end

implement app_frame_plan(m, r, u) = let
    val shown = widgets_sidebar_shown(u)
    val sx = sidebar_x_log(m, u)
in
    @{
        mode = (
            if shown then
                RenderWithSidebar()
            else
                RenderFloatingToggle()
        ): RenderMode,
        canvas_w = (
            if shown then
                canvas_width_beside_sidebar(m, u)
            else
                m.win_w
        ): int,
        canvas_h = m.win_h,
        win_w = m.win_w,
        win_h = m.win_h,
        ortho_w = i2d(m.win_w),
        ortho_h = i2d(m.win_h),
        win_wf = i2f((ui_extent(u, m.win_w)).lext),
        now = r.body,
        sleep_usec = FRAME_SLEEP_USEC,
        canvas_x = canvas_x_of(u),
        gear_x = sx + i2f(gear_rel_x(u)),
        ui_scale = i2f(widgets_ui_scale(u)) * 0.25f,
        ui_w = (ui_extent(u, m.win_w)).lext,
        ui_h = (ui_extent(u, m.win_h)).lext,
        dock = widgets_dock_plan(m.surface, dock_geom(m, u, sx), u)
    }
end

implement app_continues(m) =
    case+ m.phase of
    | PhaseRunning() => true
    | PhaseQuit() => false

implement app_take_save(m) = let
    val s = m.save
    val () = m.save := SaveIdle()
in
    s
end

implement app_presented(m, u) =
    case+ m.surface of
    | SurfaceSettled() => ()
    | SurfaceResized() => (m.surface := SurfaceSettled(); widgets_dock_drop(u))

implement app_surface(m, s) =
    case+ s of
    | SurfaceLives() => ()
    | SurfaceGone() => m.phase := PhaseQuit()

// --- Kare retleri ---
implement frame_reject_due(r, k) =
    case+ k of
    | RejectDabLimit() => r.canvas.dab_limit
    | RejectCanvasInput() => r.canvas_input
    | RejectSidebarPanel() => r.ui.panel_size
    | RejectSidebarWheel() => r.ui.wheel_input
    | RejectSidebarText() => r.ui.text_clip
    | RejectHistoryOverflow() => r.history_overflow
    | RejectCanvasMemory() => r.canvas_memory
    | RejectSurfaceMemory() => r.surface_memory

implement frame_reject_kind_at(k) =
    case+ k of
    | 0 => RejectDabLimit()
    | 1 => RejectCanvasInput()
    | 2 => RejectSidebarPanel()
    | 3 => RejectSidebarWheel()
    | 4 => RejectSidebarText()
    | 5 => RejectHistoryOverflow()
    | 6 => RejectCanvasMemory()
    | k => RejectSurfaceMemory()

// Ayristirici reti (ui/ui_scale.dats): q = 4 ile surer, acilista tek satir.
implement ui_scale_rejected(v) =
    case+ v of
    | ScaleAccepted() => false
    | ScaleMissing() => true
    | ScaleOutOfRange() => true

implement ui_scale_reject_line(v) =
    case+ v of
    | ScaleMissing() =>
        "{\"level\":\"warn\",\"event\":\"ui_scale\",\"status\":\"rejected\",\"reason\":\"xft_dpi_missing\",\"fallback\":\"scale_1\"}"
    | ScaleOutOfRange() =>
        "{\"level\":\"warn\",\"event\":\"ui_scale\",\"status\":\"rejected\",\"reason\":\"xft_dpi_out_of_range\",\"fallback\":\"scale_1\"}"

implement frame_reject_line(k) =
    case+ k of
    | RejectDabLimit() =>
        "{\"level\":\"warn\",\"event\":\"dab_limit\",\"status\":\"rejected\",\"reason\":\"max_dabs_per_motion\",\"fallback\":\"truncate_motion\"}"
    | RejectCanvasInput() =>
        "{\"level\":\"warn\",\"event\":\"canvas_input\",\"status\":\"rejected\",\"reason\":\"out_of_range\",\"fallback\":\"skip_event\"}"
    | RejectSidebarPanel() =>
        "{\"level\":\"warn\",\"event\":\"sidebar_panel\",\"status\":\"rejected\",\"reason\":\"out_of_range\",\"fallback\":\"skip_frame\"}"
    | RejectSidebarWheel() =>
        "{\"level\":\"warn\",\"event\":\"sidebar_wheel\",\"status\":\"rejected\",\"reason\":\"out_of_range\",\"fallback\":\"no_scroll\"}"
    | RejectSidebarText() =>
        "{\"level\":\"warn\",\"event\":\"sidebar_text\",\"status\":\"rejected\",\"reason\":\"text_too_long\",\"fallback\":\"truncate\"}"
    | RejectHistoryOverflow() =>
        "{\"level\":\"warn\",\"event\":\"history_overflow\",\"status\":\"rejected\",\"reason\":\"stroke_exceeds_patch_pool\",\"fallback\":\"clear_history\"}"
    | RejectCanvasMemory() =>
        "{\"level\":\"warn\",\"event\":\"canvas_memory\",\"status\":\"failed\",\"reason\":\"tile_reserve\",\"fallback\":\"hold_camera\"}"
    | RejectSurfaceMemory() =>
        "{\"level\":\"warn\",\"event\":\"surface_memory\",\"status\":\"failed\",\"reason\":\"image_alloc\",\"fallback\":\"keep_old_size\"}"

// --- Cikis ---
// Okuma hatasi ya da tavanda kesilmis dosya varken cikis onceki dosyanin uzerine yazmaz (SavePolicy).
implement app_quit_save(p) =
    case+ p of
    | SaveAllowed() => QuitWriteSession()
    | SaveSuppressedLoadFailed() => QuitReportSuppressed()
    | SaveSuppressedLoadTruncated() => QuitReportSuppressed()
