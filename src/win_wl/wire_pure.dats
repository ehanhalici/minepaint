// src/win_wl/wire_pure.dats
// SAF: Wayland tel bicimi (yuz: win_wl/wire_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
staload "win_wl/wire_pure.sats"

fn byte_u{n,i:nat | i < n; n <= IN_CAP}(b: !Bytes(n), i: int(i)):<> [w:nat | w <= 255] uint(w) =
    g1int2uint_int_uint(uchar2int1(b[i]))

implement wire_word(b, i) = let
    val b0 = byte_u(b, i)
    val b1 = byte_u(b, i + 1)
    val b2 = byte_u(b, i + 2)
    val b3 = byte_u(b, i + 3)
    val lo = bounded_uadd(b0, bounded_umul(b1, 256u))
    val hi = bounded_uadd(b2, bounded_umul(b3, 256u))
in
    bounded_uadd(lo, bounded_umul(hi, 65536u))
end

fn put_byte{n,i,w:nat | i < n; w <= 255}(b: !Bytes(n), i: int(i), w: uint(w)):<!wrt> void =
    b[i] := uchar_of_byte(uint2int_exact(w))

implement wire_put(b, i, w) = let
    val hi = w / 65536u
    val lo = w mod 65536u
in
    put_byte(b, i, lo mod 256u);
    put_byte(b, i + 1, lo / 256u);
    put_byte(b, i + 2, hi mod 256u);
    put_byte(b, i + 3, hi / 256u)
end

implement word_of_int(i) =
    if i >= 0 then
        g1int2uint_int_uint(i)
    else let
        val k = g1int2uint_int_uint(~(i + 1))
    in
        4294967295u - k
    end

implement int_of_word(w) =
    if w <= 2147483647u then
        uint2int_exact(w)
    else let
        val k = 4294967295u - w
    in
        ~(uint2int_exact(k)) - 1
    end

implement msg_head(b, s, e) =
    if s + 8 <= e then let
        val obj = wire_word(b, s)
        val h = wire_word(b, s + 4)
        val size = uint2int_exact(h / 65536u)
        val opc = uint2int_exact(h mod 65536u)
        val q = size / 4
    in
        if (size >= 8) * (size = 4 * q) then (
            if s + size <= e then
                @{st = 2, obj = obj, opc = opc, size = size}
            else
                @{st = 0, obj = obj, opc = opc, size = 0}
        ) else
            @{st = 1, obj = obj, opc = opc, size = 0}
    end else
        @{st = 0, obj = 0u, opc = 0, size = 0}

implement arg_span(b, i, e) = let
    val u = wire_word(b, i)
in
    if u <= 65532u then let
        val len = uint2int_exact(u)
        val next = i + 4 + ((len + 3) / 4) * 4
    in
        if next <= e then @{ok = true, len = len, next = next} else @{ok = false, len = 0, next = e}
    end else
        @{ok = false, len = 0, next = e}
end

// Bayt bayt ileri kopya: hedef her zaman kaynagin gerisindedir (j <= i), okunmamis bayt ezilmez. Olcu e - i.
fun shift_down{n:int}{j,i,e:nat | j <= i; i <= e; e <= n; n <= IN_CAP} .<e - i>. (
    b: !Bytes(n),
    j: int(j),
    i: int(i),
    e: int(e)
):<!wrt> void =
    if i < e then let
        val c = b[i]
        val () = b[j] := c
    in
        shift_down(b, j + 1, i + 1, e)
    end else
        ()

implement bytes_compact(b, s, e) = 
    if s > 0 then let
        val () = shift_down(b, 0, s, e)
    in
        e - s
    end else
        e

implement out_compact(b, s, e) = 
    if s > 0 then let
        val () = shift_down(b, 0, s, e)
    in
        e - s
    end else
        e

// Olcu: len - k.
fun same_from{i,len,k,m:nat | i + len <= IN_CAP; k <= len; k <= m} .<len - k>. (
    b: !Bytes(IN_CAP),
    i: int(i),
    len: int(len),
    k: int(k),
    s: string(m)
):<> bool =
    if k < len then let
        val c = uchar2char0(b[i + k])
    in
        if string_is_atend(s, k) then
            (c = '\000') * (k + 1 = len)
        else if c = string_get_at_gint(s, k) then
            same_from(b, i, len, k + 1, s)
        else
            false
    end else
        false

implement bytes_are(b, i, len, s) = same_from(b, i, len, 0, s)
