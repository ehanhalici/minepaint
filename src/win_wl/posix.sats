// src/win_wl/posix.sats
// Wayland arka ucunun C siniri: yalniz POSIX (soket, poll, paylasilan bellek). Baska dosya bu islevlere baglanmaz (R11). Sokete
// dokunan her cagri CONN_IO'yu odunc alir; tek istisna baglantinin kendisidir (kanit ondan sonra dogar).
//
// Dosya tanitici dogrusaldir ve degeriyle indekslidir: FdAt(i), i >= 0 acik dosya, ~1 "yok". Tam bir kez kapatilir (fd_close);
// kapatmayi unutmak, iki kez kapatmak ve "yok"u kapatmak derleme hatasidir. `assume` YOKTUR: kurucular C'nin kendisidir.
staload "sys/capability.sats"
staload "sys/buf.sats"
staload "win/image_box.sats"
staload "win_wl/wire_pure.sats"

// C sabitleri (degerleri B007 ile denetlenir).
macdef AF_UNIX = $extval(int, "AF_UNIX")
macdef SUN_FAMILY = $extval(usint, "AF_UNIX")
macdef SUN_BYTES = $extval(uint, "sizeof(struct sockaddr_un)")
macdef SOCK_STREAM = $extval(int, "SOCK_STREAM")
macdef MSG_NOSIGNAL = $extval(int, "MSG_NOSIGNAL")
macdef MSG_CTRUNC = $extval(int, "MSG_CTRUNC")
macdef RIGHTS_LEN = $extval(size_t, "CMSG_LEN(sizeof(int))")
macdef RIGHTS_LEVEL = $extval(int, "SOL_SOCKET")
macdef RIGHTS_TYPE = $extval(int, "SCM_RIGHTS")
macdef EVENTS_IN = $extval(sint, "POLLIN")
macdef EVENTS_OUT = $extval(sint, "POLLOUT")
macdef EVENTS_NONE = $extval(sint, "0")
macdef SHM_FLAGS = $extval(int, "(O_RDWR | O_CREAT | O_EXCL)")
macdef SHM_MODE = $extval(uint, "0600")
macdef MAP_READ = $extval(int, "PROT_READ")
macdef MAP_RW = $extval(int, "(PROT_READ | PROT_WRITE)")
macdef MAP_COPY = $extval(int, "MAP_PRIVATE")
macdef MAP_BOTH = $extval(int, "MAP_SHARED")

absvt@ype FdAt(i:int) = int
vtypedef Fd = [i:nat] FdAt(i)
vtypedef FdSlot = [i:int | ~1 <= i] FdAt(i)

fun fd_ok{i:int}(f: !FdAt(i)):<> bool(i >= 0) = "mac#atspre_g1int_isgtez_int"
fun fd_none{i:int | i < 0}(f: FdAt(i)):<> bool(i < 0) = "mac#atspre_g1int_isltz_int"
// Bos yer: yalniz ~1'den dogar.
fun fd_absent(x: int(~1)):<> FdAt(~1) = "mac#atspre_g1int2int_int_int"
fun c_close{i:nat}(f: FdAt(i)):<!exn,!ref,!wrt> int = "mac#close"

// --- Soket ---
typedef SockAddr = $extype_struct "struct sockaddr_un" of { sun_family = usint, sun_path = @[char][108] }
// Adres `struct sockaddr *` bekleyen baglantiya gorunumuyle birlikte ham adres olarak gider.
fun c_socket(domain: int, kind: int, proto: int):<!exn,!ref,!wrt> FdSlot = "mac#socket"
fun c_connect{i:nat}{l:addr}(
    pf: !SockAddr @ l | f: !FdAt(i), p: ptr(l), n: uint
):<!exn,!ref,!wrt> int = "mac#connect"

// poll: tek tanitici; revents cagridan sonra okunur.
typedef PollFd(i:int) = $extype_struct "struct pollfd" of { fd = int(i), events = sint, revents = sint }
fun fd_num{i:int}(f: !FdAt(i)):<> int(i) = "mac#atspre_g1int2int_int_int"
fun c_poll{i:nat}(
    cio: !WIN_IO(0) | p: &PollFd(i), n: ulint(1), ms: natLte(1000)
):<!exn,!ref,!wrt> int = "mac#poll"

// Gonderilen ve alinan parca: iov_len parcanin boyudur (tipte), adres parcanin gorunumuyle ayni adrestir.
typedef Iov(l:addr, n:int) = $extype_struct "struct iovec" of { iov_base = ptr(l), iov_len = size_t(n) }
typedef MsgHdr(lv:addr, lc:addr, c:int) = $extype_struct "struct msghdr" of {
    msg_name = ptr(null), msg_namelen = uint(0), msg_iov = ptr(lv), msg_iovlen = size_t(1),
    msg_control = ptr(lc), msg_controllen = size_t(c), msg_flags = int
}
// Cagridan sonra: cekirdek msg_controllen ve msg_flags'i yazmistir.
typedef MsgGot(lv:addr, lc:addr) = $extype_struct "struct msghdr" of {
    msg_name = ptr(null), msg_namelen = uint, msg_iov = ptr(lv), msg_iovlen = size_t(1),
    msg_control = ptr(lc), msg_controllen = size_t, msg_flags = int
}
typedef CmsgHdr = $extype_struct "struct cmsghdr" of { cmsg_len = size_t, cmsg_level = int, cmsg_type = int }

// Alma: tanitici yerleri ~1 ile dolu verilir ("yok" oldugu tiptedir), cekirdek gelenleri dizinin basina yazar. Donuste her yer
// sahipli bir FdSlot'tur: hepsi alinmadan ve yerleri ~1 yapilmadan degiskenin kapsami kapanmaz (sizinti derleme hatasi).
// GUVENILEN (recvmsg(2)): SCM_RIGHTS verisi yalniz yeni acilmis tanitici tasir; bu sokette baska yardimci veri istenmez.
#define RIGHTS_N 28
typedef RightsNone = $extype_struct "struct { struct cmsghdr h; int fd[28]; }" of { h = CmsgHdr, fd = @[int(~1)][28] }
vtypedef RightsGot = $extype_struct "struct { struct cmsghdr h; int fd[28]; }" of { h = CmsgHdr, fd = @[FdSlot][28] }
#define RIGHTS_BYTES 128
fun c_recvmsg{i:nat}{lb,lv,lc:addr}{n:pos}(
    cio: !WIN_IO(0), pb: !array_v(Byte, lb, n), pv: !Iov(lb, n) @ lv, pc: !RightsNone @ lc >> RightsGot @ lc |
    f: !FdAt(i), m: &MsgHdr(lv, lc, RIGHTS_BYTES) >> MsgGot(lv, lc), flags: int
):<!exn,!ref,!wrt> [k:int | ~1 <= k; k <= n] ssize_t(k) = "mac#recvmsg"

// Gonderme: yardimci veri yok (adres NULL, boy 0) ya da tek tanitici (cekirdek kopyasini alir; cagiran j'yi odunc tutar).
typedef RightsOne(j:int) = $extype_struct "struct { struct cmsghdr h; int fd; int pad; }" of { h = CmsgHdr, fd = int(j), pad = int }
#define RIGHTS_ONE_BYTES 24
fun c_sendmsg{i:nat}{lb,lv:addr}{n:pos}(
    cio: !WIN_IO(0), pb: !array_v(Byte, lb, n), pv: !Iov(lb, n) @ lv |
    f: !FdAt(i), m: &MsgHdr(lv, null, 0), flags: int
):<!exn,!ref,!wrt> [k:int | ~1 <= k; k <= n] ssize_t(k) = "mac#sendmsg"
fun c_sendmsg_fd{i,j:nat}{lb,lv,lc:addr}{n:pos}(
    cio: !WIN_IO(0), pb: !array_v(Byte, lb, n), pv: !Iov(lb, n) @ lv, pc: !RightsOne(j) @ lc |
    f: !FdAt(i), m: &MsgHdr(lv, lc, RIGHTS_ONE_BYTES), flags: int
):<!exn,!ref,!wrt> [k:int | ~1 <= k; k <= n] ssize_t(k) = "mac#sendmsg"

// --- Paylasilan bellek ---
fun c_shm_open{n:int}(
    cio: !WIN_IO(0) | name: !Text(n), flags: int, mode: uint
):<!exn,!ref,!wrt> FdSlot = "mac#shm_open"
fun c_shm_unlink{n:int}(cio: !WIN_IO(0) | name: !Text(n)):<!exn,!ref,!wrt> int = "mac#shm_unlink"
// FILE_SIZE(i, r, s): i taniticisi icin dosya cagrisi r dondurdu; r = 0 ise dosyada en az s bayt vardir. Butun eslemeler r = 0 ve
// boy <= s ister: dosyanin otesini eslemek (dokununca SIGBUS) derlenmez. Kaniti yalniz posix_fallocate (kendi dosyamiz: yeri ayrilmistir)
// ve fstat (disaridan gelen dosya: boyu olculmustur) verir.
// GUVENILEN: dosya kanittan sonra kisaltilmaz (bilesimci paylastigi dosyayi, biz de kendimizinkini kisaltmayiz).
absprop FILE_SIZE(i:int, r:int, s:int)
// Yer gercekten ayrilir: sonraki yazmalar yer yoklugundan cokemez. Donus 0 ya da hata kodu (errno degil).
fun c_posix_fallocate{i:nat}{n:pos}(
    cio: !WIN_IO(0) | f: !FdAt(i), ofs: lint(0), len: lint(n)
):<!exn,!ref,!wrt> [r:int] (FILE_SIZE(i, r, n) | int(r)) = "mac#posix_fallocate"
// st_size cagridan once yazilidir (FileStat0): basarisiz cagridan sonra da tanimlidir.
typedef FileStat0 = $extype_struct "struct stat" of { st_size = lint }
typedef FileStat(s:int) = $extype_struct "struct stat" of { st_size = lint(s) }
fun c_fstat{i:nat}(
    cio: !WIN_IO(0) | f: !FdAt(i), st: &FileStat0 >> FileStat(s)
):<!exn,!ref,!wrt> #[r,s:int] (FILE_SIZE(i, r, s) | int(r)) = "mac#fstat"
fun c_getpid():<!exn,!ref,!wrt> int = "mac#getpid"

// mmap'in hata degeri NULL degil MAP_FAILED'dir: map_failed o adresin statik adidir. Donen adres ona esit degilse esleme (dizi
// gorunumu + birakma borcu) vardir, esitse YOKTUR; karsilastirilmadan kullanmak derleme hatasidir.
stacst map_failed : addr
absview unmap_v(l:addr, n:int)
viewdef shm_v(l:addr, n:int) = @(array_v(Byte, l, n), unmap_v(l, n))
macdef MAP_FAILED = $extval(ptr(map_failed), "MAP_FAILED")
fun c_mmap{i:nat}{n:pos}{s:int | n <= s}(
    has: FILE_SIZE(i, 0, s), cio: !WIN_IO(0) | at: ptr(null), n: size_t(n), prot: int, flags: int, f: !FdAt(i), ofs: lint(0)
):<!exn,!ref,!wrt> [l:addr] (option_v(shm_v(l, n), l != map_failed) | ptr(l)) = "mac#mmap"
fun c_munmap{l:addr}{n:pos}(
    cio: !WIN_IO(0), pf: shm_v(l, n) | p: ptr(l), n: size_t(n)
):<!exn,!ref,!wrt> int = "mac#munmap"

// Yeni acilmis, posix_fallocate ile ayrilmis nesnenin yazilabilir eslemesi: butun baytlari sifirdir (POSIX), sifir baytlar da
// gecerli siyah pikseldir (win/image_box.sats WinPixelI(0, 0, 0)): dizi dogrudan piksel tipiyle dogar. Boy 4 n bayttir.
viewdef px_map_v(l:addr, n:int) = @(array_v(WinPixel, l, n), unmap_v(l, 4 * n))
fun c_mmap_px{i:nat}{n:pos}{s:int | 4 * n <= s}(
    has: FILE_SIZE(i, 0, s), cio: !WIN_IO(0) | at: ptr(null), bytes: size_t(4 * n), prot: int, flags: int, f: !FdAt(i), ofs: lint(0)
):<!exn,!ref,!wrt> [l:addr] (option_v(px_map_v(l, n), l != map_failed) | ptr(l)) = "mac#mmap"
fun c_munmap_px{l:addr}{n:pos}(
    cio: !WIN_IO(0), pf: px_map_v(l, n) | p: ptr(l), bytes: size_t(4 * n)
):<!exn,!ref,!wrt> int = "mac#munmap"
