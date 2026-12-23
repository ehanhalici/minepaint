// src/os_win/os_win_pure.dats
// SAF: yuz os_win/os_win_pure.sats.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/bounded_uint.hats"
#include "sys/narrow.hats"
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"
staload "sys/nzfloat.sats"
staload "os_win/os_win_pure.sats"

// --- Saat ---
// kalan / f: ikisi de [0, 2^31) icinde tamsayi, bolen >= 1 (RangePos kolu).
fn tick_fraction{r,f:nat | r < f; f <= INT_MAX}(rem: int(r), f: int(f)):<> double = let
    val @(_, q) = dbl_range_div(int2double_exact(rem), int2double_exact(f))
in
    q
end

fn seconds_at{t:nat}{f:pos | f <= INT_MAX}(t: size_t(t), f: int(f)):<> TimeRead = let
    val hz = g1int2uint_int_size(f)
    val @(ok, sec) = size_int_try(g1uint_div_size(t, hz), 2147483647)
    val part = tick_fraction(size2int_exact(g1uint_mod_size(t, hz)), f)
in
    if ok then @(true, g0float_add_double(int2double_exact(sec), part)) else @(false, 0.0)
end

implement ticks_seconds(t, f) = let
    val @(ok, hz) = size_int_try(f, 2147483647)
in
    if hz <= 0 then @(false, 0.0) else if ok then seconds_at(airlock_size(t), hz) else @(false, 0.0)
end

// --- Uyku ---
// usec C'de `unsigned int`tir; ust kol erisilemez (os_win.sleep_units), yalniz tipe siniri ogretir.
fn usec_top{u:nat}(usec: uint(u)):<> [v:nat | v <= UINT_TOP; u > UINT_TOP || v == u] uint(v) =
    (* clamp: tip kurucusu; unsigned int zaten 2^32 - 1'i asamaz, ret anlami yok *)
    if usec <= 4294967295u then usec else 4294967295u

// k = -(u / 2) - (u mod 2) = -tavan(u / 2): en kucugu INT_MIN'dir. Kalan u - 2 * (u / 2) olarak alinir (tipte 0 ya da 1).
implement wait_due(usec) = let
    val u = usec_top(usec)
    val q = g1uint_div_uint(u, 2u)
    val odd = g1uint_sub_uint(u, bounded_umul(q, 2u))
    val k = bounded_sub(bounded_neg(uint2int_exact(q)), uint2int_exact(odd))
    prval pf = mul_make()
in
    wide_mul(pf | k, 20)
end

implement wait_ms(usec) = bounded_uadd(g1uint_div_uint(usec_top(usec), 1000u), 17u)

// --- C donusleri ---
implement win_true(r) = r != 0

implement crt_ok(r) = r = 0

implement units_written(r) = r > 0

implement dword_zero(r) = r = 0u

// --- Genis metin ---
primplement wide_drop{l}{n}{m}(pf) = let
    prval (head, rest) = wide_tail{l}{n}{m}(pf)
in
    wide_untail{l}{n}{m}(head, rest)
end

primplement path_drop{l}{n,b}(pf) =
    case+ pf of
    | PATH_BUILT(w) => wide_drop(w)
    | PATH_NONE(a) => a

primplement wide_tail{l}{n}{m}(pf) = let
    prval (WIDE_CAP(), head, nul, rest) = pf
in
    (head, array_v_cons(nul, rest))
end

primplement wide_untail{l}{n}{m}(head, tail) = array_v_unsplit{wch?}{l}{m,n - m}(head, tail)

primplement wide_join{l}{n}{m,k}(head, tail) = let
    prval (WIDE_CAP(), mid, nul, rest) = tail
in
    (WIDE_CAP(), array_v_unsplit(head, mid), nul, rest)
end

// --- Ayar yolu ---
implement config_suffix_win(which) =
    case+ which of
    | ConfigSession() => "\\MinePaint\\session.conf"
    | ConfigSessionTmp() => "\\MinePaint\\session.conf.tmp"

implement mode_text_win(mode) =
    case+ mode of
    | FileRead() => "rb"
    | FileCreate() => "wb"

implement path_room(cap, w) = bounded_min(cap, w)

implement env_found(r, c) =
    if r > 0u then r < g1int2uint_int_uint(c) else false

implement env_units(r, c) = uint2int_exact(r)

implement room_after(c, m) = c - m

// --- Gunluk ---
implement log_chunk(z) = if z <= i2sz(32768) then g1int2uint_int_uint(size2int_exact(z)) else 32768u

implement log_left(z) = z > i2sz(0)

implement wrote_some(r, w) = if r != 0 then w > 0u else false

fun drop{n:nat}{w:nat | w <= n} .<w>. (s: string(n), w: uint(w)):<> string(n - w) =
    if w > 0u then drop(string_tail(s), g1uint_pred_uint(w)) else s

implement text_rest(s, w) = drop(s, w)

implement size_rest(z, w) = g1uint_sub_size(z, g1uint2uint_uint_size(w))

implement text_sized(s) = let
    val s1 = airlock_string(s)
in
    @(s1, string1_length(s1))
end
