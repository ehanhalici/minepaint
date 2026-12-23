// src/win_wl/sock.sats
// Bilesimciye giden soket: acma, alma, gonderme ve gelen dosya taniticilari. Karar burada yoktur (sock_pure, wl_pure).
staload "sys/capability.sats"
staload "sys/log_io.sats"
staload "win_wl/posix.sats"
staload "win_wl/wire_pure.sats"
staload "win_wl/wl_pure.sats"

// Gelen taniticilar, gelis sirasiyla: dolu yerler bastadir. Bir alma en cok RIGHTS_N getirir.
#define FDQ_N 64
vtypedef FdQ = arrayptr(FdSlot, FDQ_N)
fun fdq_new():<!wrt> FdQ = "ext#wl_fdq_new"
fun fdq_free(q: FdQ):<!exn,!ref,!wrt> void = "ext#wl_fdq_free"           // kalanlari kapatir
fun fdq_take(q: !FdQ):<!wrt> FdSlot = "ext#wl_fdq_take"                   // bastaki (yoksa "yok")
fun fd_drop(f: FdSlot):<!exn,!ref,!wrt> void = "ext#wl_fd_drop"

// None_vt: baglanilamadi (nedeni loglandi).
fun sock_open(logio: !LOG_IO, fsio: !ENV_IO(2) | ):<!exn,!ref,!wrt> Option_vt(Fd) = "ext#wl_sock_open"

// Bekleyen bayt varsa (en cok ms bekleyerek) okuma tamponuna alinir. IoLost: karsi taraf kapatti / soket hatasi / tanitici
// kuyrugu tasti.
datatype IoFate =
    | IoNone
    | IoMoved
    | IoLost
fun sock_recv{i:nat}(
    cio: !WIN_IO(0) | f: !FdAt(i), r: &WlRec, q: !FdQ, ms: natLte(1000)
):<!exn,!ref,!wrt> IoFate = "ext#wl_sock_recv"
// Yazma tamponunun basi gonderilir; soket doluysa baytlar bekler.
fun sock_send{i:nat}(
    cio: !WIN_IO(0) | f: !FdAt(i), r: &WlRec, ms: natLte(1000)
):<!exn,!ref,!wrt> IoFate = "ext#wl_sock_send"
// Ayni gonderim, tanitici g ile birlikte (wl_shm.create_pool). Yazma tamponu bos degilken cagrilir.
fun sock_send_fd{i,j:nat}(
    cio: !WIN_IO(0) | f: !FdAt(i), g: !FdAt(j), r: &WlRec
):<!exn,!ref,!wrt> IoFate = "ext#wl_sock_send_fd"
