// src/win_wl/shm.dats
// Paylasilan bellek kabugu (yuz: win_wl/shm.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/capability.sats"
staload "sys/buf.sats"
staload "sys/mem_io.sats"
staload "sys/ret.sats"
staload "sys/text_io.sats"
staload "win/image_box.sats"
staload "win_wl/posix.sats"
staload "win_wl/shm.sats"
staload "win_wl/link_pure.sats"
staload "win_wl/sock_pure.sats"

// 4 n: piksel -> bayt (n <= IMAGE_N, carpim int'e sigar).
fn bytes_of{n:pos | n <= IMAGE_N}(n: int(n)):<> size_t(4 * n) = i2sz(bounded_mul(4, n))
fn len_of{n:pos | n <= IMAGE_N}(n: int(n)):<> lint(4 * n) = g1int2int_int_lint(bounded_mul(4, n))

fn unmap_ignored(r: int):<> void = if ret_zero(r) then () else ()

implement shm_unmap(cio, pf | p, b) = unmap_ignored(c_munmap_px(cio, pf | p, b))

fn shm_none{n:pos}(b: size_t(4 * n)):<!exn,!ref,!wrt> ShmGot(n) = @(None_v() | false, fd_absent(~1), the_null_ptr, b)

fn map_fd{i:nat}{n:pos | n <= IMAGE_N}(has: FILE_SIZE(i, 0, 4 * n), cio: !WIN_IO(0) | f: FdAt(i), b: size_t(4 * n)):<!exn,!ref,!wrt> ShmGot(n) = let
    val (pf | p) = c_mmap_px(has, cio | the_null_ptr, b, MAP_RW, MAP_BOTH, f, 0L)
in
    if eq_ptr1_ptr1(p, MAP_FAILED) then let
        prval None_v() = pf
        val () = unmap_ignored(c_close(f))
    in
        shm_none(b)
    end else let
        prval Some_v(m) = pf
    in
        @(Some_v(m) | true, f, p, b)
    end
end

// Nesnenin adi yalniz acilis anindadir: O_EXCL ile yeni acilir ve hemen silinir. Ad surec numarasini tasir; ayni ad ancak acma
// ile silme arasinda olmus eski bir surecten kalabilir: o zaman siradaki ad denenir.
#define NAME_TRIES 4
fn open_named{i:int | ~1 <= i}{n:int}(cio: !WIN_IO(0) | name: !Text(n), f: FdAt(i)):<!exn,!ref,!wrt> FdSlot =
    if fd_ok(f) then let
        val () = unmap_ignored(c_shm_unlink(cio | name))
    in
        f
    end else
        f

fun open_try{k:nat | k <= NAME_TRIES} .<NAME_TRIES-k>. (
    cio: !WIN_IO(0) | name: !Text(SHM_NAME_CAP), k: int(k), pid: int
):<!exn,!ref,!wrt> FdSlot =
    if k < NAME_TRIES then let
        val named = mp_snprintf_i(name, SHM_NAME_CAP, "/minepaint-%d", name_tag(pid, k))
        val f = c_shm_open(cio | name, SHM_FLAGS, SHM_MODE)
    in
        if fd_ok(f) then
            open_named(cio | name, f)
        else let
            val () = if fd_none(f) then () else ()
        in
            open_try(cio | name, k + 1, pid)
        end
    end else
        fd_absent(~1)

// Yeri gercekten ayiran tek cagri (T006 NOALLOC_ALLOWED).
fn sized{i:nat}{m:pos}(
    mio: !MEM_IO, cio: !WIN_IO(0) | f: FdAt(i), bytes: lint(m)
):<!exn,!ref,!wrt> [j:int | ~1 <= j] (FILE_HAS(j, m) | FdAt(j)) = let
    val (ps | r) = c_posix_fallocate(cio | f, 0L, bytes)
in
    if call_ok(r) then
        (HasBytes(ps) | f)
    else let
        val () = unmap_ignored(c_close(f))
    in
        (HasNone() | fd_absent(~1))
    end
end

implement shm_object(mio, cio | name, bytes) = let
    val f = open_try(cio | name, 0, c_getpid())
in
    if fd_ok(f) then
        sized(mio, cio | f, bytes)
    else let
        val () = if fd_none(f) then () else ()
    in
        (HasNone() | fd_absent(~1))
    end
end

implement shm_make(mio, cio | name, n) = let
    val (has | f) = shm_object(mio, cio | name, len_of(n))
in
    if fd_ok(f) then let
        prval HasBytes(ps) = has
    in
        map_fd(ps, cio | f, bytes_of(n))
    end else let
        val () = if fd_none(f) then () else ()
    in
        shm_none(bytes_of(n))
    end
end
