// src/window/step_pure.dats
// Olay dongusunun saf adimi (yuz: window/step_pure.sats). Etki kaniti yoktur (M008): X olayi, saat ve bekleyen olay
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
staload "window/step_pure.sats"

fn i2f{i:int | ~F32_EXACT_INT <= i; i <= F32_EXACT_INT}(i: int(i)):<> float = int2float_exact(i)

fn i2d(i: int):<> double = g0int2float_int_double(i)

implement xinput_blank(k, now) =
    @{
        kind = k,
        x = 0,
        y = 0,
        w = 0,
        h = 0,
        button = 0,
        held = HeldNone(),
        key = KeyOtherName(),
        key_time = 0UL,
        ch = 0,
        client = ClientOtherMsg(),
        now = now,
        xtime = 0.0
    }

// Pencere durumunun baslangic degeri (pencere app_create ile 1000x600 acilir; kenar cubugu 250 piksel).
implement app_model_init() =
    @{
        win_w = 1000,
        win_h = 600,
        sidebar_w = 250,
        phase = PhaseRunning(),
        space_key = KeyUp(),
        current_mouse_btn = BtnNone(),
        hold_on = false,
        hold_xtime = 0.0,
        hold_clock = 0.0,
        hold_moved = false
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

// --- Yardimcilar ---
fn key_is_down(k: KeyState):<> bool =
    case+ k of
    | KeyDown() => true
    | KeyUp() => false

// Pan modu: orta tus veya basili bosluk (canvas siniri int bayrak ister).
fn pan_flag_of(btn: MouseBtn, space: KeyState):<> int =
    if btn_is_middle(btn) || key_is_down(space) then
        1
    else
        0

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

// Arayuz koordinati: fiziksel imlec konumu -> mantiksal (UiState olcegiyle).
fn ui_pos(u: &UiState, p: ScreenPos):<> ScreenPos = scale_log_pos(p, widgets_ui_scale(u))

fn ui_extent(u: &UiState, e: ScreenExtent):<> ScreenExtent = scale_log_extent(e, widgets_ui_scale(u))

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
fn sidebar_local_x(m: &AppModel, u: &UiState, bx: ScreenPos):<> LocalPx =
    scale_log_local(bx - sidebar_x_of(m, u), widgets_ui_scale(u))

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
fn canvas_x_of(m: &AppModel, u: &UiState):<> ScreenExtent =
    if widgets_sidebar_shown(u) && widgets_dock_left(u) then
        widgets_dock_w(u)
    else
        0

// Imlecin kanvas yerel konumu (ScreenPos - kanvas sol kenari), ScreenPos araligina oturtulur.
fn canvas_local(m: &AppModel, u: &UiState, bx: ScreenPos):<> ScreenPos = let
    val d = bx - canvas_x_of(m, u)
in
    (* clamp: kanvas yerel konumu ScreenPos araligina oturtulur (kanvas kenari cikarilinca alt sinira inebilir) *)
    if d < ~SCREEN_PX_MAX then ~SCREEN_PX_MAX else d
end

// Ayar dugmesinin sol kenari, dock'un sol kenarina gore MANTIKSAL konum: dock basliginda, gizleme dugmesinin hemen ICINDE
// (MINEPAINT ile ayni hizada): sag dock'ta gizleme dugmesi sag uctadir ve ayar dugmesi 34 piksel solunda (DOCK_W - 72);
// sol dock'ta gizleme sol uctadir ve ayar dugmesi sagindadir (44).
fn gear_rel_x(u: &UiState):<> ScreenPos = if widgets_dock_left(u) then 44 else DOCK_W - 72

// Ayar dugmesi isabeti icin imlec: dock'a gore mantiksal konum ScreenPos araligina oturtulur.
fn gear_local_x(m: &AppModel, u: &UiState, bx: ScreenPos):<> ScreenPos = let
    val d = sidebar_local_x(m, u, bx)
in
    (* clamp: |d| > SCREEN_PX_MAX olan konum dugmeden (dock icinde, [0, DOCK_W]) uzaktir; isabet sonucu degismez *)
    if d < ~SCREEN_PX_MAX then ~SCREEN_PX_MAX else if d > SCREEN_PX_MAX then SCREEN_PX_MAX else d
end

fn canvas_idle(now: double):<> CanvasCmd =
    @{act = CanvasIdle(), x = 0.0f, y = 0.0f, btn = 0, pan = 0, pressure = 0.0f, now = now}

fn plan_of(c: CanvasCmd, f: Follow, ev: XInput):<> EventPlan =
    @{canvas = c, follow = f, key_time = ev.key_time, now = ev.now}

fn plan_idle(ev: XInput):<> EventPlan = plan_of(canvas_idle(ev.now), FollowNone(), ev)

// --- Durum gecisleri ---
fn on_configure(m: &AppModel, w: ScreenExtent, h: ScreenExtent):<!wrt> void =
    (m.win_w := w; m.win_h := h)

fn on_client_message(m: &AppModel, c: ClientMsg):<!wrt> void =
    case+ c of
    | ClientWmDelete() => m.phase := PhaseQuit()
    | ClientOtherMsg() => ()

// Geri al / ileri al: fare ya da kalem tusu basiliyken (vurus suruyor) yok sayilir.
fn undo_cmd(m: &AppModel, act: CanvasAct, now: double):<> CanvasCmd =
    if btn_is_none(m.current_mouse_btn) then
        @{act = act, x = 0.0f, y = 0.0f, btn = 0, pan = 0, pressure = 0.0f, now = now}
    else
        canvas_idle(now)

fn on_key_press(m: &AppModel, key: KeyName, now: double, u: &UiState):<!wrt> CanvasCmd =
    case+ key of
    | KeyEscape() =>
        (
            if widgets_settings_open(u) then
                widgets_settings_close(u)
            else
                m.phase := PhaseQuit();
            canvas_idle(now)
        )
    | KeySpace() => (m.space_key := KeyDown(); canvas_idle(now))
    | KeyUndo() => undo_cmd(m, CanvasUndo(), now)
    | KeyRedo() => undo_cmd(m, CanvasRedo(), now)
    | KeyOtherName() => canvas_idle(now)

fn key_is_escape(k: KeyName):<> bool =
    case+ k of
    | KeyEscape() => true
    | KeySpace() => false
    | KeyUndo() => false
    | KeyRedo() => false
    | KeyOtherName() => false

// Hex alanina giden kod: Esc 27, diger tuslar yazilan karakter.
fn hex_key_code(ev: XInput):<> int = if key_is_escape(ev.key) then 27 else ev.ch

// Ayarlar penceresi aciksa yazilan karakter hex alanina gider (Esc once duzenlemeyi, sonra pencereyi kapatir).
fn key_press{n,nb:int}(
    m: &AppModel,
    ev: XInput,
    canvas: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> CanvasCmd =
    // Ayarlar: yazilan karakter hex alanina; Esc yalniz alan duzenlenirken (aksi halde Esc pencereyi kapatir).
    if widgets_settings_open(u) * ((if key_is_escape(ev.key) then widgets_hex_editing(u) else ev.ch > 0): bool) then
        (widgets_settings_key(hex_key_code(ev), u); canvas_idle(ev.now))
    else if widgets_dock_hex_editing(u) * (key_is_escape(ev.key) || ev.ch > 0) then
        // Docktaki ana renk alani duzenleniyor: Esc ve yazilan karakter ona gider (Enter rengi uygular).
        (widgets_dock_hex_key(hex_key_code(ev), canvas, ca, u); canvas_idle(ev.now))
    else
        on_key_press(m, ev.key, ev.now, u)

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
        cv_on_wheel(canvas, canvas_local(m, u, bx), by, dy, ca)
    else if widgets_on_wheel(sidebar_local_x(m, u, bx), ui_pos(u, by), dy, u) > 0 then
        ()
    else
        cv_on_wheel(canvas, canvas_local(m, u, bx), by, dy, ca)

// X tekerlegi 4/5 numarali tus olarak bildirir: tekerlek adimi ile siradan tus ayri yollardan gider.
datatype WheelOrButton =
    | WheelStep
    | PlainButton

fn wheel_or_button(btn: MouseBtn):<> WheelOrButton =
    case+ btn of
    | BtnWheelUp() => WheelStep()
    | BtnWheelDown() => WheelStep()
    | BtnNone() => PlainButton()
    | BtnLeft() => PlainButton()
    | BtnMiddle() => PlainButton()
    | BtnRight() => PlainButton()

// Tekerlek yonu: ~1 yukari, 1 asagi; tekerlek olmayan tus 0 (o yol on_wheel'e hic gelmez).
fn wheel_direction(btn: MouseBtn):<> [d:int | d >= ~1; d <= 1] int(d) =
    case+ btn of
    | BtnWheelUp() => ~1
    | BtnWheelDown() => 1
    | BtnNone() => 0
    | BtnLeft() => 0
    | BtnMiddle() => 0
    | BtnRight() => 0

// --- Tus basma ---
fn press_in_sidebar{n,nb:int}(
    m: &AppModel,
    canvas: CanvasIn(n),
    btn: MouseBtn,
    bx: ScreenPos,
    by: ScreenPos,
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void =
    if btn_is_left(btn) then
        widgets_on_mouse_down(sidebar_local_x(m, u, bx), ui_pos(u, by), mouse_btn_code(btn), canvas, ca, u)
    else
        ()

fn floating_toggle_clicked(
    m: &AppModel,
    bx: ScreenPos,
    by: ScreenPos,
    now: double,
    u: &UiState
):<!wrt> bool =
    if widgets_sidebar_shown(u) then
        false
    else if widgets_dock_left(u) then
        widgets_try_click_floating_toggle(ui_pos(u, mirror_x(bx, m.win_w)), ui_pos(u, by), ui_extent(u, m.win_w), now, u) > 0
    else
        widgets_try_click_floating_toggle(ui_pos(u, bx), ui_pos(u, by), ui_extent(u, m.win_w), now, u) > 0

fn press_on_canvas(
    m: &AppModel,
    btn: MouseBtn,
    bx: ScreenPos,
    by: ScreenPos,
    now: double,
    xtime: double,
    inp: !InputState,
    u: &UiState
):<!wrt> CanvasCmd =
    if floating_toggle_clicked(m, bx, by, now, u) then
        canvas_idle(now)
    else
        @{
            act = CanvasDown(),
            x = i2f(canvas_local(m, u, bx)),
            y = i2f(by),
            btn = mouse_btn_code(btn),
            pan = pan_flag_of(btn, m.space_key),
            pressure = input_get_pressure(now, inp),
            now = xtime
        }

fn press_routed{n,nb:int}(
    m: &AppModel,
    canvas: CanvasIn(n),
    btn: MouseBtn,
    bx: ScreenPos,
    by: ScreenPos,
    now: double,
    xtime: double,
    ca: !CanvasArena(n, nb),
    inp: !InputState,
    u: &UiState
):<!wrt> CanvasCmd = let
    val () = m.current_mouse_btn := btn
in
    if btn_is_left(btn) && (widgets_try_click_gear(gear_local_x(m, u, bx), ui_pos(u, by), gear_rel_x(u), u) > 0) then
        canvas_idle(now)
    else if in_sidebar(m, bx, u) then (
        press_in_sidebar(m, canvas, btn, bx, by, ca, u);
        canvas_idle(now)
    ) else (
        widgets_hex_cancel(u);
        press_on_canvas(m, btn, bx, by, now, xtime, inp, u)
    )
end

// Ayarlar penceresi aciksa pencere modaldir: sol tus pencereye gider, tekerlek ve diger tuslar yok sayilir
// (kanvas ve dock bu kare olay almaz).
fn settings_modal_press(m: &AppModel, btn: MouseBtn, ev: XInput, u: &UiState):<!wrt> void =
    if btn_is_left(btn) then
        widgets_settings_press(ui_pos(u, ev.x), ui_pos(u, ev.y), ui_extent(u, m.win_w), ui_extent(u, m.win_h), u)
    else
        ()

// Ham tus kalem ucuna gore eslenir (silgi ucu sol -> sag), sonra tekerlek ya da basma olarak yonlendirilir.
fn on_button_press{n,nb:int}(
    m: &AppModel,
    ev: XInput,
    canvas: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    inp: !InputState,
    u: &UiState
):<!wrt> CanvasCmd = let
    val now = ev.now
    val btn = input_remap_button(
        mouse_btn_of_code(ev.button),
        m.current_mouse_btn,
        input_stylus_tip(now, inp)
    )
in
    if widgets_settings_open(u) then (
        settings_modal_press(m, btn, ev, u);
        canvas_idle(now)
    ) else
        case+ wheel_or_button(btn) of
        | WheelStep() =>
            (on_wheel(m, canvas, ev.x, ev.y, wheel_direction(btn), ca, u); canvas_idle(now))
        | PlainButton() => press_routed(m, canvas, btn, ev.x, ev.y, now, ev.xtime, ca, inp, u)
end

// --- Tus birakma ---
fn release_stroke_or_drag{n,nb:int}(
    m: &AppModel,
    ev: XInput,
    raw_btn: MouseBtn,
    canvas: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> CanvasCmd = let
    val cur_btn = m.current_mouse_btn
in
    if widgets_is_dragging(u) > 0 then (
        widgets_on_mouse_up(canvas, ca, u);
        canvas_idle(ev.now)
    ) else if input_should_release_stroke(raw_btn, cur_btn) then
        @{
            act = CanvasUp(),
            x = i2f(canvas_local(m, u, ev.x)),
            y = i2f(ev.y),
            btn = mouse_btn_code(cur_btn),
            pan = pan_flag_of(cur_btn, m.space_key),
            pressure = 0.0f,
            now = ev.xtime
        }
    else
        canvas_idle(ev.now)
end

fn on_button_release{n,nb:int}(
    m: &AppModel,
    ev: XInput,
    canvas: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> CanvasCmd = let
    val raw_btn = mouse_btn_of_code(ev.button)
in
    case+ wheel_or_button(raw_btn) of
    | WheelStep() => canvas_idle(ev.now)
    | PlainButton() => let
            val cmd = release_stroke_or_drag(m, ev, raw_btn, canvas, ca, u)
            val () = m.current_mouse_btn := input_release_next_button(raw_btn, m.current_mouse_btn)
        in
            cmd
        end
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

fn motion_on_canvas(m: &AppModel, u: &UiState, ev: XInput, inp: !InputState):<> CanvasCmd = let
    val now = ev.now
    val btn = input_motion_button(ev.held, m.current_mouse_btn)
    val eff_btn = input_remap_button(btn, btn, input_stylus_tip(now, inp))
in
    if btn_is_none(btn) then
        canvas_idle(now)
    else
        @{
            act = CanvasMove(),
            x = i2f(canvas_local(m, u, ev.x)),
            y = i2f(ev.y),
            btn = mouse_btn_code(eff_btn),
            pan = pan_flag_of(btn, m.space_key),
            pressure = input_get_pressure(now, inp),
            now = ev.xtime
        }
end

fn on_motion{n,nb:int}(
    m: &AppModel,
    ev: XInput,
    canvas: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    inp: !InputState,
    u: &UiState
):<!wrt> CanvasCmd = let
    val ex = (if widgets_dock_left(u) then mirror_x(ev.x, m.win_w) else ev.x): ScreenPos
    val () = widgets_on_edge_hover(ui_pos(u, ex), ui_pos(u, ev.y), ui_extent(u, m.win_w), ev.now, u)
in
    if widgets_is_dragging(u) > 0 then (
        motion_drag_widget(m, canvas, ev.x, ev.y, ca, u);
        canvas_idle(ev.now)
    ) else if widgets_settings_open(u) then
        canvas_idle(ev.now)
    else
        motion_on_canvas(m, u, ev, inp)
end

// --- Bekleme tiki durumu ---
// Plan bir vurus (boya/silgi) komutu mu: pan degil ve orta tus degil (canvas/view_pure.dats route_down ile ayni karar).
fn is_stroke_cmd(c: CanvasCmd):<> bool = (c.pan = 0) && not(btn_is_middle(mouse_btn_of_code(c.btn)))

// Planlanan canvas komutu bekleme tiki durumuna islenir: basma vurus baslatir ya da bitirir, hareket kare bayragini kurar
// ve (vurus hareketiyse) zaman ciftini yeniler, birakma vurusu bitirir. `now` olayin okundugu saat.
fn track_hold(m: &AppModel, c: CanvasCmd, now: double):<!wrt> void =
    case+ c.act of
    | CanvasDown() =>
        (
            m.hold_on := is_stroke_cmd(c);
            m.hold_xtime := c.now;
            m.hold_clock := now;
            m.hold_moved := true
        )
    | CanvasMove() => (
            m.hold_moved := true;
            if m.hold_on && is_stroke_cmd(c) then
                (m.hold_xtime := c.now; m.hold_clock := now)
            else
                ()
        )
    | CanvasUp() => m.hold_on := false
    | CanvasIdle() => ()
    | CanvasUndo() => ()
    | CanvasRedo() => ()
    | CanvasTick() => ()

fn tracked(m: &AppModel, p: EventPlan):<!wrt> EventPlan = (track_hold(m, p.canvas, p.now); p)

// --- Olay dagitimi ---
fn dispatch_event{n,nb:int}(
    m: &AppModel,
    ev: XInput,
    canvas: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    inp: !InputState,
    u: &UiState
):<!wrt> EventPlan =
    case+ ev.kind of
    | XevConfigure() => (on_configure(m, ev.w, ev.h); plan_idle(ev))
    | XevClient() => (on_client_message(m, ev.client); plan_idle(ev))
    | XevKeyPress() => plan_of(key_press(m, ev, canvas, ca, u), FollowNone(), ev)
    | XevKeyRelease() => plan_of(canvas_idle(ev.now), on_key_release(ev.key), ev)
    | XevGeneric() => plan_of(canvas_idle(ev.now), FollowXi2(), ev)
    | XevButtonPress() => plan_of(on_button_press(m, ev, canvas, ca, inp, u), FollowNone(), ev)
    | XevButtonRelease() => plan_of(on_button_release(m, ev, canvas, ca, u), FollowNone(), ev)
    | XevMotion() => plan_of(on_motion(m, ev, canvas, ca, inp, u), FollowNone(), ev)
    | XevOther() => plan_idle(ev)
    | XevOutOfRange() => plan_of(canvas_idle(ev.now), FollowRejectInput(), ev)

implement app_on_event(m, r, canvas, ca, inp, u) =
    tracked(m, dispatch_event(m, r.body, canvas, ca, inp, u))

// Tik zamani: son hareketin X zamani + o andan beri gecen saat suresi (saat geri giderse son hareketin zamani).
fn tick_time(m: &AppModel, now: double):<> double = let
    val dt = now - m.hold_clock
in
    if dt > 0.0 then
        m.hold_xtime + dt
    else
        m.hold_xtime
end

// Bekleme esigi (SPESIFIKASYON): son vurus olayindan (Down/Move) beri en az bu kadar saat suresi (saniye) gectiyse tik
// planlanir; daha once degil (hizli hareket arasindaki bos kareler tik almaz). Esikten sonra her bos karede tik surer.
#define HOLD_TICK_AFTER 0.030

fn hold_idle_long_enough(m: &AppModel, now: double):<> bool =
    (now - m.hold_clock) >= HOLD_TICK_AFTER

implement app_tick_plan(m, now) = let
    val due = m.hold_on && not(m.hold_moved) && hold_idle_long_enough(m, now)
    val () = m.hold_moved := false
in
    if due then
        @{
            act = CanvasTick(),
            x = 0.0f,
            y = 0.0f,
            btn = 0,
            pan = 0,
            pressure = 0.0f,
            now = tick_time(m, now)
        }
    else
        canvas_idle(now)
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
        sx = sx,
        sw = i2f(DOCK_W),
        lx1 = scale_log_xf(px1, widgets_ui_scale(u)),
        ly1 = scale_log_xf(m.win_h, widgets_ui_scale(u)),
        sh = ui_extent(u, m.win_h),
        px0 = sidebar_x_of(m, u),
        px1 = px1,
        pw = widgets_dock_w(u),
        ph = m.win_h,
        win_w = m.win_w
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
        win_wf = i2f(ui_extent(u, m.win_w)),
        now = r.body,
        sleep_usec = FRAME_SLEEP_USEC,
        canvas_x = canvas_x_of(m, u),
        gear_x = sx + i2f(gear_rel_x(u)),
        ui_scale = i2f(widgets_ui_scale(u)) * 0.25f,
        ui_w = ui_extent(u, m.win_w),
        ui_h = ui_extent(u, m.win_h),
        dock = widgets_dock_plan(dock_geom(m, u, sx), u)
    }
end

implement app_continues(m) =
    case+ m.phase of
    | PhaseRunning() => true
    | PhaseQuit() => false

// --- Kare retleri ---
implement frame_reject_due(r, k) =
    case+ k of
    | RejectDabLimit() => r.canvas.dab_limit
    | RejectCanvasInput() => r.canvas_input
    | RejectSidebarPanel() => r.ui.panel_size
    | RejectSidebarWheel() => r.ui.wheel_input
    | RejectSidebarText() => r.ui.text_clip
    | RejectHistoryOverflow() => r.history_overflow

implement frame_reject_kind_at(k) =
    case+ k of
    | 0 => RejectDabLimit()
    | 1 => RejectCanvasInput()
    | 2 => RejectSidebarPanel()
    | 3 => RejectSidebarWheel()
    | 4 => RejectSidebarText()
    | k => RejectHistoryOverflow()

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

// --- Cikis ---
// Okuma hatasi ya da tavanda kesilmis dosya varken cikis onceki dosyanin uzerine yazmaz (SavePolicy).
implement app_quit_save(p) =
    case+ p of
    | SaveAllowed() => QuitWriteSession()
    | SaveSuppressedLoadFailed() => QuitReportSuppressed()
    | SaveSuppressedLoadTruncated() => QuitReportSuppressed()
