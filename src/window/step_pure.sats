// src/window/step_pure.sats
// Olay dongusunun SAF adimi (Bolum 0 madde 4, G21/G22): kabuk (window/events.dats) bir olay ya da saat ornegi
// okur, bu yuzdeki fonksiyonlara tipli yanit (effect/need.sats `Reply(k, a)`) olarak verir ve donen DUZ planlari
// (ne cizilecek, hangi canvas GL eylemi, uyku suresi, cikis, kayit, log satiri) kendi etki kanitlariyla yerine
// getirir. Bu dosya ve step_pure.dats hicbir etki kaniti (`*_IO`) ve ham X/GL yuzu ice almaz (M008); karar,
// yonlendirme, kip degisimi ve zaman/boyut aritmetigi yalniz buradadir. "Saf" burada etkisiz demektir: arayuz
// (UiState) ve canvas arenasi kanitsiz islemlerle yerinde guncellenir (ui widget'lari, cv_on_wheel); GL'e dokunan
// canvas islemleri plan olarak (CanvasCmd) kabuga doner. Plan ve yanitlar duz kayittir: olay basina tahsis yok.
staload "effect/need.sats"
staload "window/input.sats"
staload "win/win_event_pure.sats"
staload "canvas/canvas.sats"
staload "ui/ui.sats"
staload "sys/screen_px.sats"
staload "sys/nzfloat.sats"
staload "sys/time_units.sats"

// --- Model (uygulama durumu; duz, yiginda/kutuda) ---
datatype AppPhase =
    | PhaseRunning
    | PhaseQuit

datatype KeyState =
    | KeyUp
    | KeyDown

// Tutulan jest (S1): tuvalde gercek bir tusla (CanvasButton) basildiginda jest BIR kez secilir (pan: bosluk basili ya da
// orta tus; silgi: sag tus ya da kalemin silgi ucu; boya: diger) ve onu baslatan tus birakilana (ya da odak kaybina) dek
// degismez: bosluk tusu yalniz SONRAKI basmayi etkiler, jest surerken baska tus basmasi yok sayilir. Jest yokken tus
// indeksi 0'dir (BtnNone); jest varken tus tuvale gecebilen gercek tustur (tipte).
typedef HeldGesture = [g,b:int | (g == 0 && b == 0) || (g >= 1 && 1 <= b && b <= 3)] @{
    gesture = Gesture(g),
    btn = WinButton(b)
}

// Ayarlarin program surerken yazilmasi istendi mi (ClientSave).
datatype SaveAsk =
    | SaveIdle
    | SaveNow

typedef AppModel = @{
    win_w = ScreenExtent,
    win_h = ScreenExtent,
    sidebar_w = ScreenExtent,
    phase = AppPhase,
    // Pencere boyutu bu karede degistiyse SurfaceResized; kare sunulunca SurfaceSettled (app_presented).
    surface = SurfaceAge,
    save = SaveAsk,
    space_key = KeyState,
    held = HeldGesture,
    // Jestin canvas'a giden son konumu (tuval yerel; Down/Move): odak kaybinda jest bu noktada bitirilir.
    held_x = float,
    held_y = float,
    // Bekleme tiki durumu (app_tick_plan): son hareketin olay zamani ve o olay okundugundaki saat (iki ayri zaman
    // tabani: vurus zamani X'ten, kare zamanlamasi saatten; tik zamani bu cifttan hesaplanir), bu karede canvas'a
    // hareket/basma gitti mi (tik yalniz hareketsiz karede). Tik yalniz vurus jestinde (boya/silgi) olur.
    hold_etime = EventSec,
    hold_clock = ClockSec,
    hold_moved = bool,
    // Vurusun canvas'a giden son zamani (Down/Move/Up/Tick; S7): vurus icinde zaman hic geri gitmez. Kuyrukta gec okunan
    // hareketin olay zamani onceki tikin zamanindan kucuk olabilir; boyle bir Move/Up/Tick bu degere yukseltilir.
    stroke_last = EventSec
}

fun app_model_init():<> AppModel = "ext#app_model_init"

// --- Kare basi: kac olay bosaltilacak (spesifikasyon) ---
// Bir karede en cok MAX_EVENTS_PER_FRAME olay islenir; sayi kare basindaki XPending ile sinirlidir. Kalan olaylar X
// kuyrugunda kalir ve sonraki karede islenir (hicbir olay atilmaz). Negatif XPending reddedilir: verdict = PendingRejected,
// count = 0 (kabuk tek satir loglar, bu karede olay bosaltmaz; cizim ve sonraki kare normal surer).
#define MAX_EVENTS_PER_FRAME 4096
datatype PendingVerdict =
    | PendingAccepted
    | PendingRejected

typedef DrainPlan = [n:nat | n <= MAX_EVENTS_PER_FRAME] @{
    count = int(n),
    verdict = PendingVerdict
}

fun app_drain_plan(r: Reply(nk_pending, PendingCount)):<> DrainPlan = "ext#app_drain_plan"

// --- Olay ---
// Canvas'a GL ile cizen eylem (kabuk GFX_IO ile yapar): koordinatlar float tuval yerel konumu, gesture tutulan jest,
// pressure etkin basinc (UnitF; window/input.sats input_get_pressure), now = CanvasDown/CanvasMove/CanvasUp'ta olay
// zamani (WinInput.etime; EventSec: saat ornegi buraya tipte giremez, tests/negative/time_clock_as_xtime.dats). CanvasTick
// (bekleme tiki, yalniz app_tick_plan uretir): now = olay zamani tabaninda tik zamani, diger alanlar okunmaz. CanvasIdle,
// CanvasUndo ve CanvasRedo iken now 0'dir ve diger alanlar okunmaz. Bir vurus icinde Down/Move/Up/Tick now degerleri
// azalmaz (S7; AppModel.stroke_last). Eylemin statik indeksi "isaretci eylemi mi"dir: Down/Move/Up yalniz gercek bir jestle (indeks >= 1)
// kurulabilir, digerleri GestureNone tasir (tipte; ham tus numarasi ya da pan bayragi yoktur:
// tests/negative/canvas_cmd_raw_pan.dats).
datatype CanvasAct(bool) =
    | CanvasIdle(false)
    | CanvasDown(true)
    | CanvasMove(true)
    | CanvasUp(true)
    | CanvasUndo(false)
    | CanvasRedo(false)
    | CanvasTick(false)

typedef CanvasCmd = [p:bool][g:int | p == false || g >= 1] @{
    act = CanvasAct(p),
    x = float,
    y = float,
    gesture = Gesture(g),
    pressure = UnitF,
    now = EventSec
}

// Olaydan sonra kabugun yapacagi ek is: kalem ornegini isle (basinc girdi durumuna yazilir), bosluk tusu
// birakildiginda kuyruga bak (otomatik tekrar cifti mi: app_on_peek karar verir) ya da aralik disi olayi logla.
datatype Follow =
    | FollowNone
    | FollowPen
    | FollowPeekSpace
    | FollowExpose
    | FollowRejectInput

typedef EventPlan = @{
    canvas = CanvasCmd,
    follow = Follow,
    key_time = ulint,
    now = ClockSec
}

// Tek olayin saf adimi: model, arayuz ve canvas'in kanitsiz durumu guncellenir; GL eylemi plan olarak doner.
// Aralik disi olayin (WevOutOfRange) tam log satiri (kabuk LOG_IO ile yazar; olay basina bir satir).
fun event_reject_line():<> string = "ext#app_event_reject_line"

fun app_on_event{n,nb:int}(
    m: &AppModel,
    r: Reply(nk_event, WinInput),
    canvas: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    inp: !InputState,
    u: &UiState
):<!wrt> EventPlan = "ext#app_on_event"

// Bosluk birakildiktan sonra kuyruga bakis: kuyruktaki siradaki olay ayni zaman damgali bir bosluk KeyPress'i ise
// (X'in otomatik tekrar cifti) PeekConsume: kabuk o olayi tuketir ve bosluk basili kalir; degilse bosluk kalkar.
datatype PeekOutcome =
    | PeekKeep
    | PeekConsume

fun app_on_peek(
    m: &AppModel,
    release_time: ulint,
    r: Reply(nk_peek, PeekInfo)
):<!wrt> PeekOutcome = "ext#app_on_peek"

// Bosaltma adimi (S10): olaydan sonraki sayac. PeekConsume kuyruktan bir olay DAHA tuketmistir (otomatik tekrar
// KeyPress'i); o da sayilir, yoksa karenin son XNextEvent'i bos kuyrukta bloklardi (bosluk basili tutulurken her kare
// sonraki otomatik tekrara dek beklerdi). Sonuc en cok k'dir.
fun app_drain_next{i,k:int | 0 <= i; i < k; k <= MAX_EVENTS_PER_FRAME}(i: int(i), k: int(k), o: PeekOutcome):<> [j:int | i < j; j <= k] int(j)
    = "ext#app_drain_next"

// --- Kare sonu: cizim, uyku, cikis ---
datatype RenderMode =
    | RenderWithSidebar
    | RenderFloatingToggle

// Cizim duzeni (piksel/izdusum degerleri hesaplanmis): canvas canvas_w x canvas_h'a cizilir (canvas_x, canvas_w,
// canvas_h, win_w, win_h, ortho_w, ortho_h FIZIKSEL piksel); izdusum glViewport(0, 0, win_w, win_h) + glOrtho(0, ortho_w,
// ortho_h, 0, -1, 1), ardindan arayuz gecisi icin glScalef(ui_scale, ui_scale, 1) (ui_scale = q / 4; q = 4'te 1).
// Arayuz degerleri MANTIKSAL pikseldir (fiziksel = mantiksal * ui_scale): kenar cubugu dock.g.log.sx'te dock.g.log.sw (= DOCK_W)
// genisliginde ve ui_h yuksekliginde (dock: onbellek plani ve yerlesim, ui.sats DockPlan; karar saf,
// widgets_dock_plan), ayar dugmesi gear_x'te, ayarlar penceresi ui_w x ui_h'ye gore, yuzen dugme win_wf'ye gore.
// sleep_usec: kare sonu uyku (kare hizi).
typedef FramePlan = @{
    mode = RenderMode,
    canvas_w = int,
    canvas_h = int,
    win_w = int,
    win_h = int,
    ortho_w = double,
    ortho_h = double,
    win_wf = float,
    now = ClockSec,
    sleep_usec = [u:nat] uint(u),
    canvas_x = int,
    gear_x = float,
    ui_scale = float,
    ui_w = int,
    ui_h = int,
    dock = DockPlan
}

fun app_frame_plan(
    m: &AppModel,
    r: Reply(nk_clock, ClockSec),
    u: &UiState
):<> FramePlan = "ext#app_frame_plan"

// Kare sonrasi karar (C surucusune donen deger): Running = devam, Quit = dongu biter.
// Bekleme tiki (zaman surucusu): her karede olaylar bosaltildiktan SONRA, cizimden ONCE bir kez cagrilir (`now` karenin saat
// ornegi). Vurus tutuluyorsa (boya/silgi), bu karede canvas'a hareket ya da basma gitmediyse ve son vurus olayindan (Down/Move) beri en az HOLD_TICK_AFTER (0.030 s, saat) gectiyse CanvasTick doner:
// now = hold_etime + (now - hold_clock) (son hareketin olay zamani + o andan beri gecen saat suresi; en az stroke_last), degilse
// CanvasIdle. Kare bayragini (hold_moved) sifirlar. Vurus yok / pan iken hep CanvasIdle. Geri giden saatte esik
// saglanmaz (tik yok).
fun app_tick_plan(m: &AppModel, now: ClockSec):<!wrt> CanvasCmd = "ext#app_tick_plan"

// Jest secimi (S1, S2): yalniz gercek tus (CanvasButton; BtnNone/tekerlek tipte giremez). Bosluk basili ya da orta tus pan,
// sag tus ya da silgi ucu silgi, diger boya.
fun gesture_of(btn: CanvasButton, tip: StylusTip, space: KeyState):<> CanvasGesture = "ext#app_gesture_of"

fun app_continues(m: &AppModel):<> bool = "ext#app_continues"

// Bekleyen kayit istegi; okununca duser (istek basina bir kayit).
fun app_take_save(m: &AppModel >> _):<!wrt> SaveAsk = "ext#app_take_save"

// Kare sunuldu: boyutu yeni degismis yuzey artik o boydadir (tests/proofs/ASSUMPTIONS.md GLX-SIZE); eski boyda alinmis dock kopyasi
// atilir. Boyut degismediyse is yoktur.
fun app_presented(m: &AppModel >> _, u: &UiState >> _):<!wrt> void = "ext#app_presented"

// Cizim yuzeyinin omru: yuzey gittiyse (gfx/gfx.sats SurfaceLost) resim kayiptir ve geri gelmez; uygulama kullanicinin
// kapatmasiyla ayni yoldan cikar (ayarlar kaydedilir, her kaynak birakilir). Yuzey yasiyorsa model degismez.
datatype SurfaceLife =
    | SurfaceLives
    | SurfaceGone
fun app_surface(m: &AppModel >> _, s: SurfaceLife):<!wrt> void = "ext#app_surface"

// --- Kare retleri (kare cizildikten sonra kabuk okur ve loglar) ---
// canvas ve ui LOG_IO tutmaz; retleri veri olarak biriktirir. Kabuk kare sonunda kanitsiz okuyucularla toplar
// (cv_take_rejects, cv_take_input_reject, widgets_take_rejects); hangi satirin yazilacagi ve metni buradadir.
// Her tur karede en cok bir satir yazar; sira RejectKind sirasidir.
typedef FrameRejects = @{
    canvas = CanvasRejects,
    canvas_input = bool,
    history_overflow = bool,
    canvas_memory = bool,
    surface_memory = bool,
    ui = UiRejects
}

datatype RejectKind =
    | RejectDabLimit
    | RejectCanvasInput
    | RejectSidebarPanel
    | RejectSidebarWheel
    | RejectSidebarText
    | RejectHistoryOverflow
    | RejectCanvasMemory
    | RejectSurfaceMemory

fun frame_reject_due(r: FrameRejects, k: RejectKind):<> bool = "ext#frame_reject_due"
// Rapor sirasi: k. tur (0 dab_limit, 1 canvas_input, 2 sidebar_panel, 3 sidebar_wheel, 4 sidebar_text,
// 5 history_overflow, 6 canvas_memory, 7 surface_memory). Kabuk
// (window/events.dats report_frame_rejects) ve kare reti uctan uca testi (tests/canvas/limit_report.dats) ayni sirayi
// buradan alir.
#define FRAME_REJECT_KINDS 8
fun frame_reject_kind_at{k:nat | k < FRAME_REJECT_KINDS}(
    k: int(k)
):<> RejectKind = "ext#frame_reject_kind_at"
// Tam log satiri (yapilandirilmis JSON; kabuk LOG_IO ile yazar).
fun frame_reject_line(k: RejectKind):<> string = "ext#frame_reject_line"

// --- Cikis: oturum kaydi karari (yuklemeden gelen SavePolicy) ---
datatype QuitSave =
    | QuitWriteSession
    | QuitReportSuppressed

fun app_quit_save(p: SavePolicy):<> QuitSave = "ext#app_quit_save"

// --- HiDPI olcegi: acilis reti (kabuk window/events.dats load_ui_scale tek satir loglar) ---
fun ui_scale_rejected{k:int}(v: ScaleVerdict(k)):<> bool(k > 0) = "ext#app_ui_scale_rejected"
fun ui_scale_reject_line{k:int | k > 0}(v: ScaleVerdict(k)):<> string = "ext#app_ui_scale_reject_line"

// --- HiDPI olcegi: fiziksel -> mantiksal donusum (sinir; q = UiState.scale, ceyrek birim) ---
// Imlec/boyut fiziksel pikseldir (pencere olayi); arayuzun isabet testleri mantiksal pikseldedir. Donusum v * 4 / q, sifira
// dogru kesme (negatif konum simetrik); q >= 4 oldugundan |sonuc| <= |v| ve sonuc girdinin araligindadir (tipte).
// q = 4'te kimlik. Degerin formulle esitligi CBMC ispatidir (tests/proofs/ui_scale.c).
fun scale_log_pos(x: ScreenPos, q: ScaleQ):<> ScreenPos = "ext#app_scale_log_pos"
fun scale_log_local(x: LocalPx, q: ScaleQ):<> LocalPx = "ext#app_scale_log_local"
fun scale_log_extent(e: ScreenExtent, q: ScaleQ):<> ScreenExtent = "ext#app_scale_log_extent"
// Pencere boyutu icin tavan: ceil(e * 4 / q) (mantiksal boyut fiziksel boyutu orter; F6). Arayuz boyutlari bununla.
fun scale_cover_extent(e: ScreenExtent, q: ScaleQ):<> ScreenExtent = "ext#app_scale_cover_extent"
// Dock'un sol kenari mantiksal birimde (cizim; glScalef ile carpilinca fiziksel kenar): fiziksel x * 4 / q, tek
// yuvarlamali kayan bolme (x * 4 tipte |.| <= 2^24, kesin float).
fun scale_log_xf(x: [x:int | ~SCREEN_PX_MAX <= x; x <= SCREEN_PX_MAX] int(x), q: ScaleQ):<> float = "ext#app_scale_log_xf"
