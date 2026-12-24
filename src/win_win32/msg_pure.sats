// src/win_win32/msg_pure.sats
// SAF: Windows iletilerinin siniflanmasi ve sozcuklerinin (WPARAM, LPARAM) cozulmesi. Windows basligi istemez: Linux'ta derlenir ve
// CBMC ile ispatlanir (tests/proofs/w32_msg.c).
//
// Asagidaki `#define`larin degerleri winuser.h, tpcshrd.h ile AYNI ADLI sabitlere karsi derleme zamaninda denetlenir
// (tests/windows/check_consts.py); yalniz uygulamanin kendi adlari (NOTE_) haric.
staload "sys/screen_px.sats"
staload "window/input.sats"
staload "win/win_event_pure.sats"

// --- Ileti numaralari (winuser.h) ---
#define WM_KILLFOCUS 8
#define WM_PAINT 15
#define WM_CLOSE 16
#define WM_QUERYENDSESSION 17
#define WM_QUIT 18
#define WM_ERASEBKGND 20
#define WM_ENDSESSION 22
#define WM_GETMINMAXINFO 36
#define WM_KEYDOWN 256
#define WM_KEYUP 257
#define WM_SYSKEYDOWN 260
#define WM_SYSKEYUP 261
#define WM_SYSCOMMAND 274
#define WM_TIMER 275
#define WM_MOUSEMOVE 512
#define WM_LBUTTONDOWN 513
#define WM_LBUTTONUP 514
#define WM_RBUTTONDOWN 516
#define WM_RBUTTONUP 517
#define WM_MBUTTONDOWN 519
#define WM_MBUTTONUP 520
#define WM_MOUSEWHEEL 522
#define WM_XBUTTONDOWN 523
#define WM_XBUTTONUP 524
#define WM_POINTERUPDATE 581
#define WM_POINTERDOWN 582
#define WM_POINTERUP 583
#define WM_POINTERLEAVE 586
#define WM_POINTERCAPTURECHANGED 588
#define WM_TABLET_QUERYSYSTEMGESTURESTATUS 716
#define WM_DPICHANGED 736
#define WM_APP 32768

// Pencere islevinin (win_win32/proc.dats) kendi kuyrugumuza koydugu haberler. Kipli dongude (boyutlandirma, tasima) islenirse ayni
// numarali zamanlayici olarak geri doner (NoteDefer).
#define NOTE_CLOSE 32769
#define NOTE_BLUR 32770
#define NOTE_EXPOSE 32771
#define NOTE_PEN_LOST 32772
#define NOTE_SAVE 32773
#define NOTE_LAST 32773          // haber numaralari [NOTE_CLOSE, NOTE_LAST]

#define SC_KEYMENU 61696
#define KF_REPEAT 16384         // LPARAM'in yuksek sozcugu: tus zaten basiliydi (otomatik tekrar)
#define VK_BACK 8
#define VK_RETURN 13
#define VK_ESCAPE 27
#define VK_SPACE 32
#define VK_NUMPAD0 96
#define VK_NUMPAD9 105
#define MK_LBUTTON 1
#define MK_RBUTTON 2
#define MK_MBUTTON 16
#define WHEEL_DELTA 120
// Kalem (POINTER_INFO pointerFlags, POINTER_PEN_INFO penFlags/penMask, iletinin WPARAM'indaki bayraklar).
#define PT_PEN 3
#define POINTER_FLAG_INCONTACT 4
#define POINTER_MESSAGE_FLAG_INCONTACT 4
#define POINTER_MESSAGE_FLAG_SECONDBUTTON 32
#define PEN_FLAG_BARREL 1
#define PEN_FLAG_INVERTED 2
#define PEN_FLAG_ERASER 4
#define PEN_MASK_PRESSURE 1

// --- Sozcukler ---
// WPARAM/LPARAM'in dusuk ve yuksek 16 biti: LOWORD, HIWORD (win_win32/win32.sats lo_word ...). Ust 32 bit okunmaz.
typedef Word16 = [w:nat | w <= 65535] int(w)
typedef Words = @{wl = Word16, wh = Word16, ll = Word16, lh = Word16}
typedef Int16 = [i:int | ~32768 <= i; i <= 32767] int(i)
// Isaretli 16 bit (konum, tekerlek): 0x8000 ve ustu eksidir.
fun sign16(w: Word16):<> Int16 = "ext#w32_sign16"
// `mask`taki bitlerden en az biri 1 mi (winuser.h bayrak sabitleri).
fun has_flag{k:pos}(u: uint, mask: int(k)):<> bool = "ext#w32_has_flag"
fun has_bit{k:pos | k <= 65535}(w: Word16, mask: int(k)):<> bool = "ext#w32_has_bit"

// --- Kuyruktan okunan ileti ---
datatype MsgKind =
    | MkMove
    | MkPress
    | MkRelease
    | MkWheel
    | MkKeyDown
    | MkKeyUp
    | MkSysKeyDown      // Alt basili ya da F10: olay uretir, ayrica DefWindowProc'a gider (Alt+F4)
    | MkSysKeyUp
    | MkPointer
    | MkPaint
    | MkNote            // kendi haberimiz (note_of)
    | MkQuit
    | MkOther           // pencere islevine dagitilir
fun msg_kind(m: uint):<> MsgKind = "ext#w32_msg_kind"

datatype Note =
    | NoteNone
    | NoteClose
    | NoteBlur
    | NoteExpose
    | NotePenLost       // WPARAM'in dusuk sozcugu isaretci numarasidir
    | NoteSave          // oturum kapanabilir: ayarlar yazilir (WM_QUERYENDSESSION)
// Haberin turu: kendi iletimiz ya da kendi zamanlayicimiz (WM_TIMER; WPARAM = haber numarasi).
fun note_of(m: uint, w: Words):<> Note = "ext#w32_note_of"
// Zamanlayicidan gelen haber isaretci numarasi tasimaz; zamanlayici bir kez okununca durdurulur.
fun note_is_timer(m: uint):<> bool = "ext#w32_note_is_timer"
fun note_code(n: Note):<> [c:nat | c == 0 || (NOTE_CLOSE <= c && c <= NOTE_LAST)] uint(c) = "ext#w32_note_code"

// Kuyruga konacak bir haber var mi (NoteNone disindakiler).
fun note_given(n: Note):<> bool = "ext#w32_note_given"

// Kalan bakis sayisi. NoteSave'den sonra kuyruga BAKILMAZ: siradaki PeekMessageW WM_ENDSESSION'i dagitabilir ve o donunce Windows sureci
// sonlandirabilir; ayarlar ondan once, ayni karede yazilir. Kuyrukta kalanlar sonraki karede okunur.
fun pump_left{k:pos | k <= 65535}(k: int(k), m: uint, w: Words):<> [j:nat | j < k] int(j) = "ext#w32_pump_left"

// Ileti bizim penceremizin mi: tutamaci bizimki ya da is parcacigina gelen WM_QUIT.
fun msg_is_ours(m: uint, own: bool):<> bool = "ext#w32_msg_is_ours"

// Basilan ya da birakilan fare tusu; basparmak tuslari BtnNone.
fun msg_button(m: uint):<> MouseBtn = "ext#w32_msg_button"

// --- Pencere islevinin karari ---
// Windows'un DOGRUDAN cagirdigi iletiler. Karar iletinin numarasiyla indekslidir: LPARAM'in isaretci oldugu iki ileti yalniz kendi
// kolunda acilabilir (win_win32/win32.sats LParamV).
datatype ProcThen(int) =
    | ThenMinMax(WM_GETMINMAXINFO)      // en kucuk boyut yazilir
    | ThenDpi(WM_DPICHANGED)            // onerilen dikdortgene gecilir
    | {m:int} ThenDefault(m) of ()      // DefWindowProcW
    | {m:int} ThenZero(m) of ()         // islendi
    | {m:int} ThenOne(m) of ()          // islendi (WM_ERASEBKGND: arka plan silinmez)
    | {m:int} ThenPaint(m) of ()        // cizilecek bolge gecerli sayilir
    | {m:int} ThenGesture(m) of ()      // kalemle basili tutma ve firlatma hareketleri kapali
    | {m:int} ThenDefer(m) of ()        // baska bir ileti dongusu haberimizi aldi: zamanlayiciyla geri doner
typedef ProcPlan(m:int) = @{note = Note, act = ProcThen(m)}
fun proc_plan{m:nat}(m: uint(m), w: Words):<> ProcPlan(m) = "ext#w32_proc_plan"

// GetKeyState sonucunun isaret biti: tus basili.
fun key_is_down(v: sint):<> bool = "ext#w32_key_is_down"
// GetPointerType'in cevabi: okunabildi ve kalemdir.
// RegisterClassExW basarili (atom 0 degil).
fun atom_ok(a: usint):<> bool = "ext#w32_atom_ok"
fun is_pen_type(ret: int, kind: ulint):<> bool = "ext#w32_is_pen_type"

// Basari bilgisi tasimayan donusler (onceki deger, onceki sahip, pencere islevinin cevabi) ya da basarisizligi zaten zararsiz olan
// cagrilar: sonuc okunmaz.
fun drop_int(v: int):<> void = "ext#w32_drop_int"
fun drop_lint(v: lint):<> void = "ext#w32_drop_lint"
fun drop_llint(v: llint):<> void = "ext#w32_drop_llint"
fun drop_ullint(v: ullint):<> void = "ext#w32_drop_ullint"
fun drop_ptr(v: ptr):<> void = "ext#w32_drop_ptr"
