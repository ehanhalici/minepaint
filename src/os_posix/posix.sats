// src/os_posix/posix.sats
// POSIX isletim sistemi arka ucunun TEK C yuzu: saat, uyku, gunluk, dosya (kural G16; acik dosyanin ISO C yuzu sys/stdio.sats). Kapali dizindir (kural M005).
staload "sys/buf.sats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "sys/stdio.sats"

// Saat ve uyku dogrudan libc'ye baglanir (C yardimcisi yoktur). struct timespec LP64'te iki `long` alanlidir
// (time_t, long).
typedef mp_timespec = $extype_struct "struct timespec" of {
    tv_sec = lint,
    tv_nsec = lint
}

macdef CLOCK_MONOTONIC = $extval(int, "CLOCK_MONOTONIC")
fun c_clock_gettime(pf: !CLOCK_IO | clk: int, ts: &mp_timespec):<!exn,!ref,!wrt> int = "mac#clock_gettime"
fun c_nanosleep(pf: !CLOCK_IO | req: &mp_timespec, rem: ptr null):<!exn,!ref,!wrt> int = "mac#nanosleep"

// fprintln!(stderr_ref, msg)'in actigi iki prelude C islevi (atspre_fprint_string + atspre_fprint_newline: fprintf "%s",
// fprintf "\n" + fflush) etkisi acik yazilmis baglamalarla cagrilir: prelude bildirimi etkisizdir (tum etkiler, ntm
// dahil) ve G/C kumesine (sys/EFFECTS.md) sigmaz.
fun c_fprint_string(
    pf: !LOG_IO | out: FILEref,
    s: string
):<!exn,!ref,!wrt> void = "mac#atspre_fprint_string"
fun c_fprint_newline(pf: !LOG_IO | out: FILEref):<!exn,!ref,!wrt> void = "mac#atspre_fprint_newline"

// --- Dosyalar ---
// GUVENILEN: path, k dosyasinin yoludur ve mode, m kipinin metnidir (os_files.dats config_open ikisini de k ve m'den kurar).
fun c_fopen{n:int}{k,m:int}(
    pf: !FS_IO | path: !Text(n),
    mode: string
):<!exn,!ref,!wrt> [l:agez] FileP(l, k, m) = "mac#fopen"

// Diske indirme: fsync yalniz bosaltilmis tampondan (FLUSHED, sys/stdio.sats) ve ayni dosyanin taniticisiyla (FD_OF) sonra
// cagrilir; 0 donusu POSIX'in sozuyle FILE_SYNCED'dir.
absprop FD_OF(l:addr, d:int)
fun c_fileno{l:agz}{k,m:int}(pf: !FS_IO | f: !FileP(l, k, m)):<!exn,!ref,!wrt> [d:int] (FD_OF(l, d) | int(d)) = "mac#fileno"
fun c_fsync{l:addr}{k,d:int}(
    pf: !FS_IO, flushed: FLUSHED(l, k), of_file: FD_OF(l, d) | d: int(d)
):<!exn,!ref,!wrt> [r:int] (option_p(FILE_SYNCED(l, k), r == 0) | int(r)) = "mac#fsync"

fun c_mkdir{n:int}(pf: !FS_IO | path: !Text(n), mode: uint):<!exn,!ref,!wrt> int = "mac#mkdir"
fun c_unlink{n:int}(pf: !FS_IO | path: !Text(n)):<!exn,!ref,!wrt> int = "mac#unlink"
fun c_rename{n,m:int}(pf: !FS_IO | old: !Text(n), new: !Text(m)):<!exn,!ref,!wrt> int = "mac#rename"
