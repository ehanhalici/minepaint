// src/surf_cpu_wl/surf_state.sats
// CPU cizimi + Wayland: cizim yuzeyi bilesimciyle paylasilan ekran tamponlaridir (gfx/gfx_win.sats GfxWin).
staload "sys/buf.sats"
staload "win/image_box.sats"
staload "gfx_cpu/frame_pure.sats"
staload "win_wl/posix.sats"
staload "win_wl/shm.sats"
staload "win_wl/wl_pure.sats"

// Bir yerin icerigi (duz deger). here = true: n = h w piksellik esleme vardir; stale: tamponun eksik bolgesi
// (surf_cpu_wl/slots_pure.sats).
vtypedef ShmBuf = [b:bool;w,h,n:pos;l:addr | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N] @(
    option_v(px_map_v(l, n), b) | bool(b), ImageDim(w, h, n), ptr(l), size_t(4 * n), Clip
)

// Yerin kutusu acilista bir kez ayrilir; kosarken yalniz ici degisir.
datavtype ShmSlot = SLOT of (ShmBuf)

// owed: son gonderilen kareden beri degisip gonderilemeyen bolge. short: yeni boyda bellek ayrilamadi ve bildirildi.
typedef Owed = @{owed = Clip, short = bool}
datavtype GfxSurface = WL_SURF of (arrayptr(ShmSlot, BUF_N), Text(SHM_NAME_CAP), Owed)
