// src/ui/ui_scale.dats
// HiDPI olceginin saf cekirdegi (yuz: ui/ui.sats): `Xft.dpi` X kaynagi satirinin ayristiricisi (sscanf yok, tahsis yok,
// tampon yalniz text_at ile okunur) ve dock'un fiziksel genisligi. Kaynak dizgesinin okunmasi ve ret logu kabuktadir
// (window/window.dats read_ui_scale, window/events.dats load_ui_scale).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/buf.sats"
staload "sys/screen_px.sats"
staload "ui/ui.sats"

// Ayristirilan tamsayi kismi bu degerde doyar: 1000 ve ustu her deger zaten araligin (<= 299) disindadir.
#define DPI_SAT 10000
// Tampon kapasitesinin tavani (ui.sats ui_scale_parse; indeks aritmetigi int icinde).
stadef XRM_N_MAX = 65536

// Bayt i: i + 1 < n ise tamponun bayti; tamponun son bayti (tipte NUL) ve otesi NUL sayilir.
fn byte_at{n:int | 2 <= n; n <= XRM_N_MAX}{i:nat | i <= n + 8}(b: !Text(n), n: int(n), i: int(i)):<> char =
    if i + 1 < n then text_at(b, i) else '\000'

fn is_blank(c: char):<> bool = (c = ' ') || (c = '\t')

// Ondalik rakamin degeri; rakam degilse ~1.
fn digit_of(c: char):<> [d:int | ~1 <= d; d <= 9] int(d) =
    if c = '0' then 0
    else if c = '1' then 1
    else if c = '2' then 2
    else if c = '3' then 3
    else if c = '4' then 4
    else if c = '5' then 5
    else if c = '6' then 6
    else if c = '7' then 7
    else if c = '8' then 8
    else if c = '9' then 9
    else ~1

// Satir i'de `Xft.dpi:` ile basliyor mu (8 bayt; dizge sonu NUL oldugundan erken biten satir eslesmez).
fn prefix_at{n:int | 2 <= n; n <= XRM_N_MAX}{i:nat | i < n}(b: !Text(n), n: int(n), i: int(i)):<> bool =
    (byte_at(b, n, i) = 'X') * (byte_at(b, n, i + 1) = 'f') * (byte_at(b, n, i + 2) = 't')
    * (byte_at(b, n, i + 3) = '.') * (byte_at(b, n, i + 4) = 'd') * (byte_at(b, n, i + 5) = 'p')
    * (byte_at(b, n, i + 6) = 'i') * (byte_at(b, n, i + 7) = ':')

// i'den baslayan bosluk/sekme dizisinin sonu (olcu n - i).
fun skip_blank{n:int | 2 <= n; n <= XRM_N_MAX}{i:nat | i < n} .<n - i>. (
    b: !Text(n),
    n: int(n),
    i: int(i)
):<> [j:int | i <= j; j < n] int(j) =
    if i + 1 < n then (if is_blank(text_at(b, i)) then skip_blank(b, n, i + 1) else i) else i

// Rakam dizisi: sonu ve degeri (v * 10 + d; v 1000'e ulasinca DPI_SAT'ta doyar).
typedef Digits(i:int, n:int) = [j:int | i <= j; j < n][v:nat | v <= DPI_SAT] @(int(j), int(v))

fn push_digit{v:nat | v <= DPI_SAT}{d:nat | d <= 9}(v: int(v), d: int(d)):<> [w:nat | w <= DPI_SAT] int(w) =
    if v < 1000 then v * 10 + d else DPI_SAT

fun digits{n:int | 2 <= n; n <= XRM_N_MAX}{i:nat | i < n}{v:nat | v <= DPI_SAT} .<n - i>. (
    b: !Text(n),
    n: int(n),
    i: int(i),
    v: int(v)
):<> Digits(i, n) =
    if i + 1 < n then let
        val d = digit_of(text_at(b, i))
    in
        if d >= 0 then digits(b, n, i + 1, push_digit(v, d)) else @(i, v)
    end else
        @(i, v)

// Noktadan sonraki rakamlar (j: nokta): en az bir rakam varsa rakamlarin sonu, yoksa ~1 (bicim bozuk).
fn fraction_digits{n:int | 2 <= n; n <= XRM_N_MAX}{j:nat | j + 1 < n}(
    b: !Text(n),
    n: int(n),
    j: int(j)
):<> [k:int | k == ~1 || (j < k && k < n)] int(k) = let
    val @(e, _) = digits(b, n, j + 1, 0)
in
    if e > j + 1 then e else ~1
end

// Kesirli kisim: '.' yoksa j; '.' ve en az bir rakam varsa rakamlarin sonu; '.' rakamsizsa ~1 (bicim bozuk).
fn fraction_end{n:int | 2 <= n; n <= XRM_N_MAX}{j:nat | j < n}(
    b: !Text(n),
    n: int(n),
    j: int(j)
):<> [k:int | k == ~1 || (j <= k && k < n)] int(k) =
    if byte_at(b, n, j) != '.' then j
    else if j + 1 < n then fraction_digits(b, n, j)
    else ~1

// Satir sonu: '\n' ya da dizge sonu; dizge sonu yalniz tampon dolu degilse (NUL son bayttan once: k + 1 < n).
fn line_ends{n:int | 2 <= n; n <= XRM_N_MAX}{k:nat | k < n}(b: !Text(n), n: int(n), k: int(k)):<> bool = let
    val c = byte_at(b, n, k)
in
    (c = '\n') || ((c = '\000') && (k + 1 < n))
end

fn scale_reject():<> ScaleRead = @{q = 4, verdict = ScaleMissing()}

implement ui_scale_missing() = scale_reject()

// q = round(d / 24) yarim yukari = (d + 12) / 24; [4, 12] disi ret (kirpma yok).
fn scale_of_dpi{v:nat | v <= DPI_SAT}(v: int(v)):<> ScaleRead = let
    val q = (v + 12) / 24
in
    if (q >= 4) * (q <= 12) then @{q = q, verdict = ScaleAccepted()} else @{q = 4, verdict = ScaleOutOfRange()}
end

// Sayidan sonra (f: kesirli kismin sonu; ~1 bicim bozuk) yalniz bosluk/sekme ve satir sonu.
fn tail_ok{n:int | 2 <= n; n <= XRM_N_MAX}{f:int | f == ~1 || (0 <= f && f < n)}(
    b: !Text(n),
    n: int(n),
    f: int(f)
):<> bool =
    if f >= 0 then line_ends(b, n, skip_blank(b, n, f)) else false

// `Xft.dpi:`'den sonraki deger (i: iki noktanin hemen sagi).
fn value_at{n:int | 2 <= n; n <= XRM_N_MAX}{i:nat | i <= n + 8}(b: !Text(n), n: int(n), i: int(i)):<> ScaleRead =
    if i < n then let
        val j = skip_blank(b, n, i)
        val @(e, v) = digits(b, n, j, 0)
    in
        if (e > j) * tail_ok(b, n, fraction_end(b, n, e)) then scale_of_dpi(v) else scale_reject()
    end else
        scale_reject()

// i bir satirin basi mi: 0 ya da bir '\n'in hemen sagi.
fn line_start{n:int | 2 <= n; n <= XRM_N_MAX}{i:nat | i < n}(b: !Text(n), n: int(n), i: int(i)):<> bool =
    if i > 0 then text_at(b, i - 1) = '\n' else true

// `Xft.dpi:` ile baslayan ilk satirin basi; dizge (NUL ya da son bayt) biterse ~1. Tek gecis: her konumda satir basi ve
// onek sinanir (satir basi olmayan konumda onek aranmaz), deger ayristirmasi donguden sonra bir kez yapilir.
fun find_dpi{n:int | 2 <= n; n <= XRM_N_MAX}{i:nat | i < n} .<n - i>. (
    b: !Text(n),
    n: int(n),
    i: int(i)
):<> [k:int | k == ~1 || (i <= k && k < n)] int(k) =
    if line_start(b, n, i) * prefix_at(b, n, i) then i
    else if i + 1 >= n then ~1
    else if text_at(b, i) = '\000' then ~1
    else find_dpi(b, n, i + 1)

// Ilk `Xft.dpi:` satiri karar verir; satir yoksa ScaleMissing.
implement ui_scale_parse(b, n) = let
    val k = find_dpi(b, n, 0)
in
    if k >= 0 then value_at(b, n, k + 8) else scale_reject()
end

implement ui_dock_px(q) = (DOCK_W * q) / 4

implement ui_min_window_w(q) = ui_dock_px(q) + 200
