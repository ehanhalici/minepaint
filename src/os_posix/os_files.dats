// src/os_posix/os_files.dats
// Ayar dosyalari (yuz: sys/fs_io.sats), POSIX: HOME altinda, atomik yer degistirme rename(2) ile.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "sys/fs_io.sats"
staload "sys/ret.sats"
staload "sys/stdio.sats"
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
    file_got(g, f)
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

// --- Diske indirme, yerine koyma ---
implement file_to_disk(fsio, flushed | f) = let
    val (of_file | d) = c_fileno(fsio | f)
in
    c_fsync(fsio, flushed, of_file | d)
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
