// src/win_wl/wl_pure.sats
// SAF: Wayland baglantisinin durumu ve her mesajin islenmesi. Kabuk (win_wl/*.dats) yalniz soketi okur, yazar ve buradaki
// kararlari uygular; olay -> WinInput cevirisi, istek yazimi ve butun durum gecisleri bu yuzdedir.
//
// Akis: soketten gelen baytlar `inb`nin rx araligindadir. wl_step bastaki TEK mesaji isler: olaylari kuyruga koyar,
// gereken istekleri `outb`'ye yazar. Kuyrukta EV_ROOM yer ya da outb'de OUT_STEP bayt yoksa mesaj islenmez, bekler (olay
// atilmaz, baytlar sokette birikir). Bellek istenmez: butun diziler acilista bir kez ayrilir.
staload "sys/bounded_int.sats"
staload "sys/screen_px.sats"
staload "sys/time_units.sats"
staload "window/input.sats"
staload "win/win_event_pure.sats"
staload "win/image_box.sats"
staload "win_wl/wire_pure.sats"
staload "win_wl/proto_pure.sats"
staload "win_wl/obj_pure.sats"
staload "win_wl/req_pure.sats"
staload "win_wl/keymap_pure.sats"
staload "win_wl/gpu_pure.sats"

#define EVQ_CAP 512
#define EV_ROOM 8
#define BUF_N 4            // ekran tamponu yeri (surf_* arka ucu kullanir)
#define GLOB_N 10
#define WHEEL_MAX 7680     // tekerlek birikimi: 64 adim * 120
#define AXIS_MAX 1048576   // tek karedeki eksen toplami (24.8 ve 1/120 birim)
#define CURSOR_PX 24       // arti imlecinin kenari (mantiksal piksel) ve ortasi
#define CURSOR_HOT 12
#define P_MAX 65535        // tablet-v2 basinci

// Kuyruktaki olay. pen: WevPen'de basinc (~1: basinc ekseni olmayan aygit, varsayilan basinc), tip: ucun yuzu.
typedef PenRaw = [p:int | ~1 <= p; p <= P_MAX] int(p)
typedef WlEv = @{inp = WinInput, tip = StylusTip, pen = PenRaw}
vtypedef EvQ = arrayptr(WlEv, EVQ_CAP)

// Bilesimcinin duyurdugu global (ver = 0: yok). Yer sirasi wl_pure.dats glob_name.
typedef Glob = @{name = Word, ver = Word}
#define G_COMPOSITOR 0
#define G_SHM 1
#define G_WM_BASE 2
#define G_SEAT 3
#define G_OUTPUT 4
#define G_DECO 5
#define G_VIEWPORTER 6
#define G_FRACTIONAL 7
#define G_TABLET 8
#define G_DMABUF 9         // yalniz ekran karti yuzeyi (surf_gl_wl) baglar

typedef WlIds = @{
    registry = OptId(K_wl_registry),
    sync = OptId(K_wl_callback),
    compositor = OptId(K_wl_compositor),
    shm = OptId(K_wl_shm),
    wm_base = OptId(K_xdg_wm_base),
    seat = OptId(K_wl_seat),
    output = OptId(K_wl_output),
    deco_mgr = OptId(K_zxdg_decoration_manager_v1),
    viewporter = OptId(K_wp_viewporter),
    frac_mgr = OptId(K_wp_fractional_scale_manager_v1),
    tablet_mgr = OptId(K_zwp_tablet_manager_v2),
    dmabuf = OptId(K_zwp_linux_dmabuf_v1),
    feedback = OptId(K_zwp_linux_dmabuf_feedback_v1),
    pointer = OptId(K_wl_pointer),
    keyboard = OptId(K_wl_keyboard),
    tablet_seat = OptId(K_zwp_tablet_seat_v2),
    surface = OptId(K_wl_surface),
    xdg = OptId(K_xdg_surface),
    toplevel = OptId(K_xdg_toplevel),
    deco = OptId(K_zxdg_toplevel_decoration_v1),
    viewport = OptId(K_wp_viewport),
    frac = OptId(K_wp_fractional_scale_v1),
    cursor = OptId(K_wl_surface),        // fare ve kalem imleci ayri yuzeylerdir (yuzeyin rolu tektir)
    tool_cursor = OptId(K_wl_surface),
    cursor_vp = OptId(K_wp_viewport),
    tool_cursor_vp = OptId(K_wp_viewport),
    cursor_buf = OptId(K_wl_buffer)
}

// Pencere boyutu. Mantiksal boyut bilesimcinin, fiziksel boyut uygulamanin pikselidir: fiziksel = mantiksal * q / 4 (yarim yukari).
//   tw, th   : son xdg_toplevel.configure (0: boyutu program secer)
//   pend     : onaylanmamis xdg_surface.configure var; ser seri numarasi, nl/np mantiksal ve fiziksel boyutu
//   acked    : en az bir configure onaylandi. DEGISMEZ: yuzeye tampon ancak acked iken baglanir (wl.commit_acked ispati)
//   cl, cp   : onaylanmis boyut
typedef Size = @{w = ScreenExtent, h = ScreenExtent}
typedef CfgRec = @{
    open = bool, tw = ScreenExtent, th = ScreenExtent, pend = bool, ser = Word, nl = Size, np = Size, acked = bool, cl = Size, cp = Size
}

// x, y: son konum (fiziksel). axis/a120/has120: karedeki eksen toplamlari; wheel: gonderilmemis tekerlek (1/120 adim).
// Uygulamaya basildigi bildirilen ve henuz birakilmayan tuslar: aygit birakma olayi gelmeden kaybolursa (isaretci yuzeyden
// koparilir, aygit cikar, kalem kaybolur) her biri icin birakma yazilir; vurus asili kalmaz.
datatype BtnState =
    | BtnFree
    | BtnHeld
typedef BtnsDown = @{l = BtnState, m = BtnState, r = BtnState}

typedef PtrRec = @{
    x = ScreenPos,
    y = ScreenPos,
    serial = Word,
    inside = bool,
    time = Word,
    axis = [v:int | ~AXIS_MAX <= v; v <= AXIS_MAX] int(v),
    a120 = [v:int | ~AXIS_MAX <= v; v <= AXIS_MAX] int(v),
    has120 = bool,
    wheel = [v:int | ~WHEEL_MAX <= v; v <= WHEEL_MAX] int(v),
    down = BtnsDown
}

// Otomatik tekrar: rate (tus/sn; 0 kapali), delay (ms). held: hit tekrarlaniyor; armed: due gecerli (ilk tikte kurulur).
// mods: xkb bitleri (yalniz Shift = 1 ve Control = 4 tutulur). map_size: siradaki haritanin bayt boyu (0: bicim taninmiyor).
typedef KbRec = @{
    map_size = Word, mods = natLte(5), group = Word, rate = natLte(1000), delay = natLte(10000), held = bool, armed = bool,
    key = Word, hit = KeyHit, due = ClockSec
}

// Kalem karesi: olaylar `frame`'e kadar toplanir. left/mid/right: karede degisen tus.
datatype BtnEdge =
    | EdgeNone
    | EdgeDown
    | EdgeUp
typedef PenRec = @{
    tool = Word, x = ScreenPos, y = ScreenPos, ok = bool, p = natLte(P_MAX), moved = bool, left = BtnEdge, mid = BtnEdge, right = BtnEdge,
    down = BtnsDown
}

// Bilesimcinin ekran karti (linux-dmabuf geri bildirimi). n: mods'ta tutulan satir; dhi/dlo: ana aygitin dev_t'si (known: geldi);
// tsize: siradaki tablonun bayt boyu; done: geri bildirim tamamlandi.
typedef GpuRec = @{n = natLte(MOD_N), dhi = Word, dlo = Word, known = bool, tsize = Word, done = bool}

typedef BufEnt = @{obj = OptId(K_wl_buffer), busy = bool}

vtypedef WlRec = @{
    inb = Bytes(IN_CAP),
    rx = [s,e:nat | s <= e; e <= IN_CAP] @(int(s), int(e)),
    outb = Bytes(OUT_CAP),
    olen = natLte(OUT_CAP),
    objs = ObjTab,
    globs = arrayptr(Glob, GLOB_N),
    q = EvQ,
    qs = [h,n:nat | h <= n; n <= EVQ_CAP] @(int(h), int(n)),
    cur = WlEv,            // kuyruktan son alinan olay
    keys = KeyTab,
    names = KeyNames,
    bufs = arrayptr(BufEnt, BUF_N),
    mods = ModTab,
    gpu = GpuRec,
    ids = WlIds,
    cfg = CfgRec,
    ptr = PtrRec,
    kb = KbRec,
    pen = PenRec,
    q4 = ScaleQ,           // olcek (ceyrek birim)
    frac120 = Word,        // preferred_scale (1/120; 0: gelmedi)
    outscale = Int32,      // wl_output.scale (0: gelmedi)
    lost = bool            // baglanti koptu ya da protokol hatasi: istek yazilmaz, kapatma olayi kuyruga girdi
}

// 24.8 sabit nokta: yuzey konumu ve eksen degeri; tam sayi argumanla karismaz.
typedef Fixed = @{f8 = Int32}

typedef ScaleChoice = @{q = ScaleQ, ok = bool}
fun scale_pick(frac: Word, out: Int32):<> ScaleChoice = "ext#wl_scale_pick"
// Yuzey koordinati (24.8, mantiksal) -> fiziksel piksel: floor(v * q / 1024); aralik disi ok = false.
fun phys_pos(w: Fixed, q: ScaleQ):<> ScreenPosTry = "ext#wl_phys_pos"
fun phys_len(l: ScreenExtent, q: ScaleQ):<> ScreenExtent = "ext#wl_phys_len"
fun log_len(p: ScreenExtent, q: ScaleQ):<> ScreenExtent = "ext#wl_log_len"
fun phys_size(s: Size, q: ScaleQ):<> Size = "ext#wl_phys_size"
// Bagladigimiz surum tavani (scripts/check_wayland.py XML'deki surumle karsilastirir).
fun glob_max(i: natLt(GLOB_N)):<> Word = "ext#wl_glob_max"
fun glob_name(i: natLt(GLOB_N)):<> WireStr = "ext#wl_glob_name"

// Bir adimin kabuga biraktigi is. Ret adlari tek satir loglanir (wl_reject_line).
datatype WlAct =
    | WaNone
    | WaKeymap          // wl_keyboard.keymap: siradaki fd eslenir ve ayristirilir (boy kb.map_size)
    | WaDropFd          // yok edilmis klavyenin haritasi: siradaki fd kapatilir
    | WaBareWindow      // bilesimci baslik cubugu cizmiyor
    | WaBad             // mesaj arayuzunun bicimine uymuyor
    | WaError           // wl_display.error
    | WaFormatTable     // geri bildirim tablosu: siradaki fd eslenir ve taranir (boy gpu.tsize)
    | WaNoImport        // bilesimci ekran karti tamponunu alamadi
datatype WlLost =
    | LostClosed        // karsi taraf kapatti
    | LostIo            // soket hatasi
    | LostMalformed     // cozulemeyen mesaj
    | LostProtocol      // wl_display.error
    | LostFds           // beklenen dosya tanitici gelmedi ya da tasti
    | LostImport        // bilesimci ekran karti tamponunu alamadi: gorunen bir pencere olamaz

// StepIdle: tam mesaj yok; StepBlocked: olay kuyrugu ya da yazma tamponu dolu; StepDone: bir mesaj islendi (act: kabugun isi);
// StepBad: baslik bozuk.
datatype StepFate =
    | StepIdle
    | StepBlocked
    | StepDone
    | StepBad
typedef StepOut = @{fate = StepFate, act = WlAct}

fun wl_step(r: &WlRec):<!wrt> StepOut = "ext#wl_step"

// --- Birimler arasi (win_wl/*_pure.dats) ---
// Kuyrukta EV_ROOM, yazma tamponunda OUT_STEP yer; bir isleyici ikisini de asamaz.
sortdef qroom = {n:nat | n + EV_ROOM <= EVQ_CAP}
sortdef oroom = {m:nat | m + OUT_STEP <= OUT_CAP}
typedef Prog(n:int, m:int) =
    [n2,m2:int | n <= n2; n2 <= n + EV_ROOM; m <= m2; m2 <= m + OUT_STEP] @{n = int(n2), m = int(m2), act = WlAct}

fun no_time():<> ClockSec = "ext#wl_no_time"
fun plain_ev(k: WinEvKind):<> WlEv = "ext#wl_plain_ev"
// Isaretci olayi: tur, konum, tus, zaman (ms).
fun point_ev(k: WinEvKind, x: ScreenPos, y: ScreenPos, b: MouseBtn, ms: Word):<> WlEv = "ext#wl_point_ev"
fun key_ev(k: WinEvKind, h: KeyHit, ms: Word):<> WlEv = "ext#wl_key_ev"
fun size_ev(s: Size):<> WlEv = "ext#wl_size_ev"
fun close_ev():<> WlEv = "ext#wl_close_ev"
fun pen_ev(tip: StylusTip, p: PenRaw):<> WlEv = "ext#wl_pen_ev"
fun ev_push{n:nat | n < EVQ_CAP}(q: !EvQ, n: int(n), ev: WlEv):<!wrt> int(n + 1) = "ext#wl_ev_push"
fun ev_at{i:nat | i < EVQ_CAP}(q: !EvQ, i: int(i)):<> WlEv = "ext#wl_ev_at"

// Canli nesnenin olayi arayuzunun isleyicisine gider; mesaj [s, s + z). Yok edilmis nesneninki atlanir.
fun wl_dispatch{k:int}{n:qroom}{m:oroom}{s,z:nat | 8 <= z; s + z <= IN_CAP}(
    r: &WlRec, f: Iface(k), id: Word, s: int(s), z: int(z), opc: int, n: int(n), m: int(m)
):<!wrt> Prog(n, m) = "ext#wl_dispatch"
fun wl_zombie{k:int}{n:qroom}{m:oroom}(f: Iface(k), opc: int, n: int(n), m: int(m)):<> Prog(n, m) = "ext#wl_zombie"
// Son configure'dan nl / np: bilesimci boyut secmediyse simdiki (ilk seferde istenen) boyut.
fun cfg_sizes(c: &CfgRec, q: ScaleQ):<!wrt> void = "ext#wl_cfg_sizes"
fun set_cursor{m:nat | m + 24 <= OUT_CAP}(r: &WlRec, m: int(m)):<!wrt> [k:int | m <= k; k <= m + 24] int(k) = "ext#wl_set_cursor"

// --- Yasam dongusu ---
// Butun diziler burada bir kez ayrilir (win_link_open).
fun wl_rec_new():<!wrt> WlRec = "ext#wl_rec_new"
fun wl_rec_free(r: WlRec):<!wrt> void = "ext#wl_rec_free"

// Acilis adimlari. Her biri yazma tamponuna sigmazsa ya da nesne tablosu doluysa false (acilista tampon bostur).
fun wl_open_registry(r: &WlRec):<!wrt> bool = "ext#wl_open_registry"
datatype OpenFate =
    | OpenSent
    | OpenMissing       // zorunlu arayuz yok ya da eski (wl_compositor 4, wl_shm, xdg_wm_base, wl_seat 5)
    | OpenFull
fun wl_open_window(r: &WlRec, title: WireStr):<!wrt> OpenFate = "ext#wl_open_window"
// Ekran karti sorulur: linux-dmabuf (en az surum 4) baglanir ve geri bildirimi istenir. false: bilesimcide yok ya da eski.
fun wl_gpu_ask(r: &WlRec):<!wrt> bool = "ext#wl_gpu_ask"
fun wl_synced(r: &WlRec):<> bool = "ext#wl_synced"             // istenen `sync` cevaplandi
fun wl_configured(r: &WlRec):<> bool = "ext#wl_configured"     // ilk configure geldi
fun wl_open_scale(r: &WlRec):<> ScaleChoice = "ext#wl_open_scale"
// Olcek belli oldu: boyutlar kurulur, en kucuk pencere yazilir, ilk boyut olayi kuyruga girer. w, h: istenen fiziksel boyut;
// min_w: en kucuk genislik (fiziksel; ui/ui.sats ui_min_window_w, kabuk verir).
fun wl_open_done(r: &WlRec, q: ScaleQ, w: ScreenExtent, h: ScreenExtent, min_w: ScreenExtent):<!wrt> void = "ext#wl_open_done"

// --- Soket tamponlari ---
// Okuma: islenmemis baytlar basa tasinir; donus dolu uzunluk, bos yer [donus, IN_CAP).
fun wl_rx_start(r: &WlRec):<!wrt> natLte(IN_CAP) = "ext#wl_rx_start"
fun wl_rx_add(r: &WlRec, k: natLte(IN_CAP)):<!wrt> void = "ext#wl_rx_add"
fun wl_tx_len(r: &WlRec):<> natLte(OUT_CAP) = "ext#wl_tx_len"
fun wl_tx_sent(r: &WlRec, k: natLte(OUT_CAP)):<!wrt> void = "ext#wl_tx_sent"
fun wl_lose(r: &WlRec):<!wrt> void = "ext#wl_lose"

// --- Olay kuyrugu ---
// Bekleyen olay sayisi; baglanti koptuysa kuyruk bosalinca kapatma olayi yazilir (program normal kapanir).
fun wl_queued(r: &WlRec):<!wrt> natLte(EVQ_CAP) = "ext#wl_queued"
// Bastaki olay `cur` olur; bos kuyrukta WevOther.
fun wl_pop(r: &WlRec):<!wrt> void = "ext#wl_pop"
fun wl_cur(r: &WlRec):<> WlEv = "ext#wl_cur"
fun wl_peek(r: &WlRec):<> PeekInfo = "ext#wl_peek"
// Otomatik tekrar: basili tus varken her karede cagrilir; suresi gelen tekrar bir basma olayi yazar.
fun wl_repeating(r: &WlRec):<> bool = "ext#wl_repeating"
fun wl_repeat(r: &WlRec, now: ClockSec):<!wrt> void = "ext#wl_repeat"
// Ornegin arayuz basinci: 0..65535 -> [0, 1]; ~1 varsayilan fare basinci.
fun pen_pressure(p: PenRaw):<> float = "ext#wl_pen_pressure"

// --- Ekran ---
#define MIN_WINDOW_H 350      // en kucuk pencere yuksekligi (fiziksel; win_x11 ile ayni)
typedef Slot = natLt(BUF_N)
fun ack_now(pend: bool, img: Size, np: Size, cp: Size):<> bool = "ext#wl_ack_now"
typedef Dmg = @{x0 = ScreenExtent, y0 = ScreenExtent, x1 = ScreenExtent, y1 = ScreenExtent}
fun wl_slot_busy(r: &WlRec, k: Slot):<> bool = "ext#wl_slot_busy"
// Paylasilan bellekten w x h XRGB8888 tampon (satir 4 w, havuz 4 n = 4 h w bayt): create_pool'un fd'si ayni gonderimle
// gitmelidir. Yerdeki eski tampon yok edilir. false: yer ya da numara yok (hicbir sey yazilmadi).
fun wl_shm_buffer{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:pos | n <= IMAGE_N}(
    r: &WlRec, k: Slot, dim: ImageDim(w, h, n)
):<!wrt> bool = "ext#wl_shm_buffer"
// Ekran karti tamponu (tek duzlemli XRGB8888 dma-buf): create_params, add, create_immed; fd ayni gonderimle gitmelidir. Yerdeki eski
// tampon yok edilir. false: yer ya da numara yok, ya da linux-dmabuf baglanmadi (hicbir sey yazilmadi).
typedef DmaBuf = @{size = Size, stride = Word, offset = Word, hi = Word, lo = Word}
fun wl_dma_buffer(r: &WlRec, k: Slot, b: DmaBuf):<!wrt> bool = "ext#wl_dma_buffer"
fun wl_drop_buffer(r: &WlRec, k: Slot):<!wrt> void = "ext#wl_drop_buffer"
// Kareyi gonderir: bekleyen configure goruntunun boyutuna uyuyorsa onaylanir, tampon baglanir ve yer mesgul olur. false:
// gonderilemedi (yer yok, configure hic gelmedi ya da baglanti koptu).
fun wl_commit(r: &WlRec, k: Slot, img: Size, a: Dmg, b: Dmg):<!wrt> bool = "ext#wl_commit"

// Arti imlecin havuzu her olcekte ayni boydadir (72 x 72 piksel); goruntu onun basindaki c x c pikseldir (4 c c <=
// CURSOR_BYTES: wl.cursor ispati).
#define CURSOR_BYTES 20736
// Arti imlec: kenari (piksel) ve ARGB pikseli. Tampon gonderilince iki imlec yuzeyine baglanir.
fun cursor_side(r: &WlRec):<> [c:nat | 24 <= c; c <= 72] int(c) = "ext#wl_cursor_side"
fun cursor_word{c,x,y:nat | 24 <= c; c <= 72; x < c; y < c}(c: int(c), x: int(x), y: int(y)):<> Word = "ext#wl_cursor_word"
fun wl_cursor_buffer(r: &WlRec):<!wrt> bool = "ext#wl_cursor_buffer"
