// src/win_wl/pump.dats
// Baglanti turu (yuz: win_wl/pump.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/capability.sats"
staload "sys/log_io.sats"
staload "sys/ret.sats"
staload "win_wl/posix.sats"
staload "win_wl/sock.sats"
staload "win_wl/sock_pure.sats"
staload "win_wl/wire_pure.sats"
staload "win_wl/keymap_pure.sats"
staload "win_wl/gpu_pure.sats"
staload "win_wl/wl_pure.sats"
staload "win_wl/link_pure.sats"
staload "win_wl/pump.sats"
staload "win_state.sats"

implement link_lose(logio | r, l) =
    if r.lost then () else (log_error(logio | lost_line(l)); wl_lose(r))

// --- Tus haritasi ---
fn keymap_fallback(logio: !LOG_IO | r: &WlRec, line: string):<!exn,!ref,!wrt> void = let
    val () = log_error(logio | line)
in
    keymap_us(r.keys)
end

fn report_keymap(logio: !LOG_IO | f: KeymapFate):<!exn,!ref,!wrt> void =
    case+ f of
    | KeymapUsed() => ()
    | KeymapFallback() => log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"wl_keymap\",\"status\":\"rejected\",\"reason\":\"no_escape_or_space\",\"fallback\":\"us_layout\"}"
        )

// Disaridan gelen dosyanin eslemesi: once boyu olculur (fstat), bildirilenden kisa dosya hic eslenmez.
datatype MapFate(bool) =
    | MapDone(true)
    | MapShort(false)     // boy olculemedi ya da dosya kisa
    | MapRefused(false)
vtypedef FileMap(n:int) = [b:bool][l:addr] @(option_v(shm_v(l, n), b) | MapFate(b), ptr(l), size_t(n))

fn file_map{i:nat}{n:pos}(cio: !WIN_IO(0) | f: !FdAt(i), n: int(n)):<!exn,!ref,!wrt> FileMap(n) = let
    var st: FileStat0
    val () = st.st_size := 0L
    val (ps | r) = c_fstat(cio | f, st)
    val b = i2sz(n)
in
    if size_holds(r, st.st_size, n) then let
        val (pf | p) = c_mmap(ps, cio | the_null_ptr, b, MAP_READ, MAP_COPY, f, 0L)
    in
        if eq_ptr1_ptr1(p, MAP_FAILED) then @(pf | MapRefused(), p, b) else @(pf | MapDone(), p, b)
    end else
        @(None_v() | MapShort(), the_null_ptr, b)
end

fn keymap_load{i:nat}{n:pos | n <= KEYMAP_MAX}(
    logio: !LOG_IO, cio: !WIN_IO(0) | r: &WlRec, f: !FdAt(i), n: int(n)
):<!exn,!ref,!wrt> void = let
    val @(pf | fate, p, b) = file_map(cio | f, n)
in
    case+ fate of
    | MapDone() => let
        prval Some_v(@(pa, pu)) = pf
        val used = keymap_parse(!p, n, r.names, r.keys)
        val () = if ret_zero(c_munmap(cio, @(pa, pu) | p, b)) then () else ()
    in
        report_keymap(logio | used)
    end
    | MapShort() => let
        prval None_v() = pf
    in
        keymap_fallback(
            logio | r,
            "{\"level\":\"warn\",\"event\":\"wl_keymap\",\"status\":\"rejected\",\"reason\":\"size_not_confirmed\",\"fallback\":\"us_layout\"}"
        )
    end
    | MapRefused() => let
        prval None_v() = pf
    in
        keymap_fallback(
            logio | r,
            "{\"level\":\"warn\",\"event\":\"wl_keymap\",\"status\":\"failed\",\"reason\":\"map_failed\",\"fallback\":\"us_layout\"}"
        )
    end
end

fn keymap_file{i:nat}(logio: !LOG_IO, cio: !WIN_IO(0) | r: &WlRec, f: !FdAt(i)):<!exn,!ref,!wrt> void = let
    val n = keymap_len(r.kb.map_size)
in
    if some_bytes(n) then
        keymap_load(logio, cio | r, f, n)
    else
        keymap_fallback(
            logio | r,
            "{\"level\":\"warn\",\"event\":\"wl_keymap\",\"status\":\"rejected\",\"reason\":\"unknown_format\",\"fallback\":\"us_layout\"}"
        )
end

// --- Ekran karti bicim tablosu ---
// Tablo okunamazsa (dosya bildirilenden kisa olmasi dahil) hicbir bicim kabul edilmemis sayilir ve yuzey acilisi kendi nedeniyle
// reddeder (surf_gl_wl).
fn table_load{i:nat}{n:pos | n <= IN_CAP}(cio: !WIN_IO(0) | r: &WlRec, f: !FdAt(i), n: int(n)):<!exn,!ref,!wrt> void = let
    val @(pf | fate, p, b) = file_map(cio | f, n)
in
    case+ fate of
    | MapDone() => let
        prval Some_v(@(pa, pu)) = pf
        val (pfn | a) = arrayptr_objectify(pa | p)
        val () = r.gpu.n := gpu_scan(a, n, r.mods)
        val (pa | _) = arrayptr_unobjectify(pfn | a)
    in
        if ret_zero(c_munmap(cio, @(pa, pu) | p, b)) then () else ()
    end
    | MapShort() => let prval None_v() = pf in end
    | MapRefused() => let prval None_v() = pf in end
end

fn table_file{i:nat}(cio: !WIN_IO(0) | r: &WlRec, f: !FdAt(i)):<!exn,!ref,!wrt> void = let
    val n = table_len(r.gpu.tsize)
in
    if some_bytes(n) then table_load(cio | r, f, n) else ()
end

// --- Adimlar ---
// Dosyali olay: tanitici kuyruktan alinir, okunur ve kapatilir; mesaj geldi ama tanitici gelmediyse baglanti bozuktur.
datatype FileKind =
    | FileKeymap
    | FileTable

fn take_file(logio: !LOG_IO, cio: !WIN_IO(0) | q: !FdQ, r: &WlRec, what: FileKind):<!exn,!ref,!wrt> void = let
    val f = fdq_take(q)
in
    if fd_ok(f) then let
        val () =
            case+ what of
            | FileKeymap() => keymap_file(logio, cio | r, f)
            | FileTable() => table_file(cio | r, f)
    in
        fd_drop(f)
    end else let
        val () = fd_drop(f)
    in
        link_lose(logio | r, LostFds())
    end
end

fn do_act(logio: !LOG_IO, cio: !WIN_IO(0) | q: !FdQ, r: &WlRec, a: WlAct):<!exn,!ref,!wrt> void =
    case+ a of
    | WaNone() => ()
    | WaKeymap() => take_file(logio, cio | q, r, FileKeymap())
    | WaDropFd() => fd_drop(fdq_take(q))
    | WaBareWindow() => log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"wl_decoration\",\"status\":\"rejected\",\"reason\":\"client_side_only\",\"fallback\":\"no_title_bar\"}"
        )
    | WaBad() => link_lose(logio | r, LostMalformed())
    | WaError() => link_lose(logio | r, LostProtocol())
    | WaFormatTable() => take_file(logio, cio | q, r, FileTable())
    | WaNoImport() => link_lose(logio | r, LostImport())

// Bir turda en cok IN_CAP / 8 mesaj vardir (en kisa mesaj 8 bayt); tekerlek adimlari da sayilir. Kalan sonraki turdadir.
#define STEPS_MAX 8192
fun steps{k:nat | k <= STEPS_MAX} .<k>. (
    logio: !LOG_IO, cio: !WIN_IO(0) | q: !FdQ, r: &WlRec, k: int(k)
):<!exn,!ref,!wrt> void =
    if k > 0 then let
        val o = wl_step(r)
    in
        case+ o.fate of
        | StepIdle() => ()
        | StepBlocked() => ()
        | StepBad() => link_lose(logio | r, LostMalformed())
        | StepDone() => let
                val () = do_act(logio, cio | q, r, o.act)
            in
                if r.lost then () else steps(logio, cio | q, r, k - 1)
            end
    end else
        ()

fn steps_live(logio: !LOG_IO, cio: !WIN_IO(0) | q: !FdQ, r: &WlRec):<!exn,!ref,!wrt> void =
    if r.lost then () else steps(logio, cio | q, r, STEPS_MAX)

fn report_io(logio: !LOG_IO | r: &WlRec, f: IoFate, l: WlLost):<!exn,!ref,!wrt> void =
    case+ f of
    | IoNone() => ()
    | IoMoved() => ()
    | IoLost() => link_lose(logio | r, l)

fn moved(f: IoFate):<> bool =
    case+ f of
    | IoNone() => false
    | IoMoved() => true
    | IoLost() => false

// Donus: bayt geldi mi.
fn turn{i:nat}(
    logio: !LOG_IO, cio: !WIN_IO(0) | f: !FdAt(i), q: !FdQ, r: &WlRec, ms: natLte(1000)
):<!exn,!ref,!wrt> bool = if r.lost then false else let
    val got = sock_recv(cio | f, r, q, ms)
    val () = report_io(logio | r, got, LostClosed())
    val () = steps_live(logio, cio | q, r)
    val sent = sock_send(cio | f, r, 0)
    val () = report_io(logio | r, sent, LostIo())
in
    moved(got)
end

implement link_pump(logio, cio | l, ms) = let
    val+ @WL_LINK(f, q, r) = l
    val sent = sock_send(cio | f, r, 0)
    val () = report_io(logio | r, sent, LostIo())
    val got = turn(logio, cio | f, q, r, ms)
    prval () = fold@(l)
in
    got
end

fn link_goal(l: !WinLinkState, g: Goal):<> GoalFate = let
    val+ @WL_LINK(_, _, r) = l
    val v = goal_fate(r, g)
    prval () = fold@(l)
in
    v
end

fun await_goal{i,b:nat | i <= IDLE_TURNS; b <= BUSY_TURNS} .<i + b>. (
    logio: !LOG_IO, cio: !WIN_IO(0) | l: !WinLinkState, g: Goal, b: Budget(i, b)
):<!exn,!ref,!wrt> bool =
    case+ link_goal(l, g) of
    | GoalMet() => true
    | GoalLost() => false
    | GoalWaiting() =>
        if budget_left(b) then let
            val got = link_pump(logio, cio | l, 100)
        in
            await_goal(logio, cio | l, g, budget_spend(b, got))
        end else
            false

implement link_settle(logio, cio | l, g) = await_goal(logio, cio | l, g, @{idle = IDLE_TURNS, busy = BUSY_TURNS})
