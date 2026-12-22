// src/sys/ascii_ci.dats
// SAF: ASCII alt dizge aramasi (sys/ascii_ci.sats). Her okuma tipte kanitli indeksledir (string: i < n ya da
// string_is_atend ile i == n; Text: i < ilk NUL < n); donguler metriklidir (yakit yok).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/airlock.hats"
staload "sys/buf.sats"
staload "sys/ascii_ci.sats"

implement ascii_fold(c) = if (c >= 65) * (c <= 90) then c + 32 else c

// char'in bayt kodu. Aralik TIPTEN gelir (Char = [c:int8] char(c), prelude): char2int1 yalniz genisletir (daraltan ya da
// isaret degistiren donusum yok), isaretli char'in negatif kodu 256 eklenerek bayta cevrilir. Ret / varsayilan kolu yoktur.
fn byte_of(c: char):<> ByteCode = let
    val k = char2int1(airlock_char(c))
in
    if k >= 0 then k else k + 256
end

fn same_ci(a: char, b: char):<> bool = ascii_fold(byte_of(a)) = ascii_fold(byte_of(b))

// p[j ..], h[i + j ..] ile basliyor mu (olcu m - j).
fun str_match{n:nat}{m:nat | m <= ASCII_NEEDLE_MAX}{i,j:nat | i <= ASCII_SCAN_MAX; j <= m; i + j <= n} .<m-j>. (
    h: string(n),
    p: string(m),
    i: int(i),
    j: int(j)
):<> bool =
    if string_is_atend(p, j) then true
    else if string_is_atend(h, i + j) then false
    else if same_ci(string_get_at(h, i + j), string_get_at(p, j)) then str_match(h, p, i, j + 1)
    else false

// h'nin i. konumundan baslayarak ilk eslesme (olcu ASCII_SCAN_MAX - i). Sondaki bos konum da denenir (bos aranan).
fun str_find{n:nat}{m:nat | m <= ASCII_NEEDLE_MAX}{i:nat | i <= ASCII_SCAN_MAX; i <= n} .<ASCII_SCAN_MAX-i>. (
    h: string(n),
    p: string(m),
    i: int(i)
):<> bool =
    if str_match(h, p, i, 0) then true
    else if string_is_atend(h, i) then false
    else if i < ASCII_SCAN_MAX then str_find(h, p, i + 1)
    else false

implement str_has_ci(h, p) = str_find(airlock_string(h), p, 0)

// Ayni iki dongu, uzunlugu l olan metin icin (l < n: text_at okumasi muhurlu tamponun icinde).
fun text_match
    {n:pos | n <= ASCII_SCAN_MAX}{l:nat | l < n}{m:nat | m <= ASCII_NEEDLE_MAX}{i,j:nat | j <= m; i + j <= l}
    .<m-j>.
(
    h: !Text(n),
    l: int(l),
    p: string(m),
    i: int(i),
    j: int(j)
):<> bool =
    if string_is_atend(p, j) then true
    else if i + j >= l then false
    else if same_ci(text_at{n,i+j}(h, i + j), string_get_at(p, j)) then text_match(h, l, p, i, j + 1)
    else false

fun text_find
    {n:pos | n <= ASCII_SCAN_MAX}{l:nat | l < n}{m:nat | m <= ASCII_NEEDLE_MAX}{i:nat | i <= l}
    .<l-i>.
(
    h: !Text(n),
    l: int(l),
    p: string(m),
    i: int(i)
):<> bool =
    if text_match(h, l, p, i, 0) then true
    else if i < l then text_find(h, l, p, i + 1)
    else false

implement text_has_ci(h, n, p) = text_find(h, text_len(h, n), p, 0)
