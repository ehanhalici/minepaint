// src/win_wl/frame_link.sats
// Cizim yuzeylerinin (surf_*_wl) baglantiyla isi: tampon duyurma, kare gonderme, ekran karti bilgisi. Kutu acilir, saf adim
// (win_wl/wl_pure.sats) cagrilir, kutu kapanir; kare hemen gonderilir, gonderim hatasini sonraki tur loglar (pump.dats).
staload "sys/capability.sats"
staload "win/image_box.sats"
staload "win_wl/posix.sats"
staload "win_wl/gpu_pure.sats"
staload "win_wl/wl_pure.sats"
staload "win_state.sats"

fun link_busy(c: !WinLinkState, k: Slot):<> bool = "ext#wl_link_busy"          // tampon bilesimcide
fun link_live(c: !WinLinkState):<> bool = "ext#wl_link_live"                   // baglanti kopmadi
fun link_pending(c: !WinLinkState):<> bool = "ext#wl_link_pending"             // onaylanmamis configure var
fun link_size(c: !WinLinkState):<> Size = "ext#wl_link_size"                   // pencerenin fiziksel boyutu
fun link_drop(c: !WinLinkState, k: Slot):<!wrt> void = "ext#wl_link_drop"
// Tampon istegi ve taniticisi ayni gonderimle gider. false: tampon duyurulamadi.
fun link_shm{j:nat}{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:pos | n <= IMAGE_N}(
    cio: !WIN_IO(0) | c: !WinLinkState, k: Slot, g: !FdAt(j), d: ImageDim(w, h, n)
):<!exn,!ref,!wrt> bool = "ext#wl_link_shm"
fun link_dma{j:nat}(
    cio: !WIN_IO(0) | c: !WinLinkState, k: Slot, g: !FdAt(j), b: DmaBuf
):<!exn,!ref,!wrt> bool = "ext#wl_link_dma"
fun link_commit(
    cio: !WIN_IO(0) | c: !WinLinkState, k: Slot, img: Size, a: Dmg, b: Dmg
):<!exn,!ref,!wrt> bool = "ext#wl_link_commit"

// Ekran karti: geri bildirim istenir (false: linux-dmabuf 4 yok); sonucu link_settle(GoalGpu) sonrasi okunur.
fun link_gpu_ask(c: !WinLinkState):<!wrt> bool = "ext#wl_link_gpu_ask"
fun link_gpu(c: !WinLinkState):<> GpuRec = "ext#wl_link_gpu"
fun link_mod(c: !WinLinkState, i: natLt(MOD_N)):<> ModEnt = "ext#wl_link_mod"
