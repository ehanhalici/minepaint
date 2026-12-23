// tests/os/contract.dats
// modul: sys
// Isletim sistemi yuzlerinin SOZLESMESI: ayni program her arka uca (src/os_posix, tests/os/fake) baglanir ve ayni ciktiyi
// verir (tests/os/run.sh). Yalniz sys/ yuzleri kullanilir. OS_TEST=full: disk dolu, oturum dosyasi onceden var ("eski").
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/buf.sats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "sys/text_io.sats"
staload "sys/effect_root.sats"

#define N 512
vtypedef Bufs = @{a = Text(N), b = Text(N), line = Text(N), want = Text(N)}

fn check(ok: bool, what: string): bool = ((if ok then println!("ok   ", what) else println!("FAIL ", what)); ok)

fun same{i:nat | i < N} .<N-i>. (a: !Text(N), b: !Text(N), i: int(i)): bool =
    if i + 1 < N then
        if text_at(a, i) = text_at(b, i) then (if text_at(a, i) = '\000' then true else same(a, b, i + 1)) else false
    else
        true

fn put{l:agz}(fsio: !FS_IO | f: !FileP(l, cf_session_tmp, fm_create), t: &Bufs, s: string): bool = let
    val _ = mp_format_path(t.line, N, s, "")
in
    file_put(fsio | f, t.line)
end

fn next_is{l:agz}(fsio: !FS_IO | f: !FileP(l, cf_session, fm_read), t: &Bufs, s: string): bool = let
    val _ = mp_format_path(t.want, N, s, "")
in
    if fgets(fsio | t.line, N, f) then same(t.line, t.want, 0) else false
end

// Gecici dosyaya iki parca yazar ve yerine koyar: 0 basari; 1 acilamadi, 2 yazma, 3 indirme, 4 kapanis, 5 yer degistirme.
fn save(fsio: !FS_IO | t: &Bufs, s1: string, s2: string): int = let
    var f: File(cf_session_tmp, fm_create)?
    val fate = config_open(fsio | t.a, N, ConfigSessionTmp(), FileCreate(), f)
in
    case+ fate of
    | OpenNoPath() => let prval () = opt_unnone(f) in 1 end
    | OpenFailed() => let prval () = opt_unnone(f) in 1 end
    | OpenOk() => let
            prval () = opt_unsome(f)
            val w1 = put(fsio | f, t, s1)
            val w2 = put(fsio | f, t, s2)
            val (pf | c) = file_commit(fsio | f)
        in
            case+ c of
            | CommitSyncFailed() => let prval None_v() = pf in 3 end
            | CommitCloseFailed() => let prval None_v() = pf in 4 end
            | CommitOk() => let
                    prval Some_v(done) = pf
                    val r = config_replace(fsio, done | t.a, N, t.b, N)
                in
                    if ~(w1 && w2) then 2 else if r then 0 else 5
                end
        end
end

fn at_end{l:agz}(fsio: !FS_IO | f: !FileP(l, cf_session, fm_read)): bool =
    case+ file_read_stop(fsio | f) of
    | ReadStopEof() => true
    | ReadStopError() => false

fn second_is{l:agz}(fsio: !FS_IO | f: !FileP(l, cf_session, fm_read), t: &Bufs, s: string): bool =
    if s = "" then true else next_is(fsio | f, t, s)

fn read_all{l:agz}(fsio: !FS_IO | f: FileP(l, cf_session, fm_read), t: &Bufs, s1: string, s2: string): bool = let
    val a = next_is(fsio | f, t, s1)
    val b = second_is(fsio | f, t, s2)
    val more = fgets(fsio | t.line, N, f)
    val stop = at_end(fsio | f)
    val closed = file_close_ok(fsio | f)
in
    a && b && ~more && stop && closed
end

// Oturum dosyasi tam olarak bu satirlar mi (s2 bos ise tek satir) ve ardindan hatasiz dosya sonu mu?
fn reads(fsio: !FS_IO | t: &Bufs, s1: string, s2: string): bool = let
    var f: File(cf_session, fm_read)?
    val fate = config_open(fsio | t.a, N, ConfigSession(), FileRead(), f)
in
    case+ fate of
    | OpenNoPath() => let prval () = opt_unnone(f) in false end
    | OpenFailed() => let prval () = opt_unnone(f) in false end
    | OpenOk() => let prval () = opt_unsome(f) in read_all(fsio | f, t, s1, s2) end
end

// Sigmayan yol: OpenNoPath, dosyaya dokunulmaz.
fn short_path(fsio: !FS_IO |): bool = let
    val s = text_new(8)
    var f: File(cf_session, fm_read)?
    val fate = config_open(fsio | s, 8, ConfigSession(), FileRead(), f)
    val dirs = config_dirs(fsio | s, 8)
    val gone = config_remove(fsio | s, 8, ConfigSessionTmp())
    val () = text_free(s)
in
    case+ fate of
    | OpenNoPath() => let prval () = opt_unnone(f) in ~dirs && ~gone end
    | OpenFailed() => let prval () = opt_unnone(f) in false end
    | OpenOk() => let prval () = opt_unsome(f) in (ignoret(file_close_ok(fsio | f)); false) end
end

fn files(fsio: !FS_IO | t: &Bufs): bool = let
    val c0 = check(~reads(fsio | t, "a\n", ""), "olmayan dosya acilmaz")
    val c1 = check(save(fsio | t, "x\n", "") = 1, "dizin yokken gecici dosya acilmaz")
    val c2 = check(config_dirs(fsio | t.a, N), "dizinler olusur")
    val _ = config_dirs(fsio | t.a, N)
    val c3 = check(save(fsio | t, "uzun ilk satir\n", "ikinci\n") = 0, "kayit")
    val c4 = check(reads(fsio | t, "uzun ilk satir\n", "ikinci\n"), "yazilan aynen okunur")
    val c5 = check(save(fsio | t, "kisa\n", "") = 0, "var olan dosyanin uzerine kayit")
    val c6 = check(reads(fsio | t, "kisa\n", ""), "yeni icerik, eskisinden artik yok")
    val c7 = check(save(fsio | t, "a\r\n", "b\n") = 0 && reads(fsio | t, "a\r\n", "b\n"), "satir sonu cevrilmez")
    val c8 = check(~config_remove(fsio | t.a, N, ConfigSessionTmp()), "kayittan sonra gecici dosya kalmaz")
    val c9 = check(short_path(fsio |), "sigmayan yol kullanilmaz")
    val c10 = check(reads(fsio | t, "a\r\n", "b\n"), "oturum dosyasi yerinde")
in
    c0 && c1 && c2 && c3 && c4 && c5 && c6 && c7 && c8 && c9 && c10
end

fn full_disk(fsio: !FS_IO | t: &Bufs): bool = let
    val r = save(fsio | t, "yeni\n", "")
    val c0 = check(r = 2 || r = 3 || r = 4, "dolu diskte kayit basarisiz doner")
    val c1 = check(reads(fsio | t, "eski\n", ""), "eski dosya aynen kalir")
    val c2 = check(config_remove(fsio | t.a, N, ConfigSessionTmp()), "gecici dosya silinir")
    val c3 = check(~config_remove(fsio | t.a, N, ConfigSessionTmp()), "silinmis dosya yeniden silinemez")
in
    c0 && c1 && c2 && c3
end

fn slept_full(clk: !CLOCK_IO |): bool =
    case+ sleep_usec(clk | 20000u) of
    | SleepFull() => true
    | SleepInterrupted() => false

fn clock(clk: !CLOCK_IO |): bool = let
    val @(a, t0) = get_time_seconds(clk |)
    val @(b, t1) = get_time_seconds(clk |)
    val slept = slept_full(clk |)
    val @(c, t2) = get_time_seconds(clk |)
in
    check(a && b && c && t0 >= 0.0 && t1 >= t0, "saat okunur ve geri gitmez")
    && check(slept && t2 - t1 >= 0.02, "uyku istenen sure kadar surer")
end

implement main0() = let
    val (logio, clk, fsio, mio | ()) = env_open()
    var t: Bufs = @{a = text_new(N), b = text_new(N), line = text_new(N), want = text_new(N)}
    val mode = getenv_or_empty(fsio | "OS_TEST")
    val ok = (if mode = "full" then full_disk(fsio | t) else files(fsio | t) && clock(clk |)): bool
    val () = log_error(logio | "gunluk satiri")
    val () = text_free(t.a)
    val () = text_free(t.b)
    val () = text_free(t.line)
    val () = text_free(t.want)
    val () = env_close(logio, clk, fsio, mio |)
in
    if ok then println!("os_contract: GECTI") else exit(1)
end
