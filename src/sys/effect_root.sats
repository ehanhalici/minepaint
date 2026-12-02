// src/sys/effect_root.sats
// Ortam etkilerinin koku (LOG, CLOCK, FS): kanitlar yalniz sys/effect_root.dats icinde uretilir ve tuketilir.
staload "sys/log_io.sats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"

fun env_open():<!exn,!ref,!wrt>(LOG_IO, CLOCK_IO, FS_IO | void) = "ext#env_open"
fun env_close(logio: LOG_IO, clk: CLOCK_IO, fsio: FS_IO |):<!exn,!ref,!wrt> void = "ext#env_close"
