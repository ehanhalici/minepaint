// src/window/events.dats
// Olay dongusunun YORUMLAYICISI (kabuk, G21/G22): CONN_IO / CLOCK_IO / LOG_IO / FS_IO / GFX_IO kanitlarini bu modulde
// yalniz bu dosya ve pencere yasam dongusu (window.dats) tutar. Bir kare: bekleyen olay sayisi okunur, her olay ham
// olaydan (win/win.sats WinRaw) bir kez cozulur (WinInput) ve saf adima (window/step_pure.sats) tipli yanit olarak verilir; saf adimin
// dondurdugu duz plan (canvas cizim eylemi, kalem ornegi, bosluk otomatik tekrari bakisi, cizim duzeni, uyku, log)
// burada yerine getirilir. Karar ve aritmetik burada YOKTUR (M008: kanit tutan fonksiyon govdesinde hesap yok).
//
// Sonlanma (G11): bu dosyada sonlanmayan TEK fonksiyon `app_drive`'dir (asagida). Bir kare `app_step` toplam bir
// adimdir: olay bosaltma ozyinelemesi kare basindaki sayi ile sinirlidir (olcu n - i). Kareleri kullanici cikana kadar
// tekrarlayan tek sinirsiz fonksiyon `app_drive`'dir (burada, ATS; NONTERM_ALLOWED'de adiyla izinli). Surucu
// hicbir sey sahiplenmez: dunya kutusu (World) burada kurulur, surucuye `!World` olarak odunc verilir ve surucu
// dondukten sonra burada bozulur (kaynaklar birakilir, oturum kaydedilir).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
staload "sys/fs_io.sats"
staload "gfx/gfx.sats"
staload "sys/mem_io.sats"
staload "sys/clock_io.sats"
staload "sys/time_units.sats"
staload "sys/nzfloat.sats"
staload "sys/log_io.sats"
staload "window/window.sats"
staload "win/win_event_pure.sats"
staload "win/win.sats"
staload "gfx/gfx_win.sats"
staload "window/app_box.sats"
staload "window/input.sats"
staload "canvas/canvas_id.sats"
staload "canvas/canvas.sats"
staload "ui/ui.sats"
staload "effect/need.sats"
staload "window/effects.sats"
staload "window/step_pure.sats"

// --- Yanit ureticiler (her biri kendi etki kanitiyla; yanitin tur indeksi isteginkiyle aynidir) ---
fn perform_pending(cio: !CONN_IO, logio: !LOG_IO | c: !WinConn):<!exn,!ref,!wrt> Reply(nk_pending, PendingCount) =
    @{kind = 3, body = win_pending(cio, logio | c)}

// Saat okunamazsa (pratikte hic) tipli ret: tek satir loglanir, zaman 0.0 olur.
fn read_clock(logio: !LOG_IO, clk: !CLOCK_IO |):<!exn,!ref,!wrt> ClockSec = let
    val @(ok, t) = get_time_seconds(clk | )
in
    if ok then
        @{clk = t}
    else let
        val () = log_error(logio | clock_refused_line())
    in
        @{clk = 0.0}
    end
end

fn perform_clock(logio: !LOG_IO, clk: !CLOCK_IO |):<!exn,!ref,!wrt> Reply(nk_clock, ClockSec) =
    @{kind = 6, body = read_clock(logio, clk |)}

fn perform_read(
    cio: !CONN_IO, clk: !CLOCK_IO, logio: !LOG_IO | c: !WinConn,
    ev: &WinRaw? >> WinRaw
):<!exn,!ref,!wrt> Reply(nk_event, WinInput) = let
    val () = win_next(cio, logio | c, ev)
    val now = read_clock(logio, clk |)
in
    @{kind = 4, body = win_decode(c, ev, now)}
end

// --- Dunya kutusu: dongu boyunca yasayan her sey (tek tahsis; olay basina tahsis yok) ---
// ev: olay degeri (WinRaw, kutunun icinde); peek: bakis/tuketme degeri (bosluk otomatik tekrari); ikisi de dongu
// basinda tanimsizdir (WinRaw?) ve yalniz win_next/win_peek'in yazdigi karede okunur; model: saf adimin durumu; policy: oturum
// yuklemesinden gelen kaydetme karari. Kanitlar (GFX/CONN pencereyle dogar, LOG/CLOCK/FS ortamdan devredilir) kutuyla
// birlikte tasinir ve kutu bozulunca geri alinir.
// ca/canvas: canvas arenasi ve tutamaci ayni statik indeksi tasir (tutamac c < n, CanvasIn(n)): cv_* cagrilari
// tutamaci yeniden denetlemez.
vtypedef WorldRec(n:int,nb:int) = @{
    conn = WinConn,
    surf = GfxWin,
    scale = ScaleRead,
    ev = WinRaw?,
    peek = WinRaw?,
    inp = InputState,
    ca = CanvasArena(n, nb),
    canvas = CanvasIn(n),
    ui = UiState,
    gfx = Gfx,
    model = AppModel,
    policy = SavePolicy
}

datavtype World(int,int) =
    {n,nb:nat} WORLD(n, nb) of (GFX_IO, CONN_IO, LOG_IO, CLOCK_IO, FS_IO, MEM_IO | WorldRec(n, nb))

// --- Planlarin yerine getirilmesi ---
fn perform_canvas{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO | canvas: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    c: CanvasCmd,
    gfx: !Gfx
):<!exn,!ref,!wrt> void =
    case+ c.act of
    | CanvasIdle() => ()
    | CanvasDown() => cv_on_mouse_down(mio, gio | canvas, c.x, c.y, c.gesture, c.pressure, c.now.esec, ca, gfx)
    | CanvasMove() => cv_on_mouse_move(mio, gio | canvas, c.x, c.y, c.gesture, c.pressure, c.now.esec, ca, gfx)
    | CanvasUp() => cv_on_mouse_up(mio, gio | canvas, c.x, c.y, c.gesture, c.now.esec, ca, gfx)
    | CanvasUndo() => cv_undo(gio | canvas, ca, gfx)
    | CanvasRedo() => cv_redo(gio | canvas, ca, gfx)
    | CanvasTick() => cv_stroke_tick(mio, gio | canvas, c.now.esec, ca, gfx)

fn perform_peek_space(
    cio: !CONN_IO, logio: !LOG_IO | c: !WinConn,
    model: &AppModel,
    peek: &WinRaw? >> WinRaw?,
    release_time: ulint
):<!exn,!ref,!wrt> PeekOutcome = let
    val o = app_on_peek(model, release_time, @{kind = 5, body = win_peek(cio, logio | c, peek)})
    val () =
        case+ o of
        | PeekConsume() => win_next(cio, logio | c, peek)
        | PeekKeep() => ()
in
    o
end

// ev: bu karede okunmus olay (kalem ornegi buradan islenir); peek: bosluk tekrarinin bakis degeri. Donus: kuyruktan bir
// olay daha tuketildi mi (PeekConsume; bosaltma sayacina eklenir, S10).
fn perform_follow(
    gio: !GFX_IO, cio: !CONN_IO, logio: !LOG_IO | c: !WinConn,
    ev: &WinRaw,
    peek: &WinRaw? >> WinRaw?,
    model: &AppModel,
    inp: !InputState,
    gfx: !Gfx,
    p: EventPlan
):<!exn,!ref,!wrt> PeekOutcome =
    case+ p.follow of
    | FollowNone() => PeekKeep()
    | FollowPen() => (win_pen_sample(cio, logio | c, ev, p.now, inp); PeekKeep())
    | FollowPeekSpace() => perform_peek_space(cio, logio | c, model, peek, p.key_time)
    | FollowExpose() => (gfx_expose(gio | gfx); PeekKeep())
    | FollowRejectInput() => (log_error(logio | event_reject_line()); PeekKeep())

fn handle_event{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO, clk: !CLOCK_IO, cio: !CONN_IO, logio: !LOG_IO | r: &WorldRec(n, nb)
):<!exn,!ref,!wrt> PeekOutcome = let
    val p = app_on_event(
        r.model,
        perform_read(cio, clk, logio | r.conn, r.ev),
        r.canvas,
        r.ca,
        r.inp,
        r.ui
    )
    val () = perform_canvas(mio, gio | r.canvas, r.ca, p.canvas, r.gfx)
    // Pan ya da tekerlek kamerayi degistirdiyse: gidilen yere bellek ayrilir ya da kamera geri doner.
    val () = cv_settle_camera(mio, gio | r.canvas, r.ca, r.gfx)
in
    perform_follow(gio, cio, logio | r.conn, r.ev, r.peek, r.model, r.inp, r.gfx, p)
end

// Kare basinda belirlenen sayida olay (DrainPlan: en cok MAX_EVENTS_PER_FRAME; kalan kuyrukta sonraki kareye
// kalir). Olcu k - i, yakitsiz. Bosluk otomatik tekrari ciftinin tuketilen yarisi da sayilir (S10, app_drain_next):
// sayilmasaydi karenin son win_next'i bos kuyrukta bloklar, bosluk basili tutulurken kare sonraki otomatik tekrari
// (~33 ms) beklerdi.
fun drain{n,nb:int}{k:nat | k <= MAX_EVENTS_PER_FRAME}{i:nat | i <= k} .<k-i>. (
    mio: !MEM_IO, gio: !GFX_IO, clk: !CLOCK_IO, cio: !CONN_IO, logio: !LOG_IO | i: int(i),
    k: int(k),
    r: &WorldRec(n, nb)
):<!exn,!ref,!wrt> void =
    if i < k then let
        val o = handle_event(mio, gio, clk, cio, logio | r)
    in
        drain(mio, gio, clk, cio, logio | app_drain_next(i, k, o), k, r)
    end else
        ()

fn report_drain(logio: !LOG_IO | v: PendingVerdict):<!exn,!ref,!wrt> void =
    case+ v of
    | PendingRejected() => log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"x_pending\",\"status\":\"rejected\",\"reason\":\"negative_count\",\"fallback\":\"skip_drain\"}"
        )
    | PendingAccepted() => ()

// Kare sonu uykusu sinyalle erken bittiyse (EINTR) kare kisa kalir: tek satir (kare basina en cok bir).
fn report_sleep(logio: !LOG_IO | f: SleepFate):<!exn,!ref,!wrt> void =
    case+ f of
    | SleepFull() => ()
    | SleepInterrupted() => log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"frame_sleep\",\"status\":\"rejected\",\"reason\":\"interrupted\",\"fallback\":\"short_frame\"}"
        )

fn render_overlay(gio: !GFX_IO | p: FramePlan, u: &UiState, gfx: !Gfx):<!exn,!ref,!wrt> void =
    case+ p.mode of
    | RenderWithSidebar() => (
            widgets_render_dock(gio | p.dock, u, gfx);
            widgets_render_gear(gio | p.gear_x, u, gfx)
        )
    | RenderFloatingToggle() => widgets_render_floating_toggle(gio | p.win_wf, p.now.clk, u, gfx)

// Cizim: canvas, ekran izdusumu, kenar cubugu ya da yuzen dugme, takas.
fn present{n,nb:int}(gio: !GFX_IO, cio: !CONN_IO | r: &WorldRec(n, nb), p: FramePlan):<!exn,!ref,!wrt> void = let
    val bg = widgets_bg_color(r.ui)
    val () = cv_render_at(gio | r.canvas, p.canvas_x, p.canvas_w, p.canvas_h, bg.r, bg.g, bg.b, r.ca, r.gfx)
    val () = gfx_ui_begin(
        gio | @{w = p.win_w, h = p.win_h, ortho_w = p.ortho_w, ortho_h = p.ortho_h, scale = p.ui_scale}, r.gfx
    )
    val () = render_overlay(gio | p, r.ui, r.gfx)
    val () =
        if widgets_settings_open(r.ui) then
            widgets_render_settings(gio | p.ui_w, p.ui_h, r.ui, r.gfx)
        else
            ()
in
    gfx_win_present(gio, cio | r.conn, r.surf, r.gfx)
end

fn report_reject(logio: !LOG_IO | rj: FrameRejects, k: RejectKind):<!exn,!ref,!wrt> void =
    if frame_reject_due(rj, k) then
        log_error(logio | frame_reject_line(k))
    else
        ()

// Kare retleri (canvas ve ui verisi) kare cizildikten sonra okunur; her tur en cok bir satir yazar, sira saf adimin
// frame_reject_kind_at sirasidir. Olcu FRAME_REJECT_KINDS - k.
fun report_frame_rejects{k:nat | k <= FRAME_REJECT_KINDS} .<FRAME_REJECT_KINDS-k>. (
    logio: !LOG_IO | rj: FrameRejects,
    k: int(k)
):<!exn,!ref,!wrt> void =
    if k < FRAME_REJECT_KINDS then (
        report_reject(logio | rj, frame_reject_kind_at(k));
        report_frame_rejects(logio | rj, k + 1)
    ) else
        ()

// Kanitsiz okuyucular (okuma bayraklari temizler).
fn surface_is_short(f: SurfaceFate):<> bool =
    case+ f of
    | SurfaceReady() => false
    | SurfaceShort() => true
    | SurfaceStillShort() => false
    | SurfaceLost() => false

fn surface_life(f: SurfaceFate):<> SurfaceLife =
    case+ f of
    | SurfaceReady() => SurfaceLives()
    | SurfaceShort() => SurfaceLives()
    | SurfaceStillShort() => SurfaceLives()
    | SurfaceLost() => SurfaceGone()

fn take_frame_rejects{n,nb:int}(r: &WorldRec(n, nb), f: SurfaceFate):<!wrt> FrameRejects =
    @{
        canvas = cv_take_rejects(r.ca),
        canvas_input = cv_take_input_reject(r.ca),
        history_overflow = cv_take_history_overflow(r.ca),
        canvas_memory = cv_take_memory_short(r.ca),
        surface_memory = surface_is_short(f),
        ui = widgets_take_rejects(r.ui)
    }

// Cikista kaydetme karari saf adimdadir (app_quit_save); bastirilan kayit oturumu bicimlemez ve dosyaya dokunmaz,
// neden tek satir olarak kaydedilir (effects.dats report_save_suppressed).
fn save_session(
    fsio: !FS_IO, logio: !LOG_IO | policy: SavePolicy,
    sb: &SessionBufs,
    u: &UiState
):<!exn,!ref,!wrt> void =
    case+ app_quit_save(policy) of
    | QuitWriteSession() => session_save(fsio, logio | sb, u)
    | QuitReportSuppressed() => report_save_suppressed(logio | policy)

// Tek kare: olaylari bosalt, ciz, retleri raporla, kare hizini sabitle. Toplam adim; donus devam/cik.
fn step_frame{n,nb:int}(
    mio: !MEM_IO, gio: !GFX_IO, clk: !CLOCK_IO, cio: !CONN_IO, logio: !LOG_IO, fsio: !FS_IO | r: &WorldRec(n, nb), sb: &SessionBufs
):<!exn,!ref,!wrt> bool = let
    val d = app_drain_plan(perform_pending(cio, logio | r.conn))
    val () = report_drain(logio | d.verdict)
    val () = drain(mio, gio, clk, cio, logio | 0, d.count, r)
    // Oturum kapanabilir (ClientSave): ayarlar cizimden ve kuyruga yeniden bakmadan once yazilir.
    val () =
        case+ app_take_save(r.model) of
        | SaveIdle() => ()
        | SaveNow() => save_session(fsio, logio | r.policy, sb, r.ui)
    val fp = app_frame_plan(r.model, perform_clock(logio, clk |), r.ui)
    // Zaman surucusu: tutulan vurus hareketsiz karede bir tik alir (yumusatilmis firca imlece gercek zamanda yaklasir).
    val () = perform_canvas(mio, gio | r.canvas, r.ca, app_tick_plan(r.model, fp.now), r.gfx)
    // Bellek yalniz buraya kadar istenir: present MEM_IO almaz. Boyut degisince gorunumun ortasi da degisir.
    val () = cv_settle_camera(mio, gio | r.canvas, r.ca, r.gfx)
    val fate = gfx_win_fit(mio, gio, cio, logio | r.conn, r.surf, fp.win_w, fp.win_h, r.gfx)
    val () = app_surface(r.model, surface_life(fate))
    val () = win_tick(r.conn, fp.now)
    val () = present(gio, cio | r, fp)
    val () = app_presented(r.model, r.ui)
    val () = report_frame_rejects(logio | take_frame_rejects(r, fate), 0)
    val () = report_sleep(logio | sleep_usec(clk | fp.sleep_usec))
in
    app_continues(r.model)
end

// Tek kare adimi (toplam): kutuyu odunc alir, bir kare isler, kutuyu geri verir; devam (true) ya da cik (false).
extern fun app_step{n,nb:int}(w: !World(n, nb), sb: &SessionBufs):<!exn,!ref,!wrt> bool

implement app_step(w, sb) = let
    val+ @WORLD(gio, cio, logio, clk, fsio, mio | r) = w
    val more = step_frame(mio, gio, clk, cio, logio, fsio | r, sb)
    prval () = fold@(w)
in
    more
end

// Uygulamanin TEK sonlanmayan fonksiyonu (scripts/check_rules.py NONTERM_ALLOWED: `src/window/events.dats:app_drive`):
// kare adimini kullanici cikis isteyene kadar tekrarlar. Etkisi `!ntm` icerir ve metrigi yoktur; ozyineleme kuyruk
// konumundadir, uretilen C bir `goto` dongusudur (scripts/check_tailcall.py T001 cagri cizgesinde cevrim gormez).
// Kutuyu okumaz, kopyalamaz, serbest birakmaz: `!World` odunc alir. Canlilik tiple degil duman testleriyle sinanir.
fun app_drive{n,nb:int}(w: !World(n, nb), sb: &SessionBufs):<!ntm,!exn,!ref,!wrt> void =
    if app_step(w, sb) then app_drive(w, sb) else ()

// HiDPI olcegi (acilista bir kez, oturumdan once): app_create'in pencereden once okudugu olcek (MpApp; en kucuk
// boyut ipucu onunla zaten yazildi) arayuz durumuna yazilir. Ret (q = 4) tek satir loglanir (metin: window/step_pure.dats
// ui_scale_reject_line).
fn load_ui_scale{n,nb:int}(w: !World(n, nb)):<!exn,!ref,!wrt> void = let
    val+ @WORLD(gio, cio, logio, clk, fsio, mio | r) = w
    val v = r.scale
    val () = widgets_set_ui_scale(r.ui, v.q)
    val vd = v.verdict
    val () = if ui_scale_rejected(vd) then log_error(logio | ui_scale_reject_line(vd)) else ()
    prval () = fold@(w)
in
    ()
end

// Oturum yukleme: dunya kutusunun arayuz durumuna ve canvas'ina uygulanir; kaydetme politikasi kutuya yazilir.
fn load_session{n,nb:int}(w: !World(n, nb), sb: &SessionBufs):<!exn,!ref,!wrt> void = let
    val+ @WORLD(gio, cio, logio, clk, fsio, mio | r) = w
    val () = r.policy := session_load(fsio, logio | sb, r.canvas, r.ca, r.ui)
    prval () = fold@(w)
in
    ()
end

// Baslangic tahsisleri -> oturum yukle -> surucu -> oturum kaydet -> birak. Cekirdek (ui) yalniz tipli duz yanitlar
// alir, kabuk effects.dats ile yerine getirir (G22). Yukleme sonucunun kaydetmeye etkisi tipli bir degerdir
// (SavePolicy; yukleme oncesi kutuda SaveAllowed durur ve yukleme onu yazar).
fn run_app{c,n,nb:nat | c < n}(
    gio: GFX_IO, cio: CONN_IO, logio: LOG_IO, clk: CLOCK_IO, fsio: FS_IO, mio: MEM_IO | app: MpApp,
    canvas_ptr: CanvasId(c),
    ca: CanvasArena(n, nb),
    u: UiState
):<!ntm,!exn,!ref,!wrt>(LOG_IO, CLOCK_IO, FS_IO, MEM_IO | WindowRun(n, nb)) = let
    val+ ~APP_BOX(conn, surf, scale) = app
    var sb: SessionBufs = session_bufs_new()
    // Cizim ara katmaninin muhasebesi (GL: geri al havuzu da): yuzey acikken (app_create) olay dongusunden once BIR kez kurulur.
    val gfx = gfx_new()
    val () = gfx_win_attach(gio | surf, gfx)
    // Olay degerleri kutunun icinde, tanimsiz baslar (WinRaw?): ilk okuma win_next/win_peek'tir.
    var ev0: WinRaw?
    val w = WORLD{n,nb}(
        gio, cio, logio, clk, fsio, mio | @{
            conn = conn,
            surf = surf,
            scale = scale,
            ev = ev0,
            peek = ev0,
            inp = input_state_new(),
            ca = ca,
            canvas = canvas_ptr,
            ui = u,
            gfx = gfx,
            model = app_model_init(),
            policy = SaveAllowed()
        }
    )
    val () = load_ui_scale(w)
    val () = load_session(w, sb)
    val () = app_drive(w, sb)
    val+ ~WORLD(gio1, cio1, logio1, clk1, fsio1, mio1 | r) = w
    var ui1: UiState = r.ui
    val () = save_session(fsio1, logio1 | r.policy, sb, ui1)
    val () = ui_state_free(ui1)
    val () = session_bufs_free(sb)
    val () = input_state_free(r.inp)
    val () = gfx_free(r.gfx)
    val () = app_destroy(logio1, gio1, cio1 | r.conn, r.surf)
in
    (logio1, clk1, fsio1, mio1 | @(0, r.ca))
end

// Ortam kanitlari (LOG/CLOCK/FS) ve canvas arenasi kabuktan (app/ui.dats) devralinir ve geri verilir; arayuz durumu
// burada birakilir. env_close ve arenanin serbest birakilmasi kabukta (G25: canli blok raporu tum sahipler birakildiktan sonra).
implement window_create_and_run(logio, clk, fsio, mio | canvas_ptr, ca, u) = let
    val (pfo | opt) = app_create(mio, logio, fsio | 1000, 600, "MinePaint")
in
    case+ opt of
    | ~None_vt() => let
            prval None_v() = pfo
            val () = ui_state_free(u)
        in
            (logio, clk, fsio, mio | @(1, ca))
        end
    | ~Some_vt(app) => let
            prval Some_v(@(gio, cio)) = pfo
        in
            run_app(gio, cio, logio, clk, fsio, mio | app, canvas_ptr, ca, u)
        end
end
