// src/os_posix/posix.sats
// POSIX isletim sistemi arka ucunun TEK C yuzu: saat, uyku, gunluk (kural G16). Kapali dizindir (kural M005).
staload "sys/clock_io.sats"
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
