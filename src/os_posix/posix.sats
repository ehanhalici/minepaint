// src/os_posix/posix.sats
// POSIX isletim sistemi arka ucunun TEK C yuzu: saat, uyku, gunluk, dosya (kural G16). Kapali dizindir (kural M005).
staload "sys/buf.sats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"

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
fun file_is_open{l:addr}{k,m:int}(f: !FileP(l, k, m)):<> bool(l > null) = "mac#atspre_ptr_isnot_null"
// Acilmamis (NULL) tutamaci prelude'un yan etkisiz `p == 0` testi tuketir: NULL bir kaynak degildir.
fun c_file_drop_null{l:addr | l <= null}{k,m:int}(f: FileP(l, k, m)):<> bool(l <= null) = "mac#atspre_ptr_is_null"

// Kalicilik zinciri: fsync yalniz bosaltilmis tampondan (FLUSHED) ve ayni dosyanin taniticisiyla (FD_OF) sonra cagrilir;
// 0 donusu POSIX'in sozuyle FILE_SYNCED'dir. fclose tutamaci her durumda tuketir.
absprop FLUSHED(l:addr, k:int)
absprop FD_OF(l:addr, d:int)
fun c_fflush{l:agz}{k:int}(
    pf: !FS_IO | f: !FileP(l, k, fm_create)
):<!exn,!ref,!wrt> [r:int] (option_p(FLUSHED(l, k), r == 0) | int(r)) = "mac#fflush"
fun c_fileno{l:agz}{k,m:int}(pf: !FS_IO | f: !FileP(l, k, m)):<!exn,!ref,!wrt> [d:int] (FD_OF(l, d) | int(d)) = "mac#fileno"
fun c_fsync{l:addr}{k,d:int}(
    pf: !FS_IO, flushed: FLUSHED(l, k), of_file: FD_OF(l, d) | d: int(d)
):<!exn,!ref,!wrt> [r:int] (option_p(FILE_SYNCED(l, k), r == 0) | int(r)) = "mac#fsync"
fun c_fclose{l:agz}{k,m:int}(
    pf: !FS_IO | f: FileP(l, k, m)
):<!exn,!ref,!wrt> [r:int] (option_p(FILE_CLOSED(l, k), r == 0) | int(r)) = "mac#fclose"

fun c_ferror{l:agz}{k,m:int}(pf: !FS_IO | f: !FileP(l, k, m)):<!exn,!ref,!wrt> int = "mac#ferror"
fun c_fputs{n:int}{l:agz}{k:int}(
    pf: !FS_IO | s: !Text(n),
    f: !FileP(l, k, fm_create)
):<!exn,!ref,!wrt> int = "mac#fputs"
// Yalniz muhursuz TextRaw(n) odunc alir (en cok n-1 bayt + NUL yazar). Donus C'nin `char *`'idir (NULL = dosya sonu ya
// da hata, aksi tampon).
fun c_fgets_raw{b:addr}{n:pos}{l:agz}{k:int}(
    pf: !FS_IO | buf: !TextRawAt(b, n),
    cnt: int(n),
    f: !FileP(l, k, fm_read)
):<!exn,!ref,!wrt> ptr = "mac#fgets"
fun c_mkdir{n:int}(pf: !FS_IO | path: !Text(n), mode: uint):<!exn,!ref,!wrt> int = "mac#mkdir"
fun c_unlink{n:int}(pf: !FS_IO | path: !Text(n)):<!exn,!ref,!wrt> int = "mac#unlink"
fun c_rename{n,m:int}(pf: !FS_IO | old: !Text(n), new: !Text(m)):<!exn,!ref,!wrt> int = "mac#rename"
