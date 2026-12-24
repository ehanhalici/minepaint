// src/win_win32/w32_pure.sats
// SAF: Win32 pencere arka ucunun durumu ve her iletinin islenmesi. Kabuk (win_win32/win32_events.dats) yalniz iletiyi alir, gereken
// degerleri okur ve buradaki kararlari uygular; ileti -> WinInput cevirisi ve butun durum gecisleri bu yuzdedir.
//
// Kuyruk sayaclari kaydin TIPINDEDIR: W32Rec(h, n), okunmamis olaylar [h, n). Bir isleyici ancak kuyrukta kendi olaylarina yer
// oldugu kanitlaninca cagrilabilir; olay dusuren bir dal yoktur. Yer yoksa ileti Windows'un kuyrugunda bekler (rec_room).
staload "sys/screen_px.sats"
staload "sys/bounded_int.sats"
staload "sys/time_units.sats"
staload "window/input.sats"
staload "win/win_event_pure.sats"
staload "win_win32/msg_pure.sats"

#define EVQ_CAP 2048
#define PEN_HIST 64          // tek iletide okunan kalem ornegi (Windows'un birlestirdikleri; en yenileri)
#define WHEEL_LEFT 119       // bir adimi (WHEEL_DELTA) doldurmayan tekerlek artigi
#define WHEEL_STEPS 274      // tek iletideki en cok adim: (32768 + 119) / 120
#define ROOM_LOOK 5          // w32_look: boyut, odak kaybi, uc tus birakma
#define ROOM_MOUSE 4         // hareket: uc kayip birakma ve kendisi
#define ROOM_WHEEL 549       // aralik disi ya da adim basina iki olay
#define ROOM_KEY 2
#define ROOM_PEN 4           // tek ornek: basinc, hareket, iki tus
#define ROOM_LIFT 3          // basili tuslarin birakilmasi
#define ROOM_MSG 600         // bir turun (bakis + ileti) ust siniri

typedef Word32 = [w:nat | w <= 4294967295] uint(w)

// Kuyruktaki olay. pen: WevPen'de basinc (0..1024; ~1: basinc yok, varsayilan basinc), tip: ucun yuzu, touch: ucun degdigi an; press: tus basmasi (kind =
// WevKeyPress; rec_peek okur).
#define PEN_MAX 1024
typedef PenRaw = [p:int | ~1 <= p; p <= PEN_MAX] int(p)
typedef W32Ev = @{inp = WinInput, tip = StylusTip, pen = PenRaw, press = bool, touch = bool}
vtypedef EvQ = arrayptr(W32Ev, EVQ_CAP)

// Uygulamaya basildigi bildirilen ve henuz birakilmayan tuslar. Birakma iletisi gelmeden kaybolan her tus (yakalama gitti, kalem
// menzilden cikti, hareket iletisi tusu basili gostermiyor) icin birakma yazilir: vurus asili kalmaz.
datatype BtnState =
    | BtnFree
    | BtnHeld
typedef BtnsDown = @{l = BtnState, m = BtnState, r = BtnState}

// x, y: son konum (istemci alani, fiziksel piksel); seen: konum biliniyor; wheel: adimi doldurmamis tekerlek.
typedef WheelLeft = [v:int | ~WHEEL_LEFT <= v; v <= WHEEL_LEFT] int(v)
typedef MouseRec = @{x = ScreenPos, y = ScreenPos, seen = bool, time = Word32, wheel = WheelLeft, down = BtnsDown}
typedef PenRec = @{id = Word16, x = ScreenPos, y = ScreenPos, seen = bool, time = Word32, down = BtnsDown}

// size: uygulamaya bildirilen son istemci boyutu (0: henuz yok); size_bad: aralik disi boyut bir kez bildirildi; focus: klavye odagi.
typedef Size = @{w = ScreenExtent, h = ScreenExtent}
vtypedef W32Rec(h:int, n:int) = @{
    q = EvQ,
    qs = @(int(h), int(n)),
    cur = W32Ev,             // kuyruktan son alinan olay
    size = Size,
    size_bad = bool,
    focus = bool,
    mouse = MouseRec,
    pen = PenRec
}
sortdef qix = {n:nat | n <= EVQ_CAP}

fun rec_new():<!wrt> W32Rec(0, 0) = "ext#w32_rec_new"
fun rec_free{h,n:int}(r: W32Rec(h, n)):<!wrt> void = "ext#w32_rec_free"

// --- Kuyruk ---
fun w32_plain_ev(k: WinEvKind):<> W32Ev = "ext#w32_plain_ev"
fun w32_point_ev(k: WinEvKind, x: ScreenPos, y: ScreenPos, b: MouseBtn, ms: Word32):<> W32Ev = "ext#w32_point_ev"
fun w32_move_ev(x: ScreenPos, y: ScreenPos, held: HeldButton, ms: Word32):<> W32Ev = "ext#w32_move_ev"
typedef KeyHit = @{name = KeyName, ch = natLte(127)}
fun w32_key_ev(press: bool, h: KeyHit, ms: Word32):<> W32Ev = "ext#w32_key_ev"
fun w32_size_ev(s: Size):<> W32Ev = "ext#w32_size_ev"
fun w32_client_ev(c: ClientMsg):<> W32Ev = "ext#w32_client_ev"
// Uygulamaya verilen kayit: karenin zamani okunurken yazilir.
fun w32_ev_input(e: W32Ev, now: ClockSec):<!wrt> WinInput = "ext#w32_ev_input"
fun w32_pen_ev(tip: StylusTip, p: PenRaw, touch: bool):<> W32Ev = "ext#w32_pen_ev"
fun w32_ev_push{n:nat | n < EVQ_CAP}(q: !EvQ, n: int(n), ev: W32Ev):<!wrt> int(n + 1) = "ext#w32_ev_push"
fun w32_ev_at{i:nat | i < EVQ_CAP}(q: !EvQ, i: int(i)):<> W32Ev = "ext#w32_ev_at"

// --- Basili tuslar (win_win32/{w32,pen}_pure.dats) ---
fun btn_held(s: BtnState):<> bool = "ext#w32_btn_held"
fun btn_down(d: BtnsDown, b: MouseBtn):<> bool = "ext#w32_btn_down"
fun btns_set(d: BtnsDown, b: MouseBtn, s: BtnState):<> BtnsDown = "ext#w32_btns_set"
fun btns_any(d: BtnsDown):<> bool = "ext#w32_btns_any"
// Basili her tus icin birakma olayi.
fun lift_all{n:nat | n + ROOM_LIFT <= EVQ_CAP}(q: !EvQ, n: int(n), d: BtnsDown, x: ScreenPos, y: ScreenPos, ms: Word32):<!wrt>
    [k:int | n <= k; k <= n + ROOM_LIFT] int(k) = "ext#w32_lift_all"

// Bir tura (bakis + bir ileti) yer var mi.
fun rec_room{h:nat}{n:qix | h <= n}(r: &W32Rec(h, n)):<> bool(n + ROOM_MSG <= EVQ_CAP) = "ext#w32_rec_room"
fun rec_count{h:nat}{n:qix | h <= n}(r: &W32Rec(h, n)):<> int(n - h) = "ext#w32_rec_count"
// Bastaki olay `cur` olur; bos kuyrukta WevOther. Bosalan kuyruk basa doner.
fun rec_pop{h:nat}{n:qix | h <= n}(r: &W32Rec(h, n) >> W32Rec(h2, n2)):<!wrt>
    #[h2,n2:nat | h2 <= n2; n2 <= n; (h < n && n2 - h2 == n - h - 1) || (h == n && n2 == h2)] void = "ext#w32_rec_pop"
fun rec_cur{h,n:int}(r: &W32Rec(h, n)):<> W32Ev = "ext#w32_rec_cur"
fun rec_peek{h:nat}{n:qix | h <= n}(r: &W32Rec(h, n)):<> PeekInfo = "ext#w32_rec_peek"

// --- Iletiler (olcegi `room` olan her islem en cok o kadar olay yazar) ---
// Her iletiden once pencereye bakis: boyut, odak ve fare yakalamasi. Bunlarin iletileri dogrudan pencere islevine gelir; deger
// burada okundugu icin kaybolan ileti eski boyut ya da basili tus birakmaz.
typedef Look = @{w = int, h = int, focus = bool, capture = bool}
fun w32_look{h:nat}{n:qix | h <= n; n + ROOM_LOOK <= EVQ_CAP}(r: &W32Rec(h, n) >> W32Rec(h, n2), o: Look):<!wrt>
    #[n2:int | n <= n2; n2 <= n + ROOM_LOOK] void = "ext#w32_look"

// Fare yakalamasi: ilk basmada alinir, son birakmada birakilir.
datatype CapAct =
    | CapKeep
    | CapTake
    | CapDrop
fun w32_mouse{h:nat}{n:qix | h <= n; n + ROOM_MOUSE <= EVQ_CAP}(
    r: &W32Rec(h, n) >> W32Rec(h, n2), k: MsgKind, b: MouseBtn, w: Words, ms: Word32
):<!wrt> #[n2:int | n <= n2; n2 <= n + ROOM_MOUSE] CapAct = "ext#w32_mouse"

// Istemci alaninin sol ust kosesi, ekran koordinatinda (dis deger).
typedef Origin = @{ox = int, oy = int}
// Ekran koordinati v'nin istemci koordinati v - o; ikisi de dis degerdir (aralik disi: ret).
fun client_pos(v: int, o: int):<> ScreenPosTry = "ext#w32_client_pos"
// Birikmis artik + gelen adim -> tam centik sayisi, yonu ve yeni artik. down: arti deger asagidir (gelen adim cagirandaki isarettedir).
typedef WheelIn = [d:int | ~32767 <= d; d <= 32768] int(d)
typedef WheelTurn = @{steps = [k:nat | k <= WHEEL_STEPS] int(k), down = bool, left = WheelLeft}
fun wheel_turn(left: WheelLeft, d: WheelIn):<> WheelTurn = "ext#w32_wheel_turn"
fun w32_wheel{h:nat}{n:qix | h <= n; n + ROOM_WHEEL <= EVQ_CAP}(
    r: &W32Rec(h, n) >> W32Rec(h, n2), w: Words, o: Origin, ms: Word32
):<!wrt> #[n2:int | n <= n2; n2 <= n + ROOM_WHEEL] void = "ext#w32_wheel"

// Tuslarin durumu ileti kuyruktan alindigi andadir (GetKeyState). AltGr sol Ctrl + sag Alt olarak gorunur: Ctrl sayilmaz.
typedef Mods = @{lctrl = bool, rctrl = bool, ralt = bool, shift = bool}
fun w32_key_hit(vk: Word16, m: Mods):<> KeyHit = "ext#w32_key_hit"
fun w32_key{h:nat}{n:qix | h <= n; n + ROOM_KEY <= EVQ_CAP}(
    r: &W32Rec(h, n) >> W32Rec(h, n2), down: bool, w: Words, m: Mods, ms: Word32
):<!wrt> #[n2:int | n < n2; n2 <= n + ROOM_KEY] void = "ext#w32_key"

fun w32_note{h:nat}{n:qix | h <= n; n + ROOM_LIFT <= EVQ_CAP}(
    r: &W32Rec(h, n) >> W32Rec(h, n2), k: Note, w: Words, timer: bool
):<!wrt> #[n2:int | n <= n2; n2 <= n + ROOM_LIFT] void = "ext#w32_note"

// --- Kalem ---
// Ornek: konum ekran koordinatidir; flags, pen, mask, pressure POINTER_INFO / POINTER_PEN_INFO alanlaridir.
typedef PenIn = @{x = int, y = int, flags = uint, pen = uint, mask = uint, pressure = uint, time = uint}
// Bilgi okunamadi: konum, temas ve govde dugmesi iletinin sozcuklerindendir, basinc bilinmez.
fun pen_of_words(w: Words, ms: uint):<> PenIn = "ext#w32_pen_of_words"
fun pen_is_ours{h,n:int}(r: &W32Rec(h, n), is_pen: bool, id: Word16):<> bool = "ext#w32_pen_is_ours"
// Yeni isaretci numarasi: onceki kalemin basili tuslari birakilir.
fun w32_pen_enter{h:nat}{n:qix | h <= n; n + ROOM_LIFT <= EVQ_CAP}(r: &W32Rec(h, n) >> W32Rec(h, n2), id: Word16):<!wrt>
    #[n2:int | n <= n2; n2 <= n + ROOM_LIFT] void = "ext#w32_pen_enter"
fun w32_pen{h:nat}{n:qix | h <= n; n + ROOM_PEN <= EVQ_CAP}(r: &W32Rec(h, n) >> W32Rec(h, n2), s: PenIn, o: Origin):<!wrt>
    #[n2:int | n < n2; n2 <= n + ROOM_PEN] void = "ext#w32_pen"
// Iletinin tasidigi ornek sayisi, en cok PEN_HIST (POINTER_INFO historyCount ya da islevin bildirdigi toplam).
fun hist_count(have: uint):<> [k:nat | k <= PEN_HIST] int(k) = "ext#w32_hist_count"
// Iletide birden cok ornek var mi (POINTER_INFO historyCount; 1: yalniz kendisi).
fun has_history(have: uint):<> bool = "ext#w32_has_history"
// DWORD: C'de 32 bittir, ust sinir her degerde dogrudur.
fun word32(u: uint):<> Word32 = "ext#w32_word32"
// 0..1024 -> [0, 1]; ~1 varsayilan fare basinci. Dokunus aninda en az 0.05 (win_x11/xi2_pure.sats pressure_for_event).
fun w32_pen_pressure(p: PenRaw, touch: bool):<> float = "ext#w32_pen_pressure"
