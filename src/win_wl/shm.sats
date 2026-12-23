// src/win_wl/shm.sats
// Bilesimciyle paylasilan bellek: adsiz (acilir acilmaz silinen) POSIX paylasilan bellek nesnesi. Yer posix_fallocate ile
// gercekten ayrilir: yer yoksa sonuc tipli rettir, sonraki yazmalar SIGBUS ile cokmez.
staload "sys/capability.sats"
staload "sys/buf.sats"
staload "sys/mem_io.sats"
staload "win/image_box.sats"
staload "win_wl/posix.sats"

// Sonuc duz bir degerdir (kutu yok: kosarken bellek yalniz cekirdekten istenir ve reddi tiptedir). b = true: tanitici acik ve n
// piksellik esleme vardir; b = false: hicbiri yoktur. Tanitici bilesimciye gonderilene kadar aciktir (sock_send_fd).
vtypedef ShmGot(n:int) = [b:bool][i:int | (b && i >= 0) || (~b && i == ~1)][l:addr] @(
    option_v(px_map_v(l, n), b) | bool(b), FdAt(i), ptr(l), size_t(4 * n)
)
// name: nesne adinin yazildigi tampon (acilista bir kez ayrilir).
#define SHM_NAME_CAP 40
fun shm_make{n:pos | n <= IMAGE_N}(
    mio: !MEM_IO, cio: !WIN_IO(0) | name: !Text(SHM_NAME_CAP), n: int(n)
):<!exn,!ref,!wrt> ShmGot(n) = "ext#wl_shm_make"
// Yalniz nesne: bytes baytlik, sifirli, adsiz. "Yok": acilamadi ya da yer ayrilamadi.
// Acik nesnede yer ayrilmistir (HasBytes): esleyen bu kaniti verir.
dataprop FILE_HAS(int, int) =
    | {i:nat}{m:int} HasBytes(i, m) of FILE_SIZE(i, 0, m)
    | {m:int} HasNone(~1, m)
fun shm_object{m:pos}(
    mio: !MEM_IO, cio: !WIN_IO(0) | name: !Text(SHM_NAME_CAP), bytes: lint(m)
):<!exn,!ref,!wrt> [i:int | ~1 <= i] (FILE_HAS(i, m) | FdAt(i)) = "ext#wl_shm_object"
fun shm_unmap{l:addr}{n:pos}(
    cio: !WIN_IO(0), pf: px_map_v(l, n) | p: ptr(l), b: size_t(4 * n)
):<!exn,!ref,!wrt> void = "ext#wl_shm_unmap"
