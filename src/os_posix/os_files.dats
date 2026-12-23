// src/os_posix/os_files.dats
// Ayar dosyalari (yuz: sys/fs_io.sats), POSIX: HOME altinda, atomik yer degistirme rename(2) ile.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "sys/fs_io.sats"
staload "sys/ret.sats"
staload "os_posix/posix.sats"
staload "os_posix/os_pure.sats"

fn path_into{n:pos}(fsio: !FS_IO | buf: !Text(n), cap: int(n), suffix: string):<!exn,!ref,!wrt> bool =
    config_path(buf, cap, getenv_or_empty(fsio | "HOME"), suffix)

// --- Dizinler ---
// Dizin kipi 0755 (sekizli) = 493. Dizin zaten varsa mkdir EEXIST ile basarisiz olur.
fn make_dir{n:pos}(fsio: !FS_IO | buf: !Text(n), cap: int(n), suffix: string):<!exn,!ref,!wrt> bool =
    if path_into(fsio | buf, cap, suffix) then
        ret_zero(c_mkdir(fsio | buf, 493u))
    else
        false

implement config_dirs(fsio | buf, cap) = let
    val a = make_dir(fsio | buf, cap, "/.config")
    val b = make_dir(fsio | buf, cap, "/.config/minepaint")
in
    ret_both(a, b)
end

// --- Acma, silme ---
fn file_open_at{n:pos}{k,m:int}(
    fsio: !FS_IO | path: !Text(n),
    mode: FileMode(m),
    f: &File(k, m)? >> opt(File(k, m), r == 0)
):<!exn,!ref,!wrt> #[r:int] OpenFate(r) = let
    val g = c_fopen{n}{k,m}(fsio | path, mode_text(mode))
in
    if file_is_open(g) then let
        val () = f := g
        prval () = opt_some{File(k, m)}(f)
    in
        OpenOk()
    end else let
        val () = if c_file_drop_null(g) then () else ()
        prval () = opt_none{File(k, m)}(f)
    in
        OpenFailed()
    end
end

implement config_open{n}{k,m}(fsio | buf, cap, which, mode, f) =
    if path_into(fsio | buf, cap, config_suffix(which)) then
        file_open_at(fsio | buf, mode, f)
    else let
        prval () = opt_none{File(k, m)}(f)
    in
        OpenNoPath()
    end

implement config_remove(fsio | buf, cap, which) =
    if path_into(fsio | buf, cap, config_suffix(which)) then
        ret_zero(c_unlink(fsio | buf))
    else
        false

// --- Okuma, yazma, kapanis ---
implement file_close_ok(fsio | f) = let
    val (_ | r) = c_fclose(fsio | f)
in
    call_ok(r)
end

implement file_put(fsio | f, s) = ret_nonneg(c_fputs(fsio | s, f))

implement fgets{n}(fsio | b, cnt, f) = let
    val () = text_unseal(b)
    val r = c_fgets_raw(fsio | b, cnt, f)
    val () = text_seal(b, cnt)
in
    ptr_isnot_null(r)
end

// Hata gostergesi yoksa fgets'in false donmesinin tek nedeni dosya sonudur (feof ayrica sorulmaz).
implement file_read_stop(fsio | f) =
    if ret_zero(c_ferror(fsio | f)) then
        ReadStopEof()
    else
        ReadStopError()

// --- Kalici yazim ---
// Sonuc 0 ise dosyanin butun icerigi diske inmistir (kanit), degilse basarisiz cagrinin donusudur.
fn sync_to_disk{l:agz}{k:int}(
    fsio: !FS_IO | f: !FileP(l, k, fm_create)
):<!exn,!ref,!wrt> [r:int] (option_p(FILE_SYNCED(l, k), r == 0) | int(r)) = let
    val (pf | r) = c_fflush(fsio | f)
in
    if call_ok(r) then let
        prval Some_p(flushed) = pf
        val (of_file | d) = c_fileno(fsio | f)
    in
        c_fsync(fsio, flushed, of_file | d)
    end else
        (None_p() | r)
end

implement file_commit(fsio | f) = let
    val (ps | s) = sync_to_disk(fsio | f)
    val (pc | c) = c_fclose(fsio | f)
in
    if not(call_ok(s)) then
        (None_v() | CommitSyncFailed())
    else if not(call_ok(c)) then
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
    val a = path_into(fsio | tmp, ncap, config_suffix(ConfigSessionTmp()))
    val b = path_into(fsio | dst, mcap, config_suffix(ConfigSession()))
in
    if ret_both(a, b) then
        ret_zero(c_rename(fsio | tmp, dst))
    else
        false
end
