#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "sys/fs_io.sats"
staload "gl/gl_io.sats"
staload "sys/capability.sats"
staload "sys/clock_io.sats"
staload "sys/log_io.sats"
staload "window/window.sats"
#include "sys/airlock.hats"

staload "x11/event.sats"
staload "window/app_box.sats"
staload "x11/x_io.sats"
staload "window/input.sats"
staload "canvas/canvas.sats"
staload "ui/ui.sats"
staload "effect/need.sats"
staload "window/effects.sats"
staload "sys/libc.sats"

macdef ConfigureNotify = $extval(int, "ConfigureNotify")
macdef ClientMessage = $extval(int, "ClientMessage")
macdef KeyPress = $extval(int, "KeyPress")
macdef KeyRelease = $extval(int, "KeyRelease")
macdef ButtonPress = $extval(int, "ButtonPress")
macdef ButtonRelease = $extval(int, "ButtonRelease")
macdef MotionNotify = $extval(int, "MotionNotify")
macdef GenericEvent = $extval(int, "GenericEvent")
macdef XK_Escape = $extval(ulint, "XK_Escape")
macdef XK_space = $extval(ulint, "XK_space")
macdef Button1Mask = $extval(uint, "Button1Mask")
macdef Button2Mask = $extval(uint, "Button2Mask")
macdef Button3Mask = $extval(uint, "Button3Mask")
macdef QueuedAfterReading = $extval(int, "QueuedAfterReading")

fn i2f(i: int): float = g0int2float_int_float(i)

fn i2d(i: int): double = g0int2float_int_double(i)

datatype AppPhase =
      PhaseRunning
    | PhaseQuit

datatype KeyState =
      KeyUp
    | KeyDown

typedef AppState = @{
    win_w = int,
    win_h = int,
    sidebar_w = int,
    phase = AppPhase,
    space_key = KeyState,
    current_mouse_btn = MouseBtn
}

fn key_is_down(k: KeyState): bool =
    case+ k of
    | KeyDown() => true
    | KeyUp() => false

// Pan modu: orta tuş veya basılı boşluk (canvas sınırı int bayrak ister)
fn pan_flag_of(btn: MouseBtn, space: KeyState): int =
    if btn_is_middle(btn) || key_is_down(space) then
        1
    else
        0

fn held_button_of_mask(mask: uint): HeldButton =
    if g0uint_land_uint(mask, Button2Mask) != 0U then
        HeldMiddle()
    else if g0uint_land_uint(mask, Button3Mask) != 0U then
        HeldRight()
    else if g0uint_land_uint(mask, Button1Mask) != 0U then
        HeldLeft()
    else
        HeldNone()

extern fun ulint2lint(x: ulint): lint = "mac#mp_ulint_to_lint"

// --- Sinirda ayristirilan tus adlari (keysym bir kez cozulur) ---
datatype KeyName =
    | KeyEscape
    | KeySpace
    | KeyOtherName

fn key_name_of(ks: ulint): KeyName =
    if ks = XK_Escape then
        KeyEscape()
    else if ks = XK_space then
        KeySpace()
    else
        KeyOtherName()

fn sidebar_x_of(st: &AppState): int = st.win_w - st.sidebar_w

fn in_sidebar(st: &AppState, x: int, u: &UiState): bool = widgets_sidebar_shown(u) && (x >= sidebar_x_of(st))

// --- Bosluk tusu otomatik tekrari (sifir heap tahsisi disinda tek gecici olay tamponu) ---
// X basili tutulan tus icin ayni zaman damgali KeyRelease + KeyPress cifti uretir. Kuyruktaki siradaki olay
// bu ciftin Press yarisi mi? (Yalniz bakar, tuketmez.)
fn peek_is_paired_press(xio: !X_IO | app: !MpApp, ev: !XEvBuf, nev: !XEvBuf): bool = let
    val () = app_peek_event(xio | app, nev)
in
    (mp_xevent_type(nev) = KeyPress)
        && (mp_xevent_key_time(nev) = mp_xevent_key_time(ev))
        && (mp_xevent_keysym(nev) = XK_space)
end

// Tekrar ise eslenik Press kuyruktan tuketilir ve true doner (bosluk basili kalir).
fn space_autorepeat(xio: !X_IO | app: !MpApp, ev: !XEvBuf): bool =
    if not(app_has_queued(xio | app, QueuedAfterReading)) then
        false
    else let
        val nev = buf_new{KIND_XEV}(256)
        val paired = peek_is_paired_press(xio | app, ev, nev)
        val () = if paired then app_next_event(xio | app, nev) else ()
        val () = buf_free(nev)
    in
        paired
    end

// --- Durum gecisleri (cozulmus degerlerle; X tamponu okumazlar) ---
fn on_configure(st: &AppState, w: int, h: int): void = (st.win_w := w; st.win_h := h)

fn on_client_message(st: &AppState, data0: lint, wm_delete: lint): void =
    if g0int_eq(data0, wm_delete) then st.phase := PhaseQuit() else ()

fn on_key_press(st: &AppState, key: KeyName): void =
    case+ key of
    | KeyEscape() => st.phase := PhaseQuit()
    | KeySpace() => st.space_key := KeyDown()
    | KeyOtherName() => ()

fn on_key_release(xio: !X_IO | st: &AppState, app: !MpApp, ev: !XEvBuf, key: KeyName): void =
    case+ key of
    | KeySpace() => if space_autorepeat(xio | app, ev) then () else st.space_key := KeyUp()
    | KeyEscape() => ()
    | KeyOtherName() => ()

// --- Fare tekerlegi ---
fn on_wheel(st: &AppState, canvas_ptr: CanvasRef, bx: int, by: int, dy: int, ca: !CanvasArena, u: &UiState): void =
    if not(in_sidebar(st, bx, u)) then
        cv_on_wheel(canvas_ptr, bx, by, dy, ca)
    else if widgets_on_wheel(i2f(bx - sidebar_x_of(st)), i2f(by), dy, u) > 0 then
        ()
    else
        cv_on_wheel(canvas_ptr, bx, by, dy, ca)

// X tekerlegi 4/5 numarali tus olarak bildirir: tekerlek adimi ile siradan tus ayri yollardan gider.
datatype WheelOrButton =
    | WheelStep
    | PlainButton

fn wheel_or_button(btn: MouseBtn): WheelOrButton =
    case+ btn of
    | BtnWheelUp() => WheelStep()
    | BtnWheelDown() => WheelStep()
    | BtnNone() => PlainButton()
    | BtnLeft() => PlainButton()
    | BtnMiddle() => PlainButton()
    | BtnRight() => PlainButton()

// Tekerlek yonu: ~1 yukari, 1 asagi; tekerlek olmayan tus 0 (o yol on_wheel'e hic gelmez).
fn wheel_direction(btn: MouseBtn): [d:int | d >= ~1; d <= 1] int(d) =
    case+ btn of
    | BtnWheelUp() => ~1
    | BtnWheelDown() => 1
    | BtnNone() => 0
    | BtnLeft() => 0
    | BtnMiddle() => 0
    | BtnRight() => 0

// --- Tus basma ---
fn press_in_sidebar(st: &AppState, canvas_ptr: CanvasRef, btn: MouseBtn, bx: int, by: int, ca: !CanvasArena, u: &UiState): void =
    if btn_is_left(btn) then let
        (* seen: basis zaten kenar cubugu bolgesinde; "tuketildi" bayragi yonlendirmeyi degistirmez *)
        val _ = widgets_on_mouse_down(i2f(bx - sidebar_x_of(st)), i2f(by), mouse_btn_code(btn), canvas_ptr, ca, u)
    in
        ()
    end else
        ()

fn floating_toggle_clicked(st: &AppState, bx: int, by: int, now: double, u: &UiState): bool =
    if widgets_sidebar_shown(u) then
        false
    else
        widgets_try_click_floating_toggle(i2f(bx), i2f(by), i2f(st.win_w), now, u) > 0

fn press_on_canvas(
    gio: !GL_IO | st: &AppState,
    canvas_ptr: CanvasRef,
    btn: MouseBtn,
    bx: int,
    by: int,
    now: double,
    ca: !CanvasArena,
    inp: !InputState,
    u: &UiState
): void =
    if floating_toggle_clicked(st, bx, by, now, u) then
        ()
    else
        cv_on_mouse_down(
            gio | canvas_ptr,
            i2f(bx),
            i2f(by),
            mouse_btn_code(btn),
            pan_flag_of(btn, st.space_key),
            input_get_pressure(now, inp),
            now,
            ca
        )

fn press_routed(
    gio: !GL_IO | st: &AppState,
    canvas_ptr: CanvasRef,
    btn: MouseBtn,
    bx: int,
    by: int,
    now: double,
    ca: !CanvasArena,
    inp: !InputState,
    u: &UiState
): void = let
    val () = st.current_mouse_btn := btn
in
    if in_sidebar(st, bx, u) then
        press_in_sidebar(st, canvas_ptr, btn, bx, by, ca, u)
    else
        press_on_canvas(gio | st, canvas_ptr, btn, bx, by, now, ca, inp, u)
end

// Ham tus kalem ucuna gore eslenir (silgi ucu sol -> sag), sonra tekerlek ya da basma olarak yonlendirilir.
fn on_button_press(
    gio: !GL_IO | st: &AppState,
    canvas_ptr: CanvasRef,
    raw_btn: MouseBtn,
    bx: int,
    by: int,
    now: double,
    ca: !CanvasArena,
    inp: !InputState,
    u: &UiState
): void = let
    val btn = input_remap_button(raw_btn, st.current_mouse_btn, input_stylus_tip(now, inp))
in
    case+ wheel_or_button(btn) of
    | WheelStep() => on_wheel(st, canvas_ptr, bx, by, wheel_direction(btn), ca, u)
    | PlainButton() => press_routed(gio | st, canvas_ptr, btn, bx, by, now, ca, inp, u)
end

// --- Tus birakma ---
fn release_stroke_or_drag(
    gio: !GL_IO | st: &AppState,
    canvas_ptr: CanvasRef,
    raw_btn: MouseBtn,
    bx: int,
    by: int,
    ca: !CanvasArena,
    u: &UiState
): void = let
    val cur_btn = st.current_mouse_btn
in
    if widgets_is_dragging(u) > 0 then
        widgets_on_mouse_up(canvas_ptr, ca, u)
    else if input_should_release_stroke(raw_btn, cur_btn) then
        cv_on_mouse_up(
            gio | canvas_ptr,
            i2f(bx),
            i2f(by),
            mouse_btn_code(cur_btn),
            pan_flag_of(cur_btn, st.space_key),
            ca
        )
    else
        ()
end

fn on_button_release(
    gio: !GL_IO | st: &AppState,
    canvas_ptr: CanvasRef,
    raw_btn: MouseBtn,
    bx: int,
    by: int,
    ca: !CanvasArena,
    u: &UiState
): void =
    case+ wheel_or_button(raw_btn) of
    | WheelStep() => ()
    | PlainButton() => let
            val () = release_stroke_or_drag(gio | st, canvas_ptr, raw_btn, bx, by, ca, u)
        in
            st.current_mouse_btn := input_release_next_button(raw_btn, st.current_mouse_btn)
        end

// --- Fare hareketi ---
fn motion_drag_widget(st: &AppState, canvas_ptr: CanvasRef, mx: int, my: int, ca: !CanvasArena, u: &UiState): void = let
    (* seen: surukleme suruyor; "tuketildi" bayragi hareketin hedefini degistirmez *)
    val _ = widgets_on_mouse_move(i2f(mx - sidebar_x_of(st)), i2f(my), canvas_ptr, ca, u)
in
    ()
end

fn motion_on_canvas(
    gio: !GL_IO | st: &AppState,
    canvas_ptr: CanvasRef,
    held: HeldButton,
    mx: int,
    my: int,
    now: double,
    ca: !CanvasArena,
    inp: !InputState
): void = let
    val btn = input_motion_button(held, st.current_mouse_btn)
    val eff_btn = input_remap_button(btn, btn, input_stylus_tip(now, inp))
in
    if btn_is_none(btn) then
        ()
    else
        cv_on_mouse_move(
            gio | canvas_ptr,
            i2f(mx),
            i2f(my),
            mouse_btn_code(eff_btn),
            pan_flag_of(btn, st.space_key),
            input_get_pressure(now, inp),
            now,
            ca
        )
end

fn on_motion(
    gio: !GL_IO | st: &AppState,
    canvas_ptr: CanvasRef,
    held: HeldButton,
    mx: int,
    my: int,
    now: double,
    ca: !CanvasArena,
    inp: !InputState,
    u: &UiState
): void = let
    val () = widgets_on_edge_hover(i2f(mx), i2f(my), i2f(st.win_w), now, u)
in
    if widgets_is_dragging(u) > 0 then
        motion_drag_widget(st, canvas_ptr, mx, my, ca, u)
    else
        motion_on_canvas(gio | st, canvas_ptr, held, mx, my, now, ca, inp)
end

// --- Cizim ---
// Kenar cubugu acikken tuval kalan genislige cizilir; pencere cubuktan darsa en az 1 piksel (yerlesim politikasi).
fn canvas_width_beside_sidebar(st: &AppState): int =
    if st.win_w > st.sidebar_w then
        st.win_w - st.sidebar_w
    else
        1

fn setup_screen_projection(gio: !GL_IO | st: &AppState): void = let
    val () = glViewport(gio | 0, 0, st.win_w, st.win_h)
    val () = glMatrixMode(gio | GL_PROJECTION)
    val () = glLoadIdentity(gio | )
    val () = glOrtho(gio | 0.0, i2d(st.win_w), i2d(st.win_h), 0.0, ~1.0, 1.0)
    val () = glMatrixMode(gio | GL_MODELVIEW)
in
    glLoadIdentity(gio | )
end

// Kenar cubugu acik: tuval + cubuk.
fn render_with_sidebar(gio: !GL_IO | st: &AppState, canvas_ptr: CanvasRef, ca: !CanvasArena, u: &UiState): void = let
    val () = cv_render(gio | canvas_ptr, canvas_width_beside_sidebar(st), st.win_h, ca)
    val () = setup_screen_projection(gio | st)
in
    widgets_render(gio | i2f(sidebar_x_of(st)), 0.0f, i2f(st.sidebar_w), st.win_h, u)
end

// Kenar cubugu gizli: tam genislik tuval + yuzen acma dugmesi.
fn render_without_sidebar(gio: !GL_IO | st: &AppState, canvas_ptr: CanvasRef, cur_time: double, ca: !CanvasArena, u: &UiState): void = let
    val () = cv_render(gio | canvas_ptr, st.win_w, st.win_h, ca)
    val () = setup_screen_projection(gio | st)
in
    widgets_render_floating_toggle(gio | i2f(st.win_w), cur_time, u)
end

fn render_frame(
    gio: !GL_IO, clk: !CLOCK_IO | st: &AppState,
    app: !MpApp,
    canvas_ptr: CanvasRef,
    ca: !CanvasArena,
    u: &UiState
): void = let
    val cur_time = get_time_seconds(clk | )
    val () =
        if widgets_sidebar_shown(u) then
            render_with_sidebar(gio | st, canvas_ptr, ca, u)
        else
            render_without_sidebar(gio | st, canvas_ptr, cur_time, ca, u)
in
    app_swap(gio | app)
end

// --- Olay cozme ve dagitim ---
// X olay turu sinirda BIR kez tipli ture cozulur; dagitim kapsamli case+ ile yapilir.
datatype XevKind =
    | XevConfigure
    | XevClient
    | XevKeyPress
    | XevKeyRelease
    | XevGeneric
    | XevButtonPress
    | XevButtonRelease
    | XevMotion
    | XevOther

fn xev_kind_of(t: int): XevKind =
    if t = ConfigureNotify then
        XevConfigure()
    else if t = ClientMessage then
        XevClient()
    else if t = KeyPress then
        XevKeyPress()
    else if t = KeyRelease then
        XevKeyRelease()
    else if t = GenericEvent then
        XevGeneric()
    else if t = ButtonPress then
        XevButtonPress()
    else if t = ButtonRelease then
        XevButtonRelease()
    else if t = MotionNotify then
        XevMotion()
    else
        XevOther()

// Her kol olay alanlarini tamponda okuyup (sinir) cozulmus degerlerle durum gecisini cagirir.
fn dispatch_xev(
    gio: !GL_IO, clk: !CLOCK_IO, xio: !X_IO, logio: !LOG_IO | k: XevKind,
    st: &AppState,
    app: !MpApp,
    ev: !XEvBuf,
    canvas_ptr: CanvasRef,
    ca: !CanvasArena,
    inp: !InputState,
    u: &UiState
): void =
    case+ k of
    | XevConfigure() => on_configure(st, mp_xevent_config_w(ev), mp_xevent_config_h(ev))
    | XevClient() => on_client_message(st, mp_xevent_client_data0(ev), ulint2lint(app_wm_delete(app)))
    | XevKeyPress() => on_key_press(st, key_name_of(mp_xevent_keysym(ev)))
    | XevKeyRelease() => on_key_release(xio | st, app, ev, key_name_of(mp_xevent_keysym(ev)))
    | XevGeneric() => let
            (* seen: XI2 disi ya da verisiz cerez yok sayilir; islenen cerez input durumunu xi2 icinde gunceller *)
            val _ = app_process_raw(xio, logio | app, ev, get_time_seconds(clk | ), inp)
        in
            ()
        end
    | XevButtonPress() =>
        on_button_press(
            gio | st,
            canvas_ptr,
            mouse_btn_of_code(mp_xevent_btn_button(ev)),
            mp_xevent_btn_x(ev),
            mp_xevent_btn_y(ev),
            get_time_seconds(clk | ),
            ca,
            inp,
            u
        )
    | XevButtonRelease() =>
        on_button_release(
            gio | st,
            canvas_ptr,
            mouse_btn_of_code(mp_xevent_btn_button(ev)),
            mp_xevent_btn_x(ev),
            mp_xevent_btn_y(ev),
            ca,
            u
        )
    | XevMotion() =>
        on_motion(
            gio | st,
            canvas_ptr,
            held_button_of_mask(mp_xevent_motion_state(ev)),
            mp_xevent_motion_x(ev),
            mp_xevent_motion_y(ev),
            get_time_seconds(clk | ),
            ca,
            inp,
            u
        )
    | XevOther() => ()

// X'te o ana kadar bekleyen olaylar kadar yineleme: olcu n - i, yakitsiz.
// Bu sirada gelen yeni olaylar sonraki kareye kalir.
fun drain_pending{n:nat}{i:nat | i <= n} .<n-i>. (
    gio: !GL_IO, clk: !CLOCK_IO, xio: !X_IO, logio: !LOG_IO | i: int(i),
    n: int(n),
    st: &AppState,
    app: !MpApp,
    ev: !XEvBuf,
    canvas_ptr: CanvasRef,
    ca: !CanvasArena,
    inp: !InputState,
    u: &UiState
): void =
    if i < n then let
        val () = app_next_event(xio | app, ev)
        val () = dispatch_xev(gio, clk, xio, logio | xev_kind_of(mp_xevent_type(ev)), st, app, ev, canvas_ptr, ca, inp, u)
    in
        drain_pending(gio, clk, xio, logio | i + 1, n, st, app, ev, canvas_ptr, ca, inp, u)
    end else
        ()

// Bekleyen olay sayisi dis veridir (app_pending ayristirir). Negatif sayi reddedilir ve loglanir; bu karede
// olay bosaltilmaz (fallback=skip_drain), cizim ve sonraki kare normal surer.
fn drain_frame_events(
    gio: !GL_IO, clk: !CLOCK_IO, xio: !X_IO, logio: !LOG_IO | st: &AppState,
    app: !MpApp,
    ev: !XEvBuf,
    canvas_ptr: CanvasRef,
    ca: !CanvasArena,
    inp: !InputState,
    u: &UiState
): void = let
    val @(ok, pending) = app_pending(xio | app)
in
    if ok then
        drain_pending(gio, clk, xio, logio | 0, pending, st, app, ev, canvas_ptr, ca, inp, u)
    else
        log_error(
            logio | "{\"level\":\"warn\",\"event\":\"x_pending\",\"status\":\"rejected\",\"reason\":\"negative_count\",\"fallback\":\"skip_drain\"}"
        )
end

// Bir karenin sonucu deger olarak doner (Idris'teki `Either`/sonuc mantigi): dongu degisken bayrak
// okumaz, karar sonuc degerinden verilir.
datatype FrameOutcome =
      FrameContinue
    | FrameQuit

fn frame_outcome(p: AppPhase): FrameOutcome =
    case+ p of
    | PhaseRunning() => FrameContinue()
    | PhaseQuit() => FrameQuit()

// Tek kare: olaylari bosalt, ciz, kare hizini sabitle. Sonlanan (total) adim.
fn step_frame(
    gio: !GL_IO, clk: !CLOCK_IO, xio: !X_IO, logio: !LOG_IO | st: &AppState,
    app: !MpApp,
    ev: !XEvBuf,
    canvas_ptr: CanvasRef,
    ca: !CanvasArena,
    inp: !InputState,
    u: &UiState
): FrameOutcome = let
    val () = drain_frame_events(gio, clk, xio, logio | st, app, ev, canvas_ptr, ca, inp, u)
    val () = render_frame(gio, clk | st, app, canvas_ptr, ca, u)
    val () = sleep_usec(clk | 10000u)
in
    frame_outcome(st.phase)
end

// Bilincli sonlanmama (Idris `partial`/codata karsiligi): uygulama kullanici kapatana kadar calisir, bu yuzden
// ne metrik ne yakit vardir; tek izinli sonsuz dongu. Efekt `!all` olarak acikca yazilidir (ntm dahil).
// Her yineleme step_frame'in (sonlanan) tamamlanmasiyla ilerler; karar FrameOutcome degerindendir.
fun event_loop(
    gio: !GL_IO, clk: !CLOCK_IO, xio: !X_IO, logio: !LOG_IO | st: &AppState,
    app: !MpApp,
    ev: !XEvBuf,
    canvas_ptr: CanvasRef,
    ca: !CanvasArena,
    inp: !InputState,
    u: &UiState
):<!all> void =
    case+ step_frame(gio, clk, xio, logio | st, app, ev, canvas_ptr, ca, inp, u) of
    | FrameContinue() => event_loop(gio, clk, xio, logio | st, app, ev, canvas_ptr, ca, inp, u)
    | FrameQuit() => ()

// Pencere durumunun baslangic degeri; durum run_session yiginda (var) yasar, tahsis yoktur.
fn app_state_init(): AppState = @{
    win_w = 1000,
    win_h = 600,
    sidebar_w = 250,
    phase = PhaseRunning(),
    space_key = KeyUp(),
    current_mouse_btn = BtnNone()
}

// Cikista kaydetme karari: yuklemeden gelen SavePolicy. Bastirilan kayit oturumu bicimlemez ve dosyaya dokunmaz;
// neden tek satir olarak kaydedilir (effects.dats report_save_suppressed).
fn save_session(fsio: !FS_IO, logio: !LOG_IO | policy: SavePolicy, u: &UiState): void =
    case+ policy of
    | SaveAllowed() => session_save_answer(perform(fsio, logio | session_save_need(u)))
    | SaveSuppressedLoadFailed() => report_save_suppressed(logio | policy)
    | SaveSuppressedLoadTruncated() => report_save_suppressed(logio | policy)

// Oturum geri yukle -> olay dongusu -> oturum kaydet. Cekirdek (ui) istegi bildirir, kabuk perform ile yerine
// getirir (G22); kanitlar cagirandan odunc gelir. Yukleme sonucunun kaydetmeye etkisi tipli bir degerdir
// (SavePolicy): okuma hatasi ya da tavanda kesilmis dosya varken cikis onceki dosyanin uzerine yazmaz.
fn run_session(
    gio: !GL_IO, clk: !CLOCK_IO, xio: !X_IO, fsio: !FS_IO, logio: !LOG_IO | app: !MpApp,
    ev: !XEvBuf,
    canvas_ptr: CanvasRef,
    ca: !CanvasArena,
    inp: !InputState,
    u: &UiState
): void = let
    var p_st: AppState = app_state_init()
    val @(policy, rejects) = session_load_answer(perform(fsio, logio | session_load_need()), canvas_ptr, ca, u)
    val () = answer_logged(perform(fsio, logio | NeedLogRejects(rejects)))
    val () = event_loop(gio, clk, xio, logio | p_st, app, ev, canvas_ptr, ca, inp, u)
in
    save_session(fsio, logio | policy, u)
end

fn run_app(
    gio: GL_IO, xio: X_IO, logio: !LOG_IO, clk: !CLOCK_IO, fsio: !FS_IO | app: MpApp,
    canvas_ptr: CanvasRef,
    ca: !CanvasArena,
    u: &UiState
): [r:nat | r <= 1] int(r) = let
    val xev_buf = buf_new{KIND_XEV}(256)
    val inp = input_state_new()
    val () = run_session(gio, clk, xio, fsio, logio | app, xev_buf, canvas_ptr, ca, inp, u)
    val () = input_state_free(inp)
    val () = buf_free(xev_buf)
    val () = app_destroy(gio, xio | app)
in
    0
end

// Ortam kanitlari (LOG/CLOCK/FS) kabuktan odunc gelir: env_open/env_close ve arenalarin serbest birakilmasi
// app/ui.dats'tadir (G25: canli blok raporu tum sahipler birakildiktan sonra yazilir).
implement window_create_and_run(logio, clk, fsio | canvas_ptr, ca, u) = let
    val (pfo | opt) = app_create(logio | 1000, 600, "MinePaint")
in
    case+ opt of
    | ~None_vt() => let
            prval None_v() = pfo
        in
            1
        end
    | ~Some_vt(app) => let
            prval Some_v(@(gio, xio)) = pfo
        in
            run_app(gio, xio, logio, clk, fsio | app, canvas_ptr, ca, u)
        end
end
