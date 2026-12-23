// src/surf_cpu_wl/surf_cpu_wl.dats
// CPU ciziminin Wayland pencere yarisi (yuz: gfx/gfx_win.sats): paylasilan ekran tamponlari. Goruntunun yalniz degisen
// dikdortgenleri kopyalanir (yerlerin secimi ve eksik bolgeler: surf_cpu_wl/slots_pure.sats). Bilesimcideki tampona yazilmaz.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "gfx_cpu/blend_pure.hats"
staload "sys/capability.sats"
staload "sys/buf.sats"
staload "sys/log_io.sats"
staload "sys/mem_io.sats"
staload "win/image_box.sats"
staload "win/win.sats"
staload "win_wl/posix.sats"
staload "win_wl/sock.sats"
staload "win_wl/shm.sats"
staload "win_wl/wl_pure.sats"
staload "win_state.sats"
staload "gfx/gfx.sats"
staload "gfx/gfx_win.sats"
staload "gfx_cpu/frame_pure.sats"
staload "gfx_cpu/surf_pure.sats"
staload "gfx_cpu/scene_pure.sats"
staload "gfx_state.sats"
staload "surf_state.sats"
staload "surf_cpu_wl/slots_pure.sats"

vtypedef Bufs = arrayptr(ShmSlot, BUF_N)

// n = h w (kanitla).
fn dim_n{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:pos | n <= IMAGE_N}(d: ImageDim(w, h, n)):<> int(n) = let
    val @(pf | w, h) = d
in
    mul_bounded(pf | h, w)
end

// --- Yerler ---
fn buf_none():<> ShmBuf = @(None_v() | false, @(mul_make{1,1}() | 1, 1), the_null_ptr, i2sz(4), clip_none())

fn buf_free(cio: !WIN_IO(0) | b: ShmBuf):<!exn,!ref,!wrt> void = let
    val @(pf | here, d, p, n, _) = b
in
    if here then let
        prval Some_v(m) = pf
    in
        shm_unmap(cio, m | p, n)
    end else let
        prval None_v() = pf
    in
    end
end

fn slot_swap(s: !ShmSlot, b: ShmBuf):<!wrt> ShmBuf = let
    val+ @SLOT(x) = s
    val old = x
    val () = x := b
    prval () = fold@(s)
in
    old
end

// Yer k'nin icerigi alinir, yerine b konur.
fn buf_swap{k:nat | k < BUF_N}(bs: !Bufs, k: int(k), b: ShmBuf):<!wrt> ShmBuf = let
    val p = ptrcast(bs)
    prval pf = arrayptr_takeout(bs)
    prval @(at, back) = array_v_takeout{ShmSlot}{..}{BUF_N}{k}(pf)
    val q = ptr_add<ShmSlot>(p, k)
    val old = slot_swap(!q, b)
    prval () = arrayptr_addback(back(at) | bs)
in
    old
end

// --- Yasam dongusu ---
// Dizi yuruyusleri: yapilan onek (done) buyur, kalan (rest) kuculur; ozyineleme kuyruktadir.
fun slots_fill{l:addr}{n:nat | n <= BUF_N}{i:nat | i <= n} .<n-i>. (
    done: array_v(ShmSlot, l, i), rest: array_v(ShmSlot?, l + i * sizeof(ShmSlot), n - i) | p: ptr(l + i * sizeof(ShmSlot)), i: int(i), n: int(n)
):<!wrt> (array_v(ShmSlot, l, n) | void) =
    if i < n then let
        prval @(at, rest) = array_v_uncons(rest)
        val () = ptr_set<ShmSlot>(at | p, SLOT(buf_none()))
    in
        slots_fill(array_v_extend(done, at), rest | ptr_succ<ShmSlot>(p), i + 1, n)
    end else let
        prval () = array_v_unnil(rest)
    in
        (done | ())
    end

fn slot_drop(cio: !WIN_IO(0) | s: ShmSlot):<!exn,!ref,!wrt> void = let
    val+ ~SLOT(b) = s
in
    buf_free(cio | b)
end

fun slots_drop{l:addr}{n:nat | n <= BUF_N}{i:nat | i <= n} .<n-i>. (
    cio: !WIN_IO(0), done: array_v(ShmSlot?, l, i), rest: array_v(ShmSlot, l + i * sizeof(ShmSlot), n - i) |
    p: ptr(l + i * sizeof(ShmSlot)), i: int(i), n: int(n)
):<!exn,!ref,!wrt> (array_v(ShmSlot?, l, n) | void) =
    if i < n then let
        prval @(at, rest) = array_v_uncons(rest)
        val () = slot_drop(cio | ptr_get<ShmSlot>(at | p))
    in
        slots_drop(cio, array_v_extend(done, at), rest | ptr_succ<ShmSlot>(p), i + 1, n)
    end else let
        prval () = array_v_unnil(rest)
    in
        (done | ())
    end

fn slots_new():<!wrt> Bufs = let
    val (pf, pfm | p) = array_ptr_alloc<ShmSlot>(i2sz(BUF_N))
    val (pf | ()) = slots_fill(array_v_nil(), pf | p, 0, BUF_N)
in
    arrayptr_encode(pf, pfm | p)
end

fn slots_free{l:addr}(cio: !WIN_IO(0) | bs: arrayptr(ShmSlot, l, BUF_N)):<!exn,!ref,!wrt> void = let
    val p = ptrcast(bs)
    prval pf = arrayptr_takeout(bs)
    val (pf | ()) = slots_drop(cio, array_v_nil(), pf | p, 0, BUF_N)
    prval () = arrayptr_addback(pf | bs)
in
    arrayptr_free(bs)
end

implement gfx_win_config(logio | l) = Some_vt(WL_CFG())

// Tamponlar ilk karede, goruntunun boyuyla kurulur (gfx_win_fit).
implement gfx_win_open(logio, cio | l, cfg, id) =
    Some_vt(WL_SURF(slots_new(), text_new(SHM_NAME_CAP), @{owed = clip_none(), short = false}))

implement gfx_win_close(logio, cio | l, w) = let
    val+ ~WL_SURF(bs, name, _) = w
    val () = slots_free(cio | bs)
in
    text_free(name)
end

// --- Bilesimci tarafi: kutu acilir, saf adim cagrilir, kutu kapanir ---
fn link_busy(c: !WinConn, k: Slot):<> bool = let
    val+ @WL_LINK(_, _, r) = c
    val b = wl_slot_busy(r, k)
    prval () = fold@(c)
in
    b
end

fn link_pending(c: !WinConn):<> bool = let
    val+ @WL_LINK(_, _, r) = c
    val b = r.cfg.pend
    prval () = fold@(c)
in
    b
end

fn link_drop(c: !WinConn, k: Slot):<!wrt> void = let
    val+ @WL_LINK(_, _, r) = c
    val () = wl_drop_buffer(r, k)
    prval () = fold@(c)
in
end

// Havuz istegi ve taniticisi ayni gonderimle gider.
fn link_attach{j:nat}{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:pos | n <= IMAGE_N}(
    cio: !WIN_IO(0) | c: !WinConn, k: Slot, g: !FdAt(j), d: ImageDim(w, h, n)
):<!exn,!ref,!wrt> bool = let
    val+ @WL_LINK(f, _, r) = c
    val asked = wl_shm_buffer(r, k, d)
    val sent = (if asked then sock_send_fd(cio | f, g, r) else IoLost()): IoFate
    prval () = fold@(c)
in
    case+ sent of
    | IoMoved() => true
    | IoNone() => false
    | IoLost() => false
end

// Kare hemen gonderilir; gonderim hatasini sonraki tur loglar (win_wl/pump.dats).
fn link_commit(cio: !WIN_IO(0) | c: !WinConn, k: Slot, img: Size, a: Dmg, b: Dmg):<!exn,!ref,!wrt> bool = let
    val+ @WL_LINK(f, _, r) = c
    val ok = wl_commit(r, k, img, a, b)
    val sent = sock_send(cio | f, r, 0)
    prval () = fold@(c)
in
    case+ sent of
    | IoMoved() => ok
    | IoNone() => ok
    | IoLost() => false
end

// --- Yerlerin durumu ---
fn slot_look{w,h,n:int}(s: !ShmSlot, d: ImageDim(w, h, n)):<!wrt> @(bool, bool) = let
    val+ @SLOT(x) = s
    val @(pf | here, e, p, z, c) = x
    val same = dim_same(e, d)
    val () = x := @(pf | here, e, p, z, c)
    prval () = fold@(s)
in
    @(here, same)
end

fn use_of{k:nat | k < BUF_N}{w,h,n:int}(bs: !Bufs, c: !WinConn, k: int(k), d: ImageDim(w, h, n)):<!wrt> SlotUse = let
    val p = ptrcast(bs)
    prval pf = arrayptr_takeout(bs)
    prval @(at, back) = array_v_takeout{ShmSlot}{..}{BUF_N}{k}(pf)
    val q = ptr_add<ShmSlot>(p, k)
    val @(here, same) = slot_look(!q, d)
    prval () = arrayptr_addback(back(at) | bs)
in
    slot_use(here, same, link_busy(c, k))
end

fun uses_fill{k:nat | k <= BUF_N}{w,h,n:int} .<BUF_N-k>. (
    bs: !Bufs, c: !WinConn, d: ImageDim(w, h, n), u: &Uses, k: int(k)
):<!wrt> void =
    if k < BUF_N then let
        val () = u.[k] := use_of(bs, c, k, d)
    in
        uses_fill(bs, c, d, u, k + 1)
    end else
        ()

// Eski boydaki bos tamponlar birakilir.
fn slot_retire{k:nat | k < BUF_N}(cio: !WIN_IO(0) | bs: !Bufs, c: !WinConn, k: int(k), u: SlotUse):<!exn,!ref,!wrt> void =
    case+ u of
    | UseOld() => let
            val () = link_drop(c, k)
        in
            buf_free(cio | buf_swap(bs, k, buf_none()))
        end
    | UseEmpty() => ()
    | UseReady() => ()
    | UseHeld() => ()
    | UseOldHeld() => ()

fun slots_retire{k:nat | k <= BUF_N}{w,h,n:int} .<BUF_N-k>. (
    cio: !WIN_IO(0) | bs: !Bufs, c: !WinConn, d: ImageDim(w, h, n), k: int(k)
):<!exn,!ref,!wrt> void =
    if k < BUF_N then let
        val () = slot_retire(cio | bs, c, k, use_of(bs, c, k, d))
    in
        slots_retire(cio | bs, c, d, k + 1)
    end else
        ()

// Kosarken bellek ISTEYEN islev (MEM_IO): n piksellik paylasilan tampon. false: ayrilamadi (hicbir sey degismedi).
fn slot_make{k:nat | k < BUF_N}{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:pos | n <= IMAGE_N}(
    mio: !MEM_IO, cio: !WIN_IO(0) | bs: !Bufs, name: !Text(SHM_NAME_CAP), c: !WinConn, k: int(k), d: ImageDim(w, h, n)
):<!exn,!ref,!wrt> bool = let
    val @(pf | ok, f, p, z) = shm_make(mio, cio | name, dim_n(d))
in
    if ok then let
        val sent = link_attach(cio | c, k, f, d)
        val () = fd_drop(f)
    in
        if sent then let
            val () = buf_free(cio | buf_swap(bs, k, @(pf | true, d, p, z, clip_full(d))))
        in
            true
        end else let
            prval Some_v(m) = pf
            val () = shm_unmap(cio, m | p, z)
        in
            false
        end
    end else let
        prval None_v() = pf
        val () = fd_drop(f)
    in
        false
    end
end

fn report_short(logio: !LOG_IO | o: &Owed, ok: bool):<!exn,!ref,!wrt> void =
    if ok then
        o.short := false
    else if o.short then
        ()
    else let
        val () = o.short := true
    in
        log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"wl_buffer\",\"status\":\"failed\",\"reason\":\"shared_memory\",\"fallback\":\"keep_old_frame\"}"
        )
    end

fn slot_grow{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:pos | n <= IMAGE_N}(
    mio: !MEM_IO, cio: !WIN_IO(0), logio: !LOG_IO | bs: !Bufs, name: !Text(SHM_NAME_CAP), o: &Owed, c: !WinConn, d: ImageDim(w, h, n)
):<!exn,!ref,!wrt> void = let
    var u: Uses
    val () = array_initize_elt<SlotUse>(u, i2sz(BUF_N), UseEmpty())
    val () = uses_fill(bs, c, d, u, 0)
    val k = slot_to_make(u)
in
    if slot_real(k) then report_short(logio | o, slot_make(mio, cio | bs, name, c, k, d)) else ()
end

implement gfx_win_fit(mio, gio, cio, logio | c, s, w, h, g) = let
    val fate = gfx_resize(mio, gio | w, h, g)
    val+ @WL_SURF(bs, name, o) = s
    val+ @GFX_BOX(r) = g
    val+ @SURF(d, frame, dock) = r.surf
    val () = slots_retire(cio | bs, c, d, 0)
    val () = slot_grow(mio, cio, logio | bs, name, o, c, d)
    prval () = fold@(r.surf)
    prval () = fold@(g)
    prval () = fold@(s)
in
    fate
end

// --- Sunma ---
fn copy_clip{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{l:addr}{n:pos | n <= IMAGE_N}(
    pf: !array_v(WinPixel, l, n) | p: ptr(l), src: !ImagePx(n), d: ImageDim(w, h, n), c: Clip
):<!wrt> void = let
    val (pfn | a) = arrayptr_objectify(pf | p)
    val () = rect_copy(a, src, d, c)
    val (pf1 | _) = arrayptr_unobjectify(pfn | a)
    prval () = pf := pf1
in
end

// Donus: kopyadan sonra kalan eksik bolge. Boylar ayni degilse kopya tipte yapilamaz ve hicbir eksik kapanmaz.
fn slot_copy{v,g:pos | v <= IMAGE_SIDE; g <= IMAGE_SIDE}{m:pos | m <= IMAGE_N}{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:pos | n <= IMAGE_N}{l:addr}(
    pf: !array_v(WinPixel, l, m) | p: ptr(l), e: ImageDim(v, g, m), src: !ImagePx(n), d: ImageDim(w, h, n), c: Clip, a: Clip, b: Clip
):<!wrt> Clip =
    if dim_same(e, d) then let
        val @(pe | _, _) = e
        val @(pd | _, _) = d
        prval () = mul_isfun(pe, pd)
        val () = copy_clip(pf | p, src, d, c)
        val () = copy_clip(pf | p, src, d, a)
        val () = copy_clip(pf | p, src, d, b)
    in
        slot_missing(c, a, b, true)
    end else
        slot_missing(c, a, b, false)

// Yerin bu karedeki isi: hedef tampona eksigi ve karenin iki dikdortgeni kopyalanir; oteki tamponlarin eksigine karenin
// degisimi eklenir. to = true yalniz bilesimcide olmayan, dogru boydaki yerdir (slot_ready).
fn slot_update{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:pos | n <= IMAGE_N}(
    s: !ShmSlot, src: !ImagePx(n), d: ImageDim(w, h, n), a: Clip, b: Clip, to: bool
):<!wrt> void = let
    val+ @SLOT(x) = s
    val @(pf | here, e, p, z, c) = x
in
    if here * to then let
        prval Some_v(@(px, um)) = pf
        val left = slot_copy(px | p, e, src, d, c, a, b)
        val () = x := @(Some_v(@(px, um)) | true, e, p, z, left)
        prval () = fold@(s)
    in
    end else let
        val () = x := @(pf | here, e, p, z, slot_missing(c, a, b, false))
        prval () = fold@(s)
    in
    end
end

fun slots_update{k:nat | k <= BUF_N}{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:pos | n <= IMAGE_N} .<BUF_N-k>. (
    bs: !Bufs, src: !ImagePx(n), d: ImageDim(w, h, n), a: Clip, b: Clip, to: natLte(BUF_N), k: int(k)
):<!wrt> void =
    if k < BUF_N then let
        val p = ptrcast(bs)
        prval pf = arrayptr_takeout(bs)
        prval @(at, back) = array_v_takeout{ShmSlot}{..}{BUF_N}{k}(pf)
        val q = ptr_add<ShmSlot>(p, k)
        val () = slot_update(!q, src, d, a, b, k = to)
        prval () = arrayptr_addback(back(at) | bs)
    in
        slots_update(bs, src, d, a, b, to, k + 1)
    end else
        ()

fn img_size{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:int}(d: ImageDim(w, h, n)):<> Size = let
    val @(_ | w, h) = d
in
    @{w = w, h = h}
end

fn frame_send{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:pos | n <= IMAGE_N}(
    cio: !WIN_IO(0) | bs: !Bufs, o: &Owed, c: !WinConn, src: !ImagePx(n), d: ImageDim(w, h, n), a: Clip, b: Clip
):<!exn,!ref,!wrt> void = let
    var u: Uses
    val () = array_initize_elt<SlotUse>(u, i2sz(BUF_N), UseEmpty())
    val () = uses_fill(bs, c, d, u, 0)
    val k = slot_ready(u)
    val () = slots_update(bs, src, d, a, b, k, 0)
    val h = frame_dmg(o.owed, a, b, d)
    val sent = (
        if slot_real(k) then
            link_commit(cio | c, k, img_size(d), h.p, h.q)
        else
            false
    ): bool
in
    o.owed := owed_next(o.owed, a, b, sent)
end

implement gfx_win_present(gio, cio | c, w, g) = let
    val+ @WL_SURF(bs, name, o) = w
    val+ @GFX_BOX(r) = g
    val @(a, b) = scene_send(r.sc)
    val+ @SURF(d, frame, dock) = r.surf
    val () = if send_due(o.owed, a, b, link_pending(c)) then frame_send(cio | bs, o, c, frame, d, a, b) else ()
    prval () = fold@(r.surf)
    val () = scene_sent(r, true)
    prval () = fold@(g)
    prval () = fold@(w)
in
end
