// src/os_posix/os_log.dats
// Hata gunlugu (yuz: sys/log_io.sats): stderr, satir basina bir fflush.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/log_io.sats"
staload "os_posix/posix.sats"

implement log_error(logio | msg) = let
    val () = c_fprint_string(logio | stderr_ref, msg)
in
    c_fprint_newline(logio | stderr_ref)
end
