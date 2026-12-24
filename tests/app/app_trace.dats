// tests/app/app_trace.dats
// modul: window
// Olay dongusunun saf adiminin basliksiz (X/GL'siz) testi: ATS tarafi (tests/app/run.sh derler; senaryo
// tests/app/app_main.c'dedir). Gercek saf adim (src/window/step_pure.dats), girdi durumu (src/window/input.dats),
// XI2 saf kararlari (src/win_x11/xi2_pure.dats) ve arayuzun saf birimleri baglanir; yorumlayici (window/events.dats),
// pencere, XI2 kabugu, canvas ve GL BAGLANMAZ. Senaryo cozulmus olaylari (WinInput) ve yanitlari tamsayi kodlariyla
// verir; buradaki sarmalayicilar saf adimi cagirir ve donen plani C yazicilarina (apptrace_*) duz sayilar olarak
// iletir. Kodlar app_main.c'deki tablolarla aynidir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
#include "sys/bounded_int.hats"
staload "effect/need.sats"
staload "sys/nzfloat.sats"
staload "sys/time_units.sats"
staload "window/input.sats"
staload "canvas/canvas_id.sats"
staload "canvas/canvas.sats"
staload "ui/ui.sats"
staload "ui/palette.sats"
staload "ui/sidebar_state.sats"
staload "ui/session.sats"
staload "ui/state.sats"
staload "ui/slider_id.sats"
staload "sys/narrow.sats"
#include "sys/narrow.hats"
staload "brushes/brush_group.sats"
staload "sys/buf.sats"
staload "win/win_event_pure.sats"
staload "window/step_pure.sats"
staload "win_x11/xi2_pure.sats"

vtypedef AppT = @{
    model = AppModel,
    ui = UiState,
    inp = InputState
}

datavtype AppBox =
    APPBOX of (AppT)

// --- C yazicilari (tests/app/app_main.c) ---
extern fun apptrace_plan(
    act: int,
    x: float,
    y: float,
    gesture: int,
    pressure: float,
    now: double,
    follow: int
): void = "ext#apptrace_plan"
extern fun apptrace_model(
    win_w: int,
    win_h: int,
    quit: int,
    space: int,
    cur_btn: int
): void = "ext#apptrace_model"
extern fun apptrace_peek(consume: int): void = "ext#apptrace_peek"
extern fun apptrace_drain(count: int, rejected: int): void = "ext#apptrace_drain"
extern fun apptrace_frame(
    sidebar: int,
    canvas_w: int,
    canvas_h: int,
    win_w: int,
    win_h: int,
    ortho_w: double,
    ortho_h: double,
    sidebar_x: float,
    sidebar_w: float,
    win_wf: float,
    now: double,
    sleep_usec: uint,
    continues: int
): void = "ext#apptrace_frame"
extern fun apptrace_quit(write: int): void = "ext#apptrace_quit"
extern fun apptrace_log(line: string): void = "ext#apptrace_log"

// --- Kodlar ---
fn kind_of(k: int): WinEvKind =
    if k = 0 then
        WevConfigure()
    else if k = 1 then
        WevClient()
    else if k = 2 then
        WevKeyPress()
    else if k = 3 then
        WevKeyRelease()
    else if k = 4 then
        WevPen()
    else if k = 5 then
        WevButtonPress()
    else if k = 6 then
        WevButtonRelease()
    else if k = 7 then
        WevMotion()
    else if k = 9 then
        WevFocusOut()
    else if k = 10 then
        WevExpose()
    else
        WevOther()

fn kind_is_configure(k: WinEvKind): bool =
    case+ k of
    | WevConfigure() => true
    | WevClient() => false
    | WevKeyPress() => false
    | WevKeyRelease() => false
    | WevPen() => false
    | WevButtonPress() => false
    | WevButtonRelease() => false
    | WevMotion() => false
    | WevOther() => false
    | WevOutOfRange() => false
    | WevFocusOut() => false
    | WevExpose() => false

fn held_of(h: int): HeldButton =
    if h = 1 then
        HeldLeft()
    else if h = 2 then
        HeldMiddle()
    else if h = 3 then
        HeldRight()
    else
        HeldNone()

fn key_of(k: int): KeyName =
    if k = 0 then
        KeyEscape()
    else if k = 1 then
        KeySpace()
    else if k = 3 then
        KeyUndo()
    else if k = 4 then
        KeyRedo()
    else
        KeyOtherName()

fn client_of(c: int): ClientMsg =
    if c = 0 then
        ClientClose()
    else if c = 2 then
        ClientSave()
    else
        ClientOtherMsg()

fn act_code{p:bool}(a: CanvasAct(p)): int =
    case+ a of
    | CanvasIdle() => 0
    | CanvasDown() => 1
    | CanvasMove() => 2
    | CanvasUp() => 3
    | CanvasUndo() => 4
    | CanvasRedo() => 5
    | CanvasTick() => 6

fn gesture_code{g:int}(g: Gesture(g)): int =
    case+ g of
    | GestureNone() => 0
    | GesturePan() => 1
    | GesturePaint() => 2
    | GestureErase() => 3

fn follow_code(f: Follow): int =
    case+ f of
    | FollowNone() => 0
    | FollowPen() => 1
    | FollowPeekSpace() => 2
    | FollowRejectInput() => 3
    | FollowExpose() => 4

fn bool_code(b: bool): int = if b then 1 else 0

// Kabugun perform_follow'u gibi: aralik disi olay (FollowRejectInput) tek log satiri yazar (window/events.dats).
fn trace_follow_log(f: Follow): void =
    case+ f of
    | FollowNone() => ()
    | FollowPen() => ()
    | FollowPeekSpace() => ()
    | FollowExpose() => ()
    | FollowRejectInput() => apptrace_log(event_reject_line())

fn quit_code(p: AppPhase): int =
    case+ p of
    | PhaseRunning() => 0
    | PhaseQuit() => 1

fn space_code(k: KeyState): int =
    case+ k of
    | KeyUp() => 0
    | KeyDown() => 1

fn trace_model(m: &AppModel): void =
    apptrace_model(
        m.win_w,
        m.win_h,
        quit_code(m.phase),
        space_code(m.space_key),
        mouse_btn_code(m.held.btn)
    )

// --- Kutu ---
extern fun apptest_new(): AppBox = "ext#apptest_new"

implement apptest_new() =
    APPBOX(@{model = app_model_init(), ui = ui_state_new(), inp = input_state_new()})

extern fun apptest_free(b: AppBox): void = "ext#apptest_free"

implement apptest_free(b) = let
    val+ ~APPBOX(t) = b
    val () = input_state_free(t.inp)
in
    ui_state_free(t.ui)
end

extern fun apptest_model(b: !AppBox): void = "ext#apptest_model"

implement apptest_model(b) = let
    val+ @APPBOX(t) = b
    val () = trace_model(t.model)
    prval () = fold@(b)
in
    ()
end

// --- Olay ---
extern fun apptest_event{n,nb:int}(
    b: !AppBox,
    kind: int,
    x: int,
    y: int,
    button: int,
    held: int,
    key: int,
    key_time: ulint,
    client: int,
    now: double,
    xms: ulint,
    cr: CanvasIn(n),
    ca: !CanvasArena(n, nb)
): void = "ext#apptest_event"

// Senaryonun x/y'si kabugun decode_xevent'i gibi aralik tiplerine ayristirilir: ConfigureNotify'da boyut (w/h),
// digerlerinde konum. Aralik disi deger olayi WevOutOfRange yapar (kabuktaki ile ayni yol).
implement apptest_event(b, kind, x, y, button, held, key, key_time, client, now, xms, cr, ca) = let
    val+ @APPBOX(t) = b
    val k0 = kind_of(kind)
    val @(okx, px) = screen_pos_try(x)
    val @(oky, py) = screen_pos_try(y)
    val @(okw, sw) = screen_extent_try(x)
    val @(okh, sh) = screen_extent_try(y)
    val is_cfg = kind_is_configure(k0)
    val ok = if is_cfg then okw && okh else okx && oky
    val ev = @{
        kind = (if ok then k0 else WevOutOfRange()): WinEvKind,
        x = (if is_cfg then 0 else px): ScreenPos,
        y = (if is_cfg then 0 else py): ScreenPos,
        w = (if is_cfg then sw else 0): ScreenExtent,
        h = (if is_cfg then sh else 0): ScreenExtent,
        button = mouse_btn_of_code(button),
        held = held_of(held),
        key = key_of(key),
        key_time = key_time,
        ch = 0,
        client = client_of(client),
        now = @{clk = now},
        etime = @{esec = dlit_div(
            g0int2float_lint_double(g0uint2int_uint_lint(g0uint2uint_ulint_uint(xms))),
            FL_1000()
        )}
    }: WinInput
    val p = app_on_event(t.model, @{kind = 4, body = ev}, cr, ca, t.inp, t.ui)
    val c = p.canvas
    val () = apptrace_plan(
        act_code(c.act),
        c.x,
        c.y,
        gesture_code(c.gesture),
        nzf_val(c.pressure),
        c.now.esec,
        follow_code(p.follow)
    )
    val () = trace_follow_log(p.follow)
    val () = trace_model(t.model)
    prval () = fold@(b)
in
    ()
end

extern fun apptest_peek(
    b: !AppBox,
    release_time: ulint,
    present: int,
    is_press: int,
    key: int,
    key_time: ulint
): void = "ext#apptest_peek"

implement apptest_peek(b, release_time, present, is_press, key, key_time) = let
    val+ @APPBOX(t) = b
    val info = @{
        present = present > 0,
        is_press = is_press > 0,
        key = key_of(key),
        key_time = key_time
    }: PeekInfo
    val o = app_on_peek(t.model, release_time, @{kind = 5, body = info})
    val () =
        case+ o of
        | PeekConsume() => apptrace_peek(1)
        | PeekKeep() => apptrace_peek(0)
    val () = trace_model(t.model)
    prval () = fold@(b)
in
    ()
end

// HiDPI olcegi: taze kutuda (pencere 1000x600, dock sagda) arayuz olcegi q iken kare plani; degerler C'ye duz sayi
// olarak verilir (tests/app/app_main.c scale_checks denetler, iz ciktisina yazilmaz).
extern fun appscale_frame(
    canvas_w: int,
    canvas_x: int,
    sidebar_x: float,
    sidebar_w: float,
    win_wf: float,
    gear_x: float,
    ui_scale: float,
    ui_w: int,
    ui_h: int
): void = "ext#appscale_frame"

extern fun apptest_scale_frame{q:int}(q: int(q)): void = "ext#apptest_scale_frame"

implement apptest_scale_frame(q) =
    if (q >= 4) * (q <= 12) then let
        val b = apptest_new()
        val+ @APPBOX(t) = b
        val () = widgets_set_ui_scale(t.ui, q)
        val f = app_frame_plan(t.model, @{kind = 6, body = @{clk = 1.0}}, t.ui)
        val () = appscale_frame(f.canvas_w, f.canvas_x, f.dock.g.log.sx, f.dock.g.log.sw, f.win_wf, f.gear_x, f.ui_scale, f.ui_w, f.ui_h)
        prval () = fold@(b)
    in
        apptest_free(b)
    end else
        ()

// --- Dock onbellegi karari (iz ciktisina yazilmaz; app_main.c dock_checks) ---
// Kare plani: 0 DockDirect, 1 DockCreate / DockRebuild, 2 DockReuse, 3 kenar cubugu kapali (dock cizilmez). Yeniden kurulumda GL
// kabugunun (ui/render.dats widgets_render_dock) saf yarisi taklit edilir: widgets_render'in yerlesim oturtmasi
// (panel_layout_try) ve anahtarin kaydi (widgets_dock_mark; kopyayi gecerli isaretler).
extern fun apptest_dock(b: !AppBox, now: double): int = "ext#apptest_dock"

implement apptest_dock(b, now) = let
    val+ @APPBOX(t) = b
    val f = app_frame_plan(t.model, @{kind = 6, body = @{clk = now}}, t.ui)
    val shown = (
        case+ f.mode of
        | RenderWithSidebar() => true
        | RenderFloatingToggle() => false
    ): bool
    val code = (
        case+ f.dock.cache of
        | DockDirect() => 0
        | DockCreate() => 1
        | DockRebuild() => 1
        | DockReuse() => 2
    ): int
    val () =
        if shown && code = 1 then let
            val _fit = panel_layout_try(f.dock.g.log.sh, t.ui)
        in
            widgets_dock_mark(f.dock.g, t.ui)
        end
    val () = app_presented(t.model, t.ui)
    prval () = fold@(b)
in
    if shown then code else 3
end

// Dogrudan durum degisiklikleri (olay yolu olmayanlar): olcek q ve palet girdisi 0 (kirmizi kanal).
extern fun apptest_dock_scale{q:int}(b: !AppBox, q: int(q)): void = "ext#apptest_dock_scale"

implement apptest_dock_scale(b, q) = let
    val+ @APPBOX(t) = b
    val () = if (q >= 4) * (q <= 12) then widgets_set_ui_scale(t.ui, q)
    prval () = fold@(b)
in
    ()
end

extern fun apptest_dock_pal(b: !AppBox, v: float): void = "ext#apptest_dock_pal"

implement apptest_dock_pal(b, v) = let
    val+ @APPBOX(t) = b
    val () = pal_set(0, 0, v, t.ui)
    prval () = fold@(b)
in
    ()
end

// Girdi durumuna XI2 kabugunun yazacagi basinci yazar (kalem ya da silgi ucu).
extern fun apptest_tool(b: !AppBox, eraser: int, p: float, now: double): void = "ext#apptest_tool"

implement apptest_tool(b, eraser, p, now) = let
    val+ @APPBOX(t) = b
    val () =
        if eraser > 0 then
            input_set_eraser_pressure(p, @{clk = now}, t.inp)
        else
            input_set_stylus_pressure(p, @{clk = now}, t.inp)
    prval () = fold@(b)
in
    ()
end

// --- Kare ---
extern fun apptest_pending(raw: int): void = "ext#apptest_pending"

implement apptest_pending(raw) = let
    val d = app_drain_plan(@{kind = 3, body = nat_try(raw)})
    val rejected = (
        case+ d.verdict of
        | PendingAccepted() => 0
        | PendingRejected() => 1
    ): int
in
    apptrace_drain(d.count, rejected)
end

extern fun apptest_frame(b: !AppBox, now: double): void = "ext#apptest_frame"

implement apptest_frame(b, now) = let
    val+ @APPBOX(t) = b
    val f = app_frame_plan(t.model, @{kind = 6, body = @{clk = now}}, t.ui)
    val sidebar = (
        case+ f.mode of
        | RenderWithSidebar() => 1
        | RenderFloatingToggle() => 0
    ): int
    val () = apptrace_frame(
        sidebar,
        f.canvas_w,
        f.canvas_h,
        f.win_w,
        f.win_h,
        f.ortho_w,
        f.ortho_h,
        f.dock.g.log.sx,
        f.dock.g.log.sw,
        f.win_wf,
        f.now.clk,
        f.sleep_usec,
        bool_code(app_continues(t.model))
    )
    prval () = fold@(b)
in
    ()
end

// Yuzeyin omru: donus modelin devam edip etmedigi (gone: 0 yasiyor, 1 gitti).
extern fun apptest_surface(b: !AppBox, gone: int): int = "ext#apptest_surface"

implement apptest_surface(b, gone) = let
    val+ @APPBOX(t) = b
    val s = (if gone > 0 then SurfaceGone() else SurfaceLives()): SurfaceLife
    val () = app_surface(t.model, s)
    val k = bool_code(app_continues(t.model))
    prval () = fold@(b)
in
    k
end

// Bekleyen kayit istegi okunur ve duser: 1 yaz, 0 yok.
extern fun apptest_save(b: !AppBox): int = "ext#apptest_save"

implement apptest_save(b) = let
    val+ @APPBOX(t) = b
    val k = (case+ app_take_save(t.model) of SaveNow() => 1 | SaveIdle() => 0): int
    prval () = fold@(b)
in
    k
end

// Bekleme tiki: kare basinda saat ornegi `now` ile app_tick_plan (kabuk perform_canvas ile yerine getirir).
extern fun apptest_tick(b: !AppBox, now: double): void = "ext#apptest_tick"

implement apptest_tick(b, now) = let
    val+ @APPBOX(t) = b
    val c = app_tick_plan(t.model, @{clk = now})
    val () = apptrace_plan(act_code(c.act), c.x, c.y, gesture_code(c.gesture), nzf_val(c.pressure), c.now.esec, 0)
    prval () = fold@(b)
in
    ()
end

// --- Cikis kaydi ve canvas retleri ---
fn policy_of(p: int): SavePolicy =
    if p = 0 then
        SaveAllowed()
    else if p = 1 then
        SaveSuppressedLoadFailed()
    else
        SaveSuppressedLoadTruncated()

extern fun apptest_quit_save(policy: int): void = "ext#apptest_quit_save"

implement apptest_quit_save(policy) =
    case+ app_quit_save(policy_of(policy)) of
    | QuitWriteSession() => apptrace_quit(1)
    | QuitReportSuppressed() => apptrace_quit(0)

fn log_if_due(r: FrameRejects, k: RejectKind): void =
    if frame_reject_due(r, k) then
        apptrace_log(frame_reject_line(k))
    else
        ()

// Bit maskesi: 1 dab_limit, 4 canvas_input, 8 sidebar_panel, 16 sidebar_wheel, 32 sidebar_text (bit 2 kullanilmaz:
// eski katman havuzu reti kaldirildi).
// Bit b (b = 2^i) kurulu <=> m mod 2b >= b.
fn bit{b:pos | b <= 1024}(m: int, b: int(b)): bool = let
    val @(ok, k) = nat_try(m)
in
    ok && ((k mod (2 * b)) >= b)
end

extern fun apptest_rejects(mask: int): void = "ext#apptest_rejects"

implement apptest_rejects(mask) = let
    val r = @{
        canvas = @{dab_limit = bit(mask, 1)},
        canvas_input = bit(mask, 4),
        history_overflow = false,
        canvas_memory = false,
        surface_memory = false,
        ui = @{panel_size = bit(mask, 8), wheel_input = bit(mask, 16), text_clip = bit(mask, 32)}
    }: FrameRejects
    val () = log_if_due(r, RejectDabLimit())
    val () = log_if_due(r, RejectCanvasInput())
    val () = log_if_due(r, RejectSidebarPanel())
    val () = log_if_due(r, RejectSidebarWheel())
in
    log_if_due(r, RejectSidebarText())
end

// --- XI2 saf kararlari: yuva durum makinesi ve basinc ---
fn slot_of(s: int): DevSlot =
    if s = 0 then
        DevUnknown()
    else if s = 1 then
        DevIgnored()
    else if s = 2 then
        DevMouse()
    else if s = 3 then
        DevStylus()
    else
        DevEraser()

fn slot_code(s: DevSlot): int =
    case+ s of
    | DevUnknown() => 0
    | DevIgnored() => 1
    | DevMouse() => 2
    | DevStylus() => 3
    | DevEraser() => 4

extern fun apptest_slot_route(s: int): int = "ext#apptest_slot_route"

implement apptest_slot_route(s) =
    case+ slot_route(slot_of(s)) of
    | RouteRescan() => 0
    | RouteStylus() => 1
    | RouteEraser() => 2
    | RouteDrop() => 3

extern fun apptest_rescan_unknown(s: int): int = "ext#apptest_rescan_unknown"

implement apptest_rescan_unknown(s) =
    case+ rescan_verdict(slot_of(s)) of
    | RescanStillUnknown() => 1
    | RescanFound() => 0

extern fun apptest_slot_after_clear(s: int, fresh: int): int = "ext#apptest_slot_after_clear"

implement apptest_slot_after_clear(s, fresh) =
    slot_code(slot_after_clear(
        slot_of(s),
        (
            if fresh > 0 then
                ScanFresh()
            else
                ScanKeepIgnored()
        ): ScanCause
    ))

extern fun apptest_slot_with_pressure(s: int): int = "ext#apptest_slot_with_pressure"

implement apptest_slot_with_pressure(s) = slot_code(slot_with_pressure(slot_of(s)))

extern fun apptest_pressure(
    evtype: int,
    raw_val: double,
    min_v: double,
    max_v: double
): float = "ext#apptest_pressure"

implement apptest_pressure(evtype, raw_val, min_v, max_v) =
    pressure_for_event(
        xi2_ev_kind_of(evtype),
        pressure_normalize(raw_val, min_v, axis_max_of(min_v, max_v))
    )

// Bosaltma adimi (S10): app_drain_next(i, k, peek sonucu); aralik disi girdi -1 (C surucusu yalniz gecerli girdi verir).
extern fun apptest_drain_next{i,k:int}(i: int(i), k: int(k), consume: int): int = "ext#apptest_drain_next"

implement apptest_drain_next(i, k, consume) =
    if (i >= 0) * (i < k) * (k <= MAX_EVENTS_PER_FRAME) then
        (if consume > 0 then app_drain_next(i, k, PeekConsume()) else app_drain_next(i, k, PeekKeep()))
    else
        ~1
// --- Oturum gidis-donusu (F1, F4, F11; ui/session.dats + ui/sidebar_state.dats session_load_finish) ---
// Kutunun arayuz durumu oturum satirlarina bicimlenir (her satir apptrace_session_line ile ize yazilir) ve AYNI
// satir tampondan taze bir arayuz durumuna okunur; okuma LoadComplete ile biter (kaydedici canvas firca uygulamasini
// ve kaydirici yazma/okumalarini ize yazar). Sonra iki durumun oturum alanlari karsilastirilir (kayan `=`; NaN yok).
extern fun apptrace_session_line(i: int, line: !SessionLine): void = "ext#apptrace_session_line"
extern fun apptrace_ui_state(
    view: int,
    sel_grp: int,
    sel_found: int,
    sel_at: int,
    scroll: int,
    r: float,
    g: float,
    b: float
): void = "ext#apptrace_ui_state"
extern fun apptrace_ui_slider(k: int, v: float): void = "ext#apptrace_ui_slider"
extern fun apptrace_load_done(rejects: int, brush_not_in_group: int, same: int): void = "ext#apptrace_load_done"
// Fikstur satiri k, i: C yazar; satir yoksa false.
extern fun appfix_get(k: int, i: int, line: !SessionLine): bool = "ext#appfix_get"

fn trace_ui(u: &UiState): void = let
    val s = u.brush_sel
    val () = apptrace_ui_state(
        brush_group_to_int(u.active_group),
        brush_group_to_int(s.grp),
        bool_code(s.found),
        s.at,
        u.brush_scroll,
        u.cur_r,
        u.cur_g,
        u.cur_b
    )
    fun loop{i:nat | i <= 8} .<8-i>. (i: int(i), u: &UiState): void =
        if i < 8 then (apptrace_ui_slider(i, slider_get_val(slider_id_at(i), u)); loop(i + 1, u)) else ()
in
    loop(0, u)
end

// Oturumun yazdigi alanlar ayni mi (palet, renk, kaydiricilar, secim ve grubu, secili ornek, dock, arkaplan). Gorunen
// sekme ve kaydirma karsilastirilmaz: secim varsa yuklemede sekme secimin grubuna acilir (ize ayrica yazilir).
fn same_saved(a: &UiState, b: &UiState): bool = let
    fun pal{i:nat | i <= 12} .<12-i>. (i: int(i), a: &UiState, b: &UiState): bool =
        if i < 12 then
            pal_get(i, 0, a) = pal_get(i, 0, b) && pal_get(i, 1, a) = pal_get(i, 1, b)
            && pal_get(i, 2, a) = pal_get(i, 2, b) && pal(i + 1, a, b)
        else
            true
    fun sl{i:nat | i <= 8} .<8-i>. (i: int(i), a: &UiState, b: &UiState): bool =
        if i < 8 then
            slider_get_val(slider_id_at(i), a) = slider_get_val(slider_id_at(i), b) && sl(i + 1, a, b)
        else
            true
    val sa = a.brush_sel
    val sb = b.brush_sel
in
    pal(0, a, b) && sl(0, a, b) && a.cur_r = b.cur_r && a.cur_g = b.cur_g && a.cur_b = b.cur_b
    && brush_sel_code(sa) = brush_sel_code(sb) && brush_group_to_int(sa.grp) = brush_group_to_int(sb.grp)
    && selection_code(a.active_swatch) = selection_code(b.active_swatch) && widgets_dock_left(a) = widgets_dock_left(b)
    && a.bg_h = b.bg_h && a.bg_s = b.bg_s && a.bg_v = b.bg_v
end

// Gidis-donuste her kaydiricinin satiri okundu mu (sl_load sekiz bit): yazma ve okuma anahtar tablolari
// (session.dats slider_print_fmt / slider_scan_fmt) ayni adlari kullanir; bir ad kayarsa o kaydirici yuklenmez.
fn all_sliders_loaded(u: &UiState): bool = let
    fun go{i:nat | i <= 8} .<8-i>. (i: int(i), l: uchar): bool =
        if i < 8 then byte_has_bit(l, i) && go(i + 1, l) else true
in
    go(0, u.sl_load)
end

fn load_end{n,nb:int}(rej: int, cr: CanvasIn(n), ca: !CanvasArena(n, nb), u: &UiState, same_to: int): void = let
    val o = session_load_finish(@{kind = 0, body = @{fin = LoadComplete(), close = CloseOk()}}, cr, ca, u)
    val () = trace_ui(u)
in
    apptrace_load_done(rej, bool_code(o.brush_not_in_group), same_to)
end

// Kutunun durumu -> satirlar -> taze durum.
extern fun apptest_session_roundtrip{n,nb:int}(b: !AppBox, cr: CanvasIn(n), ca: !CanvasArena(n, nb)): void = "ext#apptest_session_roundtrip"

implement apptest_session_roundtrip(b, cr, ca) = let
    val+ @APPBOX(t) = b
    val () = trace_ui(t.ui)
    var u2: UiState = ui_state_new()
    val line = text_new(256)
    val rb = reject_buf_new()
    fun lines{i,n:nat | n <= i; i <= session_write_lines} .<session_write_lines-i>. (
        i: int(i),
        n: int(n),
        line: !SessionLine,
        rb: !RejectBuf,
        u: &UiState,
        u2: &UiState
    ): [m:nat | m <= session_write_lines] int(m) =
        if i < 27 then let
            val ok = session_format_line(i, line, u)
            val () = apptrace_session_line((if ok then i else ~1): int, line)
            val m = session_load_line(@{kind = 2, body = i}, line, n, rb, u2)
        in
            lines(i + 1, m, line, rb, u, u2)
        end else
            n
    val rej = lines(0, 0, line, rb, t.ui, u2)
    val o = session_load_finish(@{kind = 0, body = @{fin = LoadComplete(), close = CloseOk()}}, cr, ca, u2)
    val () = trace_ui(u2)
    val () = apptrace_load_done(rej, bool_code(o.brush_not_in_group), bool_code(same_saved(t.ui, u2) && all_sliders_loaded(u2)))
    val () = text_free(line)
    val () = reject_buf_free(rb)
    val () = ui_state_free(u2)
    prval () = fold@(b)
in
    ()
end

// Fikstur k'nin satirlari taze duruma okunur (en cok 64 satir), LoadComplete ile biter.
extern fun apptest_session_fixture{n,nb:int}(k: int, cr: CanvasIn(n), ca: !CanvasArena(n, nb)): void = "ext#apptest_session_fixture"

implement apptest_session_fixture(k, cr, ca) = let
    var u: UiState = ui_state_new()
    val line = text_new(256)
    val rb = reject_buf_new()
    fun lines{i,n:nat | n <= i; i <= 64} .<64-i>. (
        i: int(i),
        n: int(n),
        line: !SessionLine,
        rb: !RejectBuf,
        u: &UiState
    ): [m:nat | m <= 64] int(m) =
        if i < 64 then
            if appfix_get(k, i, line) then
                lines(i + 1, session_load_line(@{kind = 2, body = i}, line, n, rb, u), line, rb, u)
            else
                n
        else
            n
    val rej = lines(0, 0, line, rb, u)
    val () = load_end(rej, cr, ca, u, ~1)
    val () = text_free(line)
    val () = reject_buf_free(rb)
in
    ui_state_free(u)
end
