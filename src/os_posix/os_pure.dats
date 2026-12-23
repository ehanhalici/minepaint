// src/os_posix/os_pure.dats
// SAF: yuz os_posix/os_pure.sats.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
staload "sys/buf.sats"
staload "sys/fs_io.sats"
staload "sys/nzfloat.sats"
staload "sys/ret.sats"
staload "sys/text_io.sats"
staload "os_posix/os_pure.sats"
#include "sys/bounded_uint.hats"
#include "sys/narrow.hats"

implement timespec_seconds(sec, nsec) = let
    val s = lint2double_round(sec)
    val n = lint2double_round(nsec)
in
    g0float_add_double(s, dlit_div(n, FL_1000000000()))
end

implement usec_to_sec(usec) = g0uint2int_uint_lint(g1uint_div_uint(usec, 1000000u))

implement usec_to_nsec(usec) =
    g0uint2int_uint_lint(bounded_umul(g1uint_mod_uint(usec, 1000000u), 1000u))

implement call_ok(r) = r = 0

implement config_suffix(which) =
    case+ which of
    | ConfigSession() => "/.config/minepaint/session.conf"
    | ConfigSessionTmp() => "/.config/minepaint/session.conf.tmp"

implement mode_text(mode) =
    case+ mode of
    | FileRead() => "r"
    | FileCreate() => "w"

implement config_path(buf, cap, home, suffix) =
    if airlock_cstr_len(home) > 0 then
        ret_fits(mp_format_path(buf, cap, home, suffix), cap)
    else
        false
