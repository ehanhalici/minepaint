// src/win_wl/sock.dats
// Soket kabugu (yuz: win_wl/sock.sats). Her C donusu saf siniflayiciyla (win_wl/sock_pure.sats, sys/ret.sats) yorumlanir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/capability.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "sys/ret.sats"
staload "win_wl/posix.sats"
staload "win_wl/wire_pure.sats"
staload "win_wl/sock_pure.sats"
staload "win_wl/wl_pure.sats"
staload "win_wl/sock.sats"

// --- Taniticilar ---
// close(2) hatasi (EIO) taniticiyi yine birakir: yapilacak is yoktur.
implement fd_drop(f) =
    if fd_ok(f) then (if ret_zero(c_close(f)) then () else ()) else (if fd_none(f) then () else ())

// Dizi yuruyusleri: yapilan onek (done) buyur, kalan (rest) kuculur; ozyineleme kuyruktadir.
fun slots_fill{l:addr}{n:nat | n <= FDQ_N}{i:nat | i <= n} .<n-i>. (
    done: array_v(FdSlot, l, i), rest: array_v(FdSlot?, l + i * sizeof(FdSlot), n - i) | p: ptr(l + i * sizeof(FdSlot)), i: int(i), n: int(n)
):<!wrt> (array_v(FdSlot, l, n) | void) =
    if i < n then let
        prval @(at, rest) = array_v_uncons(rest)
        val () = ptr_set<FdSlot>(at | p, fd_absent(~1))
    in
        slots_fill(array_v_extend(done, at), rest | ptr_succ<FdSlot>(p), i + 1, n)
    end else let
        prval () = array_v_unnil(rest)
    in
        (done | ())
    end

implement fdq_new() = let
    val (pf, pfm | p) = array_ptr_alloc<FdSlot>(i2sz(FDQ_N))
    val (pf | ()) = slots_fill(array_v_nil(), pf | p, 0, FDQ_N)
in
    arrayptr_encode(pf, pfm | p)
end

// Yer i'nin taniticisi alinir, yerine g konur (prelude'un arrayptr bicimi bildirilmis ama gerceklenmemistir).
fn fdq_swap{i:nat | i < FDQ_N}(q: !FdQ, i: int(i), g: FdSlot):<!wrt> FdSlot = let
    var x: FdSlot = g
    val p = ptrcast(q)
    prval pf = arrayptr_takeout(q)
    val () = array_exch_at_gint<FdSlot><intknd>(!p, i, x)
    prval () = arrayptr_addback(pf | q)
in
    x
end

// Sondan basa: her yer bir sonrakinin taniticisini alir, bastaki doner. c: konacak deger.
fun fdq_shift{n:nat | n <= FDQ_N} .<n>. (q: !FdQ, n: int(n), c: FdSlot):<!wrt> FdSlot =
    if n > 0 then fdq_shift(q, n - 1, fdq_swap(q, n - 1, c)) else c

implement fdq_take(q) = fdq_shift(q, FDQ_N, fd_absent(~1))

// Ilk bos yere konur; yer yoksa kapatilir ve false doner.
fun fdq_put{i:nat | i <= FDQ_N} .<FDQ_N-i>. (q: !FdQ, i: int(i), g: FdSlot):<!exn,!ref,!wrt> bool =
    if i < FDQ_N then let
        val old = fdq_swap(q, i, g)
    in
        if fd_ok(old) then
            fdq_put(q, i + 1, fdq_swap(q, i, old))
        else let
            val () = fd_drop(old)
        in
            true
        end
    end else let
        val () = fd_drop(g)
    in
        false
    end

fun fdq_drain{n:nat | n <= FDQ_N} .<n>. (q: !FdQ, n: int(n)):<!exn,!ref,!wrt> void =
    if n > 0 then let
        val () = fd_drop(fdq_take(q))
    in
        fdq_drain(q, n - 1)
    end else
        ()

fun slots_clear{l:addr}{n:nat | n <= FDQ_N}{i:nat | i <= n} .<n-i>. (
    done: array_v(FdSlot?, l, i), rest: array_v(FdSlot, l + i * sizeof(FdSlot), n - i) | p: ptr(l + i * sizeof(FdSlot)), i: int(i), n: int(n)
):<!exn,!ref,!wrt> (array_v(FdSlot?, l, n) | void) =
    if i < n then let
        prval @(at, rest) = array_v_uncons(rest)
        val () = fd_drop(ptr_get<FdSlot>(at | p))
    in
        slots_clear(array_v_extend(done, at), rest | ptr_succ<FdSlot>(p), i + 1, n)
    end else let
        prval () = array_v_unnil(rest)
    in
        (done | ())
    end

fn fdq_free_at{l:addr}(q: arrayptr(FdSlot, l, FDQ_N)):<!exn,!ref,!wrt> void = let
    val p = ptrcast(q)
    prval pf = arrayptr_takeout(q)
    val (pf | ()) = slots_clear(array_v_nil(), pf | p, 0, FDQ_N)
    prval () = arrayptr_addback(pf | q)
in
    arrayptr_free(q)
end

implement fdq_free(q) = fdq_free_at(q)

// Bos yer kuyruga girmez.
fn rights_one(q: !FdQ, g: FdSlot):<!exn,!ref,!wrt> bool =
    if fd_ok(g) then
        fdq_put(q, 0, g)
    else let
        val () = fd_drop(g)
    in
        true
    end

// Alinan yerler kuyruga tasinir ve yeniden ~1 olur. Donus: hepsi sigdi mi (ok: onceki yerler).
fun rights_move{l:addr}{n:nat | n <= FDQ_N}{i:nat | i <= n} .<n-i>. (
    done: array_v(int(~1), l, i), rest: array_v(FdSlot, l + i * sizeof(FdSlot), n - i) | p: ptr(l + i * sizeof(FdSlot)), i: int(i), n: int(n),
    q: !FdQ, ok: bool
):<!exn,!ref,!wrt> (array_v(int(~1), l, n) | bool) =
    if i < n then let
        prval @(at, rest) = array_v_uncons(rest)
        val g = ptr_get<FdSlot>(at | p)
        val () = !p := ~1
        val put = rights_one(q, g)
    in
        rights_move(array_v_extend(done, at), rest | ptr_succ<FdSlot>(p), i + 1, n, q, ret_both(ok, put))
    end else let
        prval () = array_v_unnil(rest)
    in
        (done | ok)
    end

fn rights_all{l:addr}(pf: array_v(FdSlot, l, RIGHTS_N) | p: ptr(l), q: !FdQ, ok: bool):<!exn,!ref,!wrt> (array_v(int(~1), l, RIGHTS_N) | bool) =
    rights_move(array_v_nil(), pf | p, 0, RIGHTS_N, q, ok)

// --- Alma ---
// Bos yerin gorunumu ve boyu (kanit tutmaz): tampon [e, IN_CAP).
fn room_at{l:addr}{e:nat | e < IN_CAP}(p: ptr(l), e: int(e)):<> @(ptr(l + e * sizeof(Byte)), size_t(IN_CAP - e)) =
    @(ptr_add<Byte>(p, e), i2sz(IN_CAP - e))

fn moved_of{n:nat}{k:int | ~1 <= k; k <= n; n <= IN_CAP}(k: ssize_t(k), n: size_t(n)):<> int(k) = ssize2int_exact(k)

fn recv_once{i:nat}{lb:addr}{n:pos | n <= IN_CAP}(
    cio: !WIN_IO(0), pb: !array_v(Byte, lb, n) | f: !FdAt(i), p: ptr(lb), n: size_t(n), q: !FdQ
):<!exn,!ref,!wrt> [k:int | ~1 <= k; k <= n] @(int(k), bool) = let
    var v: Iov(lb, n)
    val () = v.iov_base := p
    val () = v.iov_len := n
    var c: RightsNone
    val () = c.h.cmsg_len := i2sz(0)
    val () = c.h.cmsg_level := 0
    val () = c.h.cmsg_type := 0
    val () = array_initize_elt<int(~1)>(c.fd, i2sz(RIGHTS_N), ~1)
    var m: MsgGot(v, c)   // cagridan sonraki tip: cekirdek boy ve bayrak alanlarini yazar
    val () = m.msg_name := the_null_ptr
    val () = m.msg_namelen := 0u
    val () = m.msg_iov := addr@v
    val () = m.msg_iovlen := i2sz(1)
    val () = m.msg_control := addr@c
    val () = m.msg_controllen := i2sz(RIGHTS_BYTES)
    val () = m.msg_flags := 0
    val k = c_recvmsg(cio, pb, view@v, view@c | f, m, 0)
    prval pfd = view@(c.fd)
    val (pfd | ok) = rights_all(pfd | addr@(c.fd), q, not(rights_cut(m.msg_flags, MSG_CTRUNC)))
    prval () = view@(c.fd) := pfd
in
    @(moved_of(k, n), ok)
end

fn wait_for{i:nat}(cio: !WIN_IO(0) | f: !FdAt(i), what: sint, ms: natLte(1000)):<!exn,!ref,!wrt> bool = let
    var p: PollFd(i)
    val () = p.fd := fd_num(f)
    val () = p.events := what
    val () = p.revents := EVENTS_NONE
in
    poll_ready(c_poll(cio | p, 1UL, ms))
end

// --- Gonderme ---
// MSG_NOSIGNAL: kopmus baglantiya yazmak SIGPIPE yerine -1 dondurur.
fn send_once{i:nat}{lb:addr}{n:pos | n <= IN_CAP}(
    cio: !WIN_IO(0), pb: !array_v(Byte, lb, n) | f: !FdAt(i), p: ptr(lb), n: size_t(n)
):<!exn,!ref,!wrt> [k:int | ~1 <= k; k <= n] int(k) = let
    var v: Iov(lb, n)
    val () = v.iov_base := p
    val () = v.iov_len := n
    var m: MsgHdr(v, null, 0)
    val () = m.msg_name := the_null_ptr
    val () = m.msg_namelen := 0u
    val () = m.msg_iov := addr@v
    val () = m.msg_iovlen := i2sz(1)
    val () = m.msg_control := the_null_ptr
    val () = m.msg_controllen := i2sz(0)
    val () = m.msg_flags := 0
in
    moved_of(c_sendmsg(cio, pb, view@v | f, m, MSG_NOSIGNAL), n)
end

fn send_with_fd{i,j:nat}{lb:addr}{n:pos | n <= IN_CAP}(
    cio: !WIN_IO(0), pb: !array_v(Byte, lb, n) | f: !FdAt(i), g: !FdAt(j), p: ptr(lb), n: size_t(n)
):<!exn,!ref,!wrt> [k:int | ~1 <= k; k <= n] int(k) = let
    var v: Iov(lb, n)
    val () = v.iov_base := p
    val () = v.iov_len := n
    var c: RightsOne(j)
    val () = c.h.cmsg_len := RIGHTS_LEN
    val () = c.h.cmsg_level := RIGHTS_LEVEL
    val () = c.h.cmsg_type := RIGHTS_TYPE
    val () = c.fd := fd_num(g)
    val () = c.pad := 0
    var m: MsgHdr(v, c, RIGHTS_ONE_BYTES)
    val () = m.msg_name := the_null_ptr
    val () = m.msg_namelen := 0u
    val () = m.msg_iov := addr@v
    val () = m.msg_iovlen := i2sz(1)
    val () = m.msg_control := addr@c
    val () = m.msg_controllen := i2sz(RIGHTS_ONE_BYTES)
    val () = m.msg_flags := 0
in
    moved_of(c_sendmsg_fd(cio, pb, view@v, view@c | f, m, MSG_NOSIGNAL), n)
end

// --- Baglanma ---
fn sock_missing(logio: !LOG_IO | line: string):<!exn,!ref,!wrt> Option_vt(Fd) = let
    val () = log_error(logio | line)
in
    None_vt()
end

fn connect_to{i:nat}(f: !FdAt(i), a: &SockAddr):<!exn,!ref,!wrt> bool =
    ret_zero(c_connect(view@a | f, addr@a, SUN_BYTES))

implement sock_open(logio, fsio | ) = let
    var a: SockAddr
    val () = a.sun_family := SUN_FAMILY
    val named = sun_path_set(a.sun_path, getenv_or_empty(fsio | "XDG_RUNTIME_DIR"), getenv_or_empty(fsio | "WAYLAND_DISPLAY"))
in
    if named then let
        val f = c_socket(AF_UNIX, SOCK_STREAM, 0)
    in
        if fd_ok(f) then (
            if connect_to(f, a) then Some_vt(f) else let
                val () = fd_drop(f)
            in
                sock_missing(
                    logio |
                    "{\"level\":\"error\",\"event\":\"wl_connect\",\"status\":\"failed\",\"reason\":\"connect_failed\",\"fallback\":\"app_create_aborted\"}"
                )
            end
        ) else let
            val () = fd_drop(f)
        in
            sock_missing(
                logio |
                "{\"level\":\"error\",\"event\":\"wl_connect\",\"status\":\"failed\",\"reason\":\"socket_failed\",\"fallback\":\"app_create_aborted\"}"
            )
        end
    end else
        sock_missing(
            logio |
            "{\"level\":\"error\",\"event\":\"wl_connect\",\"status\":\"failed\",\"reason\":\"no_socket_path\",\"fallback\":\"app_create_aborted\"}"
        )
end

// --- Kayit tamponlariyla ---
// Bos yer yoksa alinmaz (tampon bir tam mesaji her zaman sigdirir: once islenir). Tanitici kuyrugu tasarsa baglanti kopmus
// sayilir: hangi haritanin hangi taniticiya ait oldugu artik bilinemez.
fn recv_room{i:nat}{e:nat | e < IN_CAP}(
    cio: !WIN_IO(0) | f: !FdAt(i), b: !Bytes(IN_CAP), e: int(e), q: !FdQ
):<!exn,!ref,!wrt> [k:int | ~1 <= k; k <= IN_CAP - e] @(int(k), bool) = let
    val p0 = ptrcast(b)
    prval pf = arrayptr_takeout(b)
    prval (pf1, pf2) = array_v_split_at(pf | i2sz(e))
    val @(p, n) = room_at(p0, e)
    val r = recv_once(cio, pf2 | f, p, n, q)
    prval () = arrayptr_addback(array_v_unsplit(pf1, pf2) | b)
in
    r
end

// C donusunun kayda islenmesi (kanit tutmaz).
fn recv_apply{k:int | ~1 <= k; k <= IN_CAP}(r: &WlRec, k: int(k), ok: bool):<!wrt> IoFate =
    if k > 0 then let
        val () = wl_rx_add(r, k)
    in
        if ok then IoMoved() else IoLost()
    end else
        IoLost()

fn send_apply{k:int | ~1 <= k; k <= OUT_CAP}(r: &WlRec, k: int(k)):<!wrt> IoFate =
    if k > 0 then let
        val () = wl_tx_sent(r, k)
    in
        IoMoved()
    end else
        IoLost()

fn recv_now{i:nat}(cio: !WIN_IO(0) | f: !FdAt(i), r: &WlRec, q: !FdQ):<!exn,!ref,!wrt> IoFate = let
    val e = wl_rx_start(r)
in
    if has_room(e, IN_CAP) then let
        val @(k, ok) = recv_room(cio | f, r.inb, e, q)
    in
        recv_apply(r, k, ok)
    end else
        IoNone()
end

implement sock_recv(cio | f, r, q, ms) =
    if wait_for(cio | f, EVENTS_IN, ms) then recv_now(cio | f, r, q) else IoNone()

fn send_head{i:nat}{n:pos | n <= OUT_CAP}(
    cio: !WIN_IO(0) | f: !FdAt(i), b: !Bytes(OUT_CAP), n: int(n)
):<!exn,!ref,!wrt> [k:int | ~1 <= k; k <= n] int(k) = let
    val p = ptrcast(b)
    prval pf = arrayptr_takeout(b)
    prval (pf1, pf2) = array_v_split_at(pf | i2sz(n))
    val k = send_once(cio, pf1 | f, p, i2sz(n))
    prval () = arrayptr_addback(array_v_unsplit(pf1, pf2) | b)
in
    k
end

implement sock_send(cio | f, r, ms) = let
    val n = wl_tx_len(r)
in
    if some_bytes(n) then (
        if wait_for(cio | f, EVENTS_OUT, ms) then let
            val k = send_head(cio | f, r.outb, n)
        in
            send_apply(r, k)
        end else
            IoNone()
    ) else
        IoNone()
end

fn send_head_fd{i,j:nat}{n:pos | n <= OUT_CAP}(
    cio: !WIN_IO(0) | f: !FdAt(i), g: !FdAt(j), b: !Bytes(OUT_CAP), n: int(n)
):<!exn,!ref,!wrt> [k:int | ~1 <= k; k <= n] int(k) = let
    val p = ptrcast(b)
    prval pf = arrayptr_takeout(b)
    prval (pf1, pf2) = array_v_split_at(pf | i2sz(n))
    val k = send_with_fd(cio, pf1 | f, g, p, i2sz(n))
    prval () = arrayptr_addback(array_v_unsplit(pf1, pf2) | b)
in
    k
end

// Tanitici yalniz bu gonderimle gider: soket yazilabilir olana kadar beklenir (poll yok; bloklayan sendmsg).
implement sock_send_fd(cio | f, g, r) = let
    val n = wl_tx_len(r)
in
    if some_bytes(n) then let
        val k = send_head_fd(cio | f, g, r.outb, n)
    in
        send_apply(r, k)
    end else
        IoNone()
end
