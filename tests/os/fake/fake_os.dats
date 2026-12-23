// tests/os/fake/fake_os.dats
// modul: sys
// sys/{clock_io,fs_io,log_io}.sats yuzlerinin ikinci gerceklemesi: bellekte dosya sistemi, elle ilerleyen saat (YALNIZ test).
// src/os_posix ile ayni yuzleri ayni kanitlarla karsilar; POSIX baglamasi yoktur.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "sys/text_io.sats"
staload "./fake.sats"

fn won{r:int}(r: int(r)):<> bool(r != 0) = r != 0

implement get_time_seconds(clk | ) = let
    var t: double
    val r = fk_ticks(clk | t)
in
    if won(r) then @(true, t) else @(false, 0.0)
end

implement clock_refused_line() = "{\"level\":\"warn\",\"event\":\"clock_read\",\"status\":\"rejected\",\"reason\":\"fake_clock\"}"

implement sleep_usec(clk | usec) = if won(fk_sleep(clk | usec)) then SleepFull() else SleepInterrupted()

implement log_error(logio | msg) = fk_log(logio | msg)

fn path_into{n:pos}(fsio: !FS_IO | buf: !Text(n), cap: int(n), name: string):<!exn,!ref,!wrt> bool = let
    val known = fk_root_known(fsio |)
    val r = mp_format_path(buf, cap, fk_config_root(fsio |), name)
in
    won(known) && r >= 0 && r < cap
end

fn name_of{k:int}(which: ConfigFile(k)):<> string =
    case+ which of
    | ConfigSession() => "\\MinePaint\\session.conf"
    | ConfigSessionTmp() => "\\MinePaint\\session.conf.tmp"

fn mode_of{m:int}(mode: FileMode(m)):<> int(m) =
    case+ mode of
    | FileRead() => 0
    | FileCreate() => 1

implement config_dirs(fsio | buf, cap) =
    if path_into(fsio | buf, cap, "\\MinePaint") then won(fk_mkdir(fsio | buf)) else false

implement config_open{n}{k,m}(fsio | buf, cap, which, mode, f) =
    if path_into(fsio | buf, cap, name_of(which)) then let
        val g = fk_open{n}{k,m}(fsio | buf, mode_of(mode))
    in
        if fk_is_open(g) then let
            val () = f := g
            prval () = opt_some{File(k, m)}(f)
        in
            OpenOk()
        end else let
            val () = fk_drop_null(g)
            prval () = opt_none{File(k, m)}(f)
        in
            OpenFailed()
        end
    end else let
        prval () = opt_none{File(k, m)}(f)
    in
        OpenNoPath()
    end

implement config_remove(fsio | buf, cap, which) =
    if path_into(fsio | buf, cap, name_of(which)) then won(fk_remove(fsio | buf)) else false

implement file_close_ok(fsio | f) = let
    val (_ | r) = fk_close(fsio | f)
in
    won(r)
end

implement file_put(fsio | f, s) = won(fk_put(fsio | f, s))

implement fgets{n}(fsio | b, cnt, f) = let
    val () = text_unseal(b)
    val r = fk_gets(fsio | f, b, cnt)
    val () = text_seal(b, cnt)
in
    won(r)
end

implement file_read_stop(fsio | f) = if won(fk_error(fsio | f)) then ReadStopError() else ReadStopEof()

implement file_commit(fsio | f) = let
    val (ps | s) = fk_sync(fsio | f)
    val (pc | c) = fk_close(fsio | f)
in
    if ~won(s) then
        (None_v() | CommitSyncFailed())
    else if ~won(c) then
        (None_v() | CommitCloseFailed())
    else let
        prval Some_p(synced) = ps
        prval Some_p(closed) = pc
    in
        (Some_v(COMMIT_OF(synced, closed)) | CommitOk())
    end
end

implement config_replace(fsio, done | tmp, ncap, dst, mcap) = let
    prval COMMIT_OF(_, _) = done
    val a = path_into(fsio | tmp, ncap, name_of(ConfigSessionTmp()))
    val b = path_into(fsio | dst, mcap, name_of(ConfigSession()))
in
    if a && b then won(fk_replace(fsio | tmp, dst)) else false
end
