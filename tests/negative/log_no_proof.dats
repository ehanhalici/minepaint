// G21/G27: log_error LOG_IO kaniti olmadan cagrilamaz.
// modul: sys
// beklenen: proof arity mismatch: the function requires 1 proof arguments
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/capability.sats"
staload "sys/log_io.sats"

fn bad(): void = log_error("event=x status=failed")
