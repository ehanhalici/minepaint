// src/win_wl/sock_pure.dats
// SAF: soket yolunun kurulmasi (yuz: win_wl/sock_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/airlock.hats"
staload "win_wl/sock_pure.sats"

#define SLASH '/'

// s'nin i'den sonraki baytlari k'den baslayarak yazilir; NUL'a yer kalmayinca durur. Donus: yazilan yer, sigdi mi.
fun put_str{n,i:nat | i <= n}{k:nat | i <= k; k < SUN_PATH_N} .<SUN_PATH_N-k>. (
    p: &(@[char][SUN_PATH_N]), k: int(k), s: string(n), i: size_t(i)
):<!wrt> [m:nat | m < SUN_PATH_N] @(int(m), bool) =
    if string_is_atend(s, i) then
        @(k, true)
    else if k + 1 < SUN_PATH_N then let
        val () = p.[k] := string_get_at(s, i)
    in
        put_str(p, k + 1, s, bounded_zsucc(i))
    end else
        @(k, false)

fn put{k:nat | k < SUN_PATH_N}(
    p: &(@[char][SUN_PATH_N]), k: int(k), s: string
):<!wrt> [m:nat | m < SUN_PATH_N] @(int(m), bool) = put_str(p, k, airlock_string(s), i2sz(0))

fn starts_slash(s: string):<> bool = let
    val s1 = airlock_string(s)
in
    if string_isnot_empty(s1) then string_get_at(s1, i2sz(0)) = SLASH else false
end

fn is_empty(s: string):<> bool = string_is_empty(airlock_string(s))

implement sun_path_set(p, dir, name) = let
    val () = array_initize_elt<char>(p, i2sz(SUN_PATH_N), '\000')
    val nm = (if is_empty(name) then "wayland-0" else name): string
in
    if starts_slash(nm) then let
        val @(_, ok) = put(p, 0, nm)
    in
        ok
    end else if is_empty(dir) then
        false
    else let
        val @(a, ok1) = put(p, 0, dir)
        val @(b, ok2) = put(p, a, "/")
        val @(_, ok3) = put(p, b, nm)
    in
        ok1 * ok2 * ok3
    end
end

implement some_bytes(n) = n > 0

implement call_ok(r) = r = 0

implement size_holds(r, s, n) = if r = 0 then g1int2int_int_lint(n) <= s else false

implement has_room(e, n) = e < n

implement poll_ready(r) = r > 0

// bit ikinin kuvvetidir: flags / bit tekse bit kuruludur. Negatif bayrak degeri olmaz; olursa kesilmis sayilir.
implement rights_cut(flags0, bit0) = let
    val flags = airlock_int(flags0)
    val bit = airlock_int(bit0)
in
    if (flags >= 0) * (bit > 0) then let
        val q = flags / bit
    in
        if q >= 0 then q mod 2 > 0 else true
    end else
        true
end
