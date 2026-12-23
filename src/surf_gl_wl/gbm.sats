// src/surf_gl_wl/gbm.sats
// GBM sinir yuzu (ekran karti tamponlari): `gbm_*` bildirimleri YALNIZ burada. Kaynaklar dogrusal gorunumlerdir (`assume` yok:
// kurucular C'nin kendisidir) ve her gorunum kendisine bagli kaynaklarin sayisini tasir: once bagli olan birakilmadan ana kaynak
// birakilamaz (derleme hatasi).
//   dev_v(l, i, n)      acik aygit; i odunc alinan tanitici, n: ondan acilmis GBM yuzeyi + EGL ekrani
//   gsurf_v(s, l, k, e) l aygitinin yuzeyi; k: kilitli kare, e: uzerinde EGL yuzeyi var (0/1)
//   bo_v(b, s)          s yuzeyinden kilitlenmis kare
// Kare sirasi da tiptedir: bos tampon var (swap_v) + cizim bitti (drawn_v) -> takas (front_v) ->
// takas bitti (ready_v) -> kilit (bo_v) -> birakma.
staload "sys/capability.sats"
staload "win_wl/wire_pure.sats"
staload "win_wl/posix.sats"
staload "win_wl/gpu_pure.sats"
staload "surf_gl_wl/gpu_line_pure.sats"

macdef GBM_XRGB8888 = $extval(uint, "GBM_FORMAT_XRGB8888")
macdef GBM_RENDERING = $extval(uint, "GBM_BO_USE_RENDERING")
macdef DIR_FLAGS = $extval(int, "(O_RDONLY | O_DIRECTORY | O_CLOEXEC)")
macdef NODE_FLAGS = $extval(int, "(O_RDWR | O_CLOEXEC)")
staload "sys/buf.sats"

// Aygit dosyasi: aygit yasadikca tanitici ona oduncludur (FdLent kapatilamaz); aygit yikilinca donen fd_back_v kapatmaya izin verir.
fun c_open{n:int}(cio: !WIN_IO(0) | name: !Text(n), flags: int):<!exn,!ref,!wrt> FdSlot = "mac#open"
absvt@ype FdLent(i:int) = int
absview fd_back_v(i:int)
fun c_close_lent{i:nat}(pf: fd_back_v(i) | f: FdLent(i)):<!exn,!ref,!wrt> int = "mac#close"

// Aygiti acik kalan tanitici da acik kalir (egl.sats gpu_abandon).
fun fd_keep{i:int}(f: FdLent(i)):<> int(i) = "mac#atspre_g1int2int_int_int"

absview dev_v(l:addr, i:int, n:int)
fun gbm_create_device{i:nat}(
    cio: !WIN_IO(0) | f: !FdAt(i) >> FdLent(i)
):<!exn,!ref,!wrt> [l:agez] (dev_v(l, i, 0) | ptr(l)) = "mac#gbm_create_device"
fun gbm_device_destroy{l:agz}{i:int}(
    cio: !WIN_IO(0), pd: dev_v(l, i, 0) | d: ptr(l)
):<!exn,!ref,!wrt> (fd_back_v(i) | void) = "mac#gbm_device_destroy"
// NULL aygit: kaynak yoktur, tanitici geri gelir.
fun dev_drop_null{l:addr | l <= null}{i:int}(pd: dev_v(l, i, 0) | d: ptr(l)):<> (fd_back_v(i) | bool(l <= null)) = "mac#atspre_ptr_is_null"
// Bicim + duzen ciftinin duzlem sayisi; aygit onu ayiramiyorsa -1.
fun gbm_device_get_format_modifier_plane_count{l:agz}{i,n:int}(
    cio: !WIN_IO(0), pd: !dev_v(l, i, n) | d: ptr(l), format: uint, modifier: ulint
):<!exn,!ref,!wrt> int = "mac#gbm_device_get_format_modifier_plane_count"

absview gsurf_v(s:addr, l:addr, k:int, e:int)
// Aygitin yeni bagli sayisi: kaynak dogduysa (p > null) bir fazla.
stadef born(p:addr, n:int, m:int) = (p > null && m == n + 1) || (p <= null && m == n)
fun gbm_surface_create_with_modifiers2{l:agz}{i,n:int}{c:pos | c <= MOD_N}(
    cio: !WIN_IO(0), pd: !dev_v(l, i, n) >> dev_v(l, i, m) |
    d: ptr(l), w: Word, h: Word, format: uint, mods: &(@[ulint][MOD_N]), count: uint(c), flags: uint
):<!exn,!ref,!wrt> #[s:agez;m:int | born(s, n, m)] (option_v(gsurf_v(s, l, 0, 0), s > null) | ptr(s)) = "mac#gbm_surface_create_with_modifiers2"
// Duzeni surucu secer (bilesimci yalniz DRM_FORMAT_MOD_INVALID bildirdiyse).
fun gbm_surface_create{l:agz}{i,n:int}(
    cio: !WIN_IO(0), pd: !dev_v(l, i, n) >> dev_v(l, i, m) |
    d: ptr(l), w: Word, h: Word, format: uint, flags: uint
):<!exn,!ref,!wrt> #[s:agez;m:int | born(s, n, m)] (option_v(gsurf_v(s, l, 0, 0), s > null) | ptr(s)) = "mac#gbm_surface_create"
fun gbm_surface_destroy{s,l:agz}{i,n:int}(
    cio: !WIN_IO(0), pd: !dev_v(l, i, n) >> dev_v(l, i, n - 1), ps: gsurf_v(s, l, 0, 0) | s: ptr(s)
):<!exn,!ref,!wrt> void = "mac#gbm_surface_destroy"

absview swap_v(s:addr)
absview front_v(s:addr)
absview ready_v(s:addr)
absview bo_v(b:addr, s:addr)
// r != 0: takas icin bos tampon var. Izin tek takasliktir.
fun gbm_surface_has_free_buffers{s:agz}{l:addr}{k:int}(
    cio: !WIN_IO(0), ps: !gsurf_v(s, l, k, 1) | s: ptr(s)
):<!exn,!ref,!wrt> [r:int] (option_v(swap_v(s), r != 0) | int(r)) = "mac#gbm_surface_has_free_buffers"
fun gbm_surface_lock_front_buffer{s:agz}{l:addr}{k:int}(
    cio: !WIN_IO(0), ps: !gsurf_v(s, l, k, 1) >> gsurf_v(s, l, m, 1), pf: ready_v(s) | s: ptr(s)
):<!exn,!ref,!wrt> #[b:agez;m:int | born(b, k, m)] (option_v(bo_v(b, s), b > null) | ptr(b)) = "mac#gbm_surface_lock_front_buffer"
fun gbm_surface_release_buffer{s,b:agz}{l:addr}{k:int}(
    cio: !WIN_IO(0), ps: !gsurf_v(s, l, k, 1) >> gsurf_v(s, l, k - 1, 1), pb: bo_v(b, s) | s: ptr(s), b: ptr(b)
):<!exn,!ref,!wrt> void = "mac#gbm_surface_release_buffer"

fun gbm_bo_get_fd{b:agz}{s:addr}(cio: !WIN_IO(0), pb: !bo_v(b, s) | b: ptr(b)):<!exn,!ref,!wrt> FdSlot = "mac#gbm_bo_get_fd"
fun gbm_bo_get_plane_count{b:agz}{s:addr}(pb: !bo_v(b, s) | b: ptr(b)):<> int = "mac#gbm_bo_get_plane_count"
fun gbm_bo_get_stride{b:agz}{s:addr}(pb: !bo_v(b, s) | b: ptr(b)):<> Word = "mac#gbm_bo_get_stride"
fun gbm_bo_get_offset{b:agz}{s:addr}(pb: !bo_v(b, s) | b: ptr(b), plane: int(0)):<> Word = "mac#gbm_bo_get_offset"
fun gbm_bo_get_modifier{b:agz}{s:addr}(pb: !bo_v(b, s) | b: ptr(b)):<> Mod = "mac#gbm_bo_get_modifier"
