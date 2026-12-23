// src/win_wl/gpu_pure.dats
// SAF: bicim tablosu (yuz: win_wl/gpu_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
staload "win_wl/wire_pure.sats"
staload "win_wl/proto_pure.sats"
staload "win_wl/gpu_pure.sats"

implement mod_at(t, i) = t[i]

implement mod_implicit(hi, lo) = (hi = DRM_FORMAT_MOD_INVALID_HI) * (lo = DRM_FORMAT_MOD_INVALID_LO)

fn mod_set{c:nat | c < MOD_N}(t: !ModTab, c: int(c), e: ModEnt):<!wrt> void = t[c] := e

// Satir i tablonun [16 i, 16 i + 16) baytlaridir. Olcu: n - 16 i.
fun scan_from{n:nat | n <= IN_CAP}{i,c:nat | c <= i; c <= MOD_N; 16 * i <= n} .<n - 16 * i>. (
    b: !Bytes(n), n: int(n), t: !ModTab, i: int(i), c: int(c)
):<!wrt> natLte(MOD_N) =
    if (16 * i + 16 <= n) * (c < MOD_N) then (
        if wire_word(b, 16 * i) = DRM_FORMAT_XRGB8888 then let
            val lo = wire_word(b, 16 * i + 8)
            val hi = wire_word(b, 16 * i + 12)
            val () = mod_set(t, c, @{ix = i, hi = hi, lo = lo, use = false})
        in
            scan_from(b, n, t, i + 1, c + 1)
        end else
            scan_from(b, n, t, i + 1, c)
    ) else
        c

implement gpu_scan(b, n, t) = scan_from(b, n, t, 0, 0)

// Satir numaralari tabloda bir kez gecer: ilk eslesmede durulur. Olcu: c - j.
fun mark_one{c:nat | c <= MOD_N}{j:nat | j <= c} .<c - j>. (t: !ModTab, ix: natLt(65536), c: int(c), j: int(j)):<!wrt> void =
    if j < c then let
        val e = t[j]
    in
        if e.ix = ix then t[j] := @{ix = e.ix, hi = e.hi, lo = e.lo, use = true} else mark_one(t, ix, c, j + 1)
    end else
        ()

fn half_at{i:nat | i + 2 <= IN_CAP}(b: !Bytes(IN_CAP), i: int(i)):<> natLt(65536) = uchar2int1(b[i]) + 256 * uchar2int1(b[i + 1])

// Olcu: e - i.
fun mark_from{i,e:nat | i <= e; e <= IN_CAP} .<e - i>. (
    b: !Bytes(IN_CAP), i: int(i), e: int(e), t: !ModTab, c: natLte(MOD_N)
):<!wrt> void =
    if i + 2 <= e then let
        val () = mark_one(t, half_at(b, i), c, 0)
    in
        mark_from(b, i + 2, e, t, c)
    end else
        ()

implement gpu_mark(b, at, len, t, c) = mark_from(b, at, at + len, t, c)
