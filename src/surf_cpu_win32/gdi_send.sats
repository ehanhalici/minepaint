// src/surf_cpu_win32/gdi_send.sats
// Bellekteki goruntunun (win/image_box.sats) iki dikdortgeni pencerede ayni yere gonderilir.
staload "sys/capability.sats"
staload "win/image_box.sats"
staload "win_win32/hwnd.sats"
staload "gfx_cpu/frame_pure.sats"
staload "surf_cpu_win32/gdi_pure.sats"

// Dikdortgenler goruntuye kirpilir; bos olan gonderilmez, ikisi de bossa Windows'a hic sorulmaz. Aygit baglami bir kez alinir.
fun gdi_send{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:pos | n <= IMAGE_N}(
    cio: !WIN_IO(0) | win: HwndTry,
    px: !ImagePx(n),
    d: ImageDim(w, h, n),
    a: Clip,
    b: Clip
):<!exn,!ref,!wrt> SendFate = "ext#gdi_send"
