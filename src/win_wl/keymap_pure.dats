// src/win_wl/keymap_pure.dats
// SAF: xkb tus haritasi ayristiricisi (yuz: win_wl/keymap_pure.sats). Metin sozcuklere bolunur (scan) ve tek gecisli bir
// durum makinesi (advance) sozcukleri isler. Okunan bicim:
//   xkb_keycodes "..." { <AE01> = 10; alias <A> = <B>; ... };
//   xkb_symbols "..." { key <AE01> { [ 1, exclam ] };  key <X> { type= "T", symbols[Group1]= [ a, A ], actions[..]= [..] }; ... };
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
staload "win/win_event_pure.sats"
staload "win_wl/wire_pure.sats"
staload "win_wl/keymap_pure.sats"

// --- Sozcukler ---
datatype TokKind =
    | TokEnd
    | TokWord      // ad ya da sayi
    | TokKey       // <...>
    | TokText      // "..."
    | TokPunct     // tek bayt

// [at, at + len): sozcugun baytlari (ayraclar haric); next: sonraki aramanin yeri. ch: TokPunct'ta bayt.
typedef Tok(i:int, n:int) =
    [at,len:nat][next:int | at + len <= n; next <= n; i < next || next == n]
    @{kind = TokKind, at = int(at), len = int(len), next = int(next), ch = natLte(255)}

fn byte_at{n,i:nat | i < n; n <= KEYMAP_MAX}(b: &(@[Byte][n]), i: int(i)):<> natLte(255) = uchar2int1(b.[i])

fn within{c,lo,hi:nat}(c: int(c), lo: int(lo), hi: int(hi)):<> bool(lo <= c && c <= hi) = (c >= lo) * (c <= hi)

fn is_word_byte(c: natLte(255)):<> bool =
    within(c, 48, 57) || within(c, 65, 90) || within(c, 97, 122) || (c = 95)

fn is_space(c: natLte(255)):<> bool = (c = 32) || within(c, 9, 13)

// Sozcugun sonu. Olcu n - i.
fun word_end{n,i:nat | i <= n; n <= KEYMAP_MAX} .<n - i>. (
    b: &(@[Byte][n]),
    n: int(n),
    i: int(i)
):<> [j:int | i <= j; j <= n] int(j) =
    if i < n then (if is_word_byte(byte_at(b, i)) then word_end(b, n, i + 1) else i) else i

// stop baytinin yeri; yoksa n. Olcu n - i.
fun find_byte{n,i:nat | i <= n; n <= KEYMAP_MAX} .<n - i>. (
    b: &(@[Byte][n]),
    n: int(n),
    i: int(i),
    stop: natLte(255)
):<> [j:int | i <= j; j <= n] int(j) =
    if i < n then (if byte_at(b, i) = stop then i else find_byte(b, n, i + 1, stop)) else i

fn tok_end{i,n:nat | i <= n}(n: int(n), i: int(i)):<> Tok(i, n) =
    @{kind = TokEnd(), at = 0, len = 0, next = n, ch = 0}

// Ayracli sozcuk: acan bayt i'de, kapayan bayt stop.
fn tok_span{n,i:nat | i < n; n <= KEYMAP_MAX}(
    b: &(@[Byte][n]),
    n: int(n),
    i: int(i),
    stop: natLte(255),
    kind: TokKind
):<> Tok(i, n) = let
    val j = find_byte(b, n, i + 1, stop)
in
    if j < n then @{kind = kind, at = i + 1, len = j - i - 1, next = j + 1, ch = 0} else tok_end(n, i)
end

// Atlanan yer: bosluk ya da yorum satirinin (`//`, `#`; harita metninde `/` yalniz yorumda gecer) kalani.
datatype Skip =
    | SkipBlank
    | SkipLine

fn skip_after_line(c: natLte(255)):<> Skip = if c = 10 then SkipBlank() else SkipLine()

// i'den sonraki ilk sozcuk baytinin yeri; yoksa n. Olcu n - i.
fun skip{n,i:nat | i <= n; n <= KEYMAP_MAX} .<n - i>. (
    b: &(@[Byte][n]),
    n: int(n),
    i: int(i),
    s: Skip
):<> [j:int | i <= j; j <= n] int(j) =
    if i < n then let
        val c = byte_at(b, i)
    in
        case+ s of
        | SkipLine() => skip(b, n, i + 1, skip_after_line(c))
        | SkipBlank() =>
            if is_space(c) then skip(b, n, i + 1, SkipBlank())
            else if (c = 35) || (c = 47) then skip(b, n, i + 1, SkipLine())
            else i
    end else
        i

// i'den sonraki sozcuk.
fn scan{n,i0:nat | i0 <= n; n <= KEYMAP_MAX}(b: &(@[Byte][n]), n: int(n), i0: int(i0)):<> Tok(i0, n) = let
    val i = skip(b, n, i0, SkipBlank())
in
    if i < n then let
        val c = byte_at(b, i)
    in
        if is_word_byte(c) then let
            val j = word_end(b, n, i + 1)
        in
            @{kind = TokWord(), at = i, len = j - i, next = j, ch = 0}
        end else if c = 34 then
            tok_span(b, n, i, 34, TokText())
        else if c = 60 then
            tok_span(b, n, i, 62, TokKey())
        else
            @{kind = TokPunct(), at = i, len = 1, next = i + 1, ch = c}
    end else
        tok_end(n, i)
end

// Sozcuk tam s mi? Olcu m - k.
fun word_eq{n,at,len,k,m:nat | at + len <= n; n <= KEYMAP_MAX; k <= m; k <= len; m <= 32} .<m - k>. (
    b: &(@[Byte][n]),
    at: int(at),
    len: int(len),
    k: int(k),
    s: string(m)
):<> bool =
    if string_is_atend(s, k) then
        k = len
    else if k < len then (
        if uchar2char0(b.[at + k]) = string_get_at_gint(s, k) then word_eq(b, at, len, k + 1, s) else false
    ) else
        false

// Ondalik sayi, 10000'de doyar; rakam olmayan bayt ~1. Olcu len - k.
fun number{n,at,len,k,v:nat | at + len <= n; n <= KEYMAP_MAX; k <= len; v <= 10000} .<len - k>. (
    b: &(@[Byte][n]),
    at: int(at),
    len: int(len),
    k: int(k),
    v: int(v)
):<> [r:int | ~1 <= r; r <= 10000] int(r) =
    if k < len then let
        val c = byte_at(b, at + k)
    in
        if within(c, 48, 57) then
            (if v < 1000 then number(b, at, len, k + 1, v * 10 + (c - 48)) else 10000)
        else
            ~1
    end else
        v

// Tus adi (en cok 4 bayt) bir sozcuge paketlenir; bos ya da uzun ad 0.
fn key_byte{n,at,len,k:nat | at + len <= n; n <= KEYMAP_MAX}(
    b: &(@[Byte][n]),
    at: int(at),
    len: int(len),
    k: int(k)
):<> [w:nat | w <= 255] uint(w) =
    if k < len then g1int2uint_int_uint(byte_at(b, at + k)) else 0u

fn key_word{n,at,len:nat | at + len <= n; n <= KEYMAP_MAX}(b: &(@[Byte][n]), at: int(at), len: int(len)):<> Word =
    if len <= 4 then let
        val lo = bounded_uadd(key_byte(b, at, len, 0), bounded_umul(key_byte(b, at, len, 1), 256u))
        val hi = bounded_uadd(key_byte(b, at, len, 2), bounded_umul(key_byte(b, at, len, 3), 256u))
    in
        bounded_uadd(lo, bounded_umul(hi, 65536u))
    end else
        0u

// --- Tus sinifi ---
// Tek harfli adlar: rakam, a-f, z; buyuk harf kendi kucugu.
fn letter_class(c: natLte(255)):<> KeyCls =
    if within(c, 48, 57) || within(c, 97, 102) || (c = 122) then
        (if c <= 127 then c else 0)
    else if within(c, 65, 70) then
        c + 32
    else if c = 90 then
        122
    else
        0

// Onaltilik rakamin degeri; degilse ~1.
fn hex_digit(c: natLte(255)):<> [d:int | ~1 <= d; d <= 15] int(d) =
    if within(c, 48, 57) then c - 48
    else if within(c, 97, 102) then c - 87
    else if within(c, 65, 70) then c - 55
    else ~1

// `0x..` keysym kodu, 65536'da doyar; bozuk rakam 0 (NoSymbol). Olcu len - k.
fun hex_code{n,at,len,k,v:nat | at + len <= n; n <= KEYMAP_MAX; k <= len; v <= 65536} .<len - k>. (
    b: &(@[Byte][n]),
    at: int(at),
    len: int(len),
    k: int(k),
    v: int(v)
):<> natLte(65536) =
    if k < len then let
        val d = hex_digit(byte_at(b, at + k))
    in
        if d >= 0 then
            (if v < 4096 then hex_code(b, at, len, k + 1, v * 16 + d) else 65536)
        else
            0
    end else
        v

// Keysym kodu (X11/keysymdef.h): Latin-1 kodun kendisi, 0xff08 BackSpace, 0xff0d Return, 0xff8d KP_Enter, 0xff1b Escape.
fn code_class(v: natLte(65536)):<> KeyCls =
    if v = 32 then 32
    else if v <= 255 then letter_class(v)
    else if v = 65288 then 8
    else if (v = 65293) || (v = 65421) then 13
    else if v = 65307 then 27
    else 0

fn name_class{n,at,len:nat | at + len <= n; n <= KEYMAP_MAX}(b: &(@[Byte][n]), at: int(at), len: int(len)):<> KeyCls =
    if word_eq(b, at, len, 0, "Escape") then 27
    else if word_eq(b, at, len, 0, "space") then 32
    else if word_eq(b, at, len, 0, "BackSpace") then 8
    else if word_eq(b, at, len, 0, "Return") then 13
    else if word_eq(b, at, len, 0, "KP_Enter") then 13
    else 0

// Keysym adla (`Escape`, `a`, `1`) ya da kodla (`0xff1b`; libxkbcommon >= 1.13'un varsayilani) yazilir.
fn sym_class{n,at,len:nat | at + len <= n; n <= KEYMAP_MAX}(b: &(@[Byte][n]), at: int(at), len: int(len)):<> KeyCls =
    if len > 2 then (
        if (byte_at(b, at) = 48) && (byte_at(b, at + 1) = 120) then
            code_class(hex_code(b, at, len, 2, 0))
        else
            name_class(b, at, len)
    ) else if len = 1 then
        letter_class(byte_at(b, at))
    else
        0

// --- Durum makinesi ---
// mode: hangi yapinin icinde oldugumuz. MSkipList / MSkipBlock: ilgilenilmeyen [..] ya da {..}; depth ic ice sayisidir.
datatype Mode =
    | MTop            // bolum aranir
    | MCodesHead      // xkb_keycodes: { bekler
    | MCodes          // <AD> bekler
    | MCodesEq        // <AD> goruldu: = bekler
    | MCodesNum       // sayi bekler
    | MSymsHead       // xkb_symbols: { bekler
    | MSyms           // key bekler
    | MSymsKey        // key goruldu: <AD> bekler
    | MKeyHead        // { bekler
    | MKey            // tus govdesi
    | MIndex          // ozellik adindan sonraki [ .. ]
    | MList           // deger listesi [ .. ]
    | MSkipList
    | MSkipBlock

// Tus govdesinde son gorulen ozellik adi.
datatype Prop =
    | PropNone        // adsiz liste: siradaki grup
    | PropSyms        // symbols[..] =
    | PropOther       // type, actions, repeat ...

// name: bekleyen tus adi. code: islenen tusun kodu (~1 bilinmiyor). grp: yazilan grup; next: adsiz listenin grubu.
// index_open: ozellik adindan sonra henuz `=` gorulmedi. lv: listedeki seviye. depth: ic ice ayrac (doyar).
typedef KmSt = @{
    mode = Mode,
    prop = Prop,
    index_open = bool,
    name = Word,
    code = [c:int | ~1 <= c; c < KEY_CODES] int(c),
    grp = natLt(KEY_GROUPS),
    next = natLte(KEY_GROUPS),
    lv = natLte(2),
    depth = natLte(1000)
}

fn km_start():<> KmSt =
    @{
        mode = MTop(), prop = PropNone(), index_open = false, name = 0u, code = ~1, grp = 0, next = 0, lv = 0, depth = 0
    }

fn deeper(d: natLte(1000)):<> natLte(1000) = if d < 1000 then d + 1 else 1000
fn shallower(d: natLte(1000)):<> natLte(1000) = if d > 0 then d - 1 else 0

// Tus kodunun adi: ilk eslesen kod; yoksa ~1. Olcu KEY_CODES - i.
fun find_name{i:nat | i <= KEY_CODES} .<KEY_CODES - i>. (
    names: !KeyNames,
    w: Word,
    i: int(i)
):<> [c:int | ~1 <= c; c < KEY_CODES] int(c) =
    if i < KEY_CODES then (if names[i] = w then i else find_name(names, w, i + 1)) else ~1

fn name_code(names: !KeyNames, w: Word):<> [c:int | ~1 <= c; c < KEY_CODES] int(c) =
    if w > 0u then find_name(names, w, 0) else ~1

// Group1 .. Group4 ya da 1 .. 4; baska bicim 0. grup.
fn group_of{n,at,len:nat | at + len <= n; n <= KEYMAP_MAX}(b: &(@[Byte][n]), at: int(at), len: int(len)):<> natLt(KEY_GROUPS) =
    if len > 0 then let
        val c = byte_at(b, at + len - 1)
    in
        if within(c, 49, 52) then c - 49 else 0
    end else
        0

fn put_class{c:int | ~1 <= c; c < KEY_CODES}(
    t: !KeyTab,
    code: int(c),
    grp: natLt(KEY_GROUPS),
    lv: natLte(2),
    k: KeyCls
):<!wrt> void =
    if code >= 0 then let
        val i = code * KEY_GROUPS + grp
        val e = t[i]
    in
        if lv = 0 then t[i] := @{c0 = k, c1 = e.c1}
        else if lv = 1 then t[i] := @{c0 = e.c0, c1 = k}
        else ()
    end else
        ()

fn with_mode(s: KmSt, m: Mode):<> KmSt =
    @{
        mode = m, prop = s.prop, index_open = s.index_open, name = s.name, code = s.code, grp = s.grp, next = s.next, lv = s.lv,
        depth = s.depth
    }

fn with_depth(s: KmSt, m: Mode, d: natLte(1000)):<> KmSt =
    @{
        mode = m, prop = s.prop, index_open = s.index_open, name = s.name, code = s.code, grp = s.grp, next = s.next, lv = s.lv,
        depth = d
    }

fn with_prop(s: KmSt, p: Prop, index_open: bool):<> KmSt =
    @{
        mode = MKey(), prop = p, index_open = index_open, name = s.name, code = s.code, grp = s.grp, next = s.next, lv = 0,
        depth = 0
    }

// Yeni tus: grup sayaci sifirlanir.
fn key_begin(s: KmSt, code: [c:int | ~1 <= c; c < KEY_CODES] int(c)):<> KmSt =
    @{
        mode = MKeyHead(), prop = PropNone(), index_open = false, name = s.name, code = code, grp = 0, next = 0, lv = 0, depth = 0
    }

// Deger listesi basliyor: adsiz listenin grubu siradaki gruptur; dorduncu gruptan sonrasi atlanir.
fn list_begin(s: KmSt):<> KmSt = let
    val k = s.next
in
    case+ s.prop of
    | PropSyms() => with_mode(s, MList())
    | PropOther() => with_depth(s, MSkipList(), 0)
    | PropNone() =>
        if k < KEY_GROUPS then
            @{
                mode = MList(), prop = PropNone(), index_open = false, name = s.name, code = s.code, grp = k, next = k + 1,
                lv = 0, depth = 0
            }
        else
            with_depth(s, MSkipList(), 0)
end

fn with_level(s: KmSt, lv: natLte(2)):<> KmSt =
    @{
        mode = s.mode, prop = s.prop, index_open = s.index_open, name = s.name, code = s.code, grp = s.grp, next = s.next, lv = lv,
        depth = s.depth
    }

fn next_level(s: KmSt):<> KmSt = let
    val l = s.lv
in
    if s.depth > 0 then s else if l < 2 then with_level(s, l + 1) else s
end

fn with_group(s: KmSt, g: natLt(KEY_GROUPS)):<> KmSt =
    @{
        mode = s.mode, prop = s.prop, index_open = s.index_open, name = s.name, code = s.code, grp = g, next = s.next, lv = s.lv,
        depth = s.depth
    }

// Tek baytlik sozcuk. [ 91, ] 93, { 123, } 125, = 61, `,` 44.
fn on_punct(s: KmSt, c: natLte(255)):<> KmSt =
    case+ s.mode of
    | MTop() => s
    | MCodesHead() => if c = 123 then with_mode(s, MCodes()) else s
    | MCodes() => if c = 125 then with_mode(s, MTop()) else s
    | MCodesEq() => if c = 61 then with_mode(s, MCodesNum()) else with_mode(s, MCodes())
    | MCodesNum() => with_mode(s, MCodes())
    | MSymsHead() => if c = 123 then with_mode(s, MSyms()) else s
    | MSyms() =>
        if c = 125 then with_mode(s, MTop())
        else if c = 123 then with_depth(s, MSkipBlock(), 0)
        else s
    | MSymsKey() => with_mode(s, MSyms())
    | MKeyHead() => if c = 123 then with_mode(s, MKey()) else with_mode(s, MSyms())
    | MKey() =>
        if c = 125 then with_mode(s, MSyms())
        else if c = 91 then (if s.index_open then with_mode(s, MIndex()) else list_begin(s))
        else if c = 61 then with_prop(s, s.prop, false)
        else if c = 44 then with_prop(s, PropNone(), false)
        else s
    | MIndex() => if c = 93 then with_mode(s, MKey()) else s
    | MList() =>
        if c = 93 then with_depth(s, MKey(), 0)
        else if c = 44 then next_level(s)
        else if c = 123 then with_depth(s, MList(), deeper(s.depth))
        else if c = 125 then with_depth(s, MList(), shallower(s.depth))
        else s
    | MSkipList() =>
        if c = 91 then with_depth(s, MSkipList(), deeper(s.depth))
        else if c = 93 then (if s.depth > 0 then with_depth(s, MSkipList(), shallower(s.depth)) else with_mode(s, MKey()))
        else s
    | MSkipBlock() =>
        if c = 123 then with_depth(s, MSkipBlock(), deeper(s.depth))
        else if c = 125 then (if s.depth > 0 then with_depth(s, MSkipBlock(), shallower(s.depth)) else with_mode(s, MSyms()))
        else s

// Sayi: bekleyen adin tus kodu (KEY_CODES disi kod bu uygulamada kullanilmaz).
fn define_code{n,at,len:nat | at + len <= n; n <= KEYMAP_MAX}(
    b: &(@[Byte][n]),
    at: int(at),
    len: int(len),
    w: Word,
    names: !KeyNames
):<!wrt> void = let
    val v = number(b, at, len, 0, 0)
in
    if v >= 0 then (if v < KEY_CODES then names[v] := w else ()) else ()
end

fn on_word{n,at,len:nat | at + len <= n; n <= KEYMAP_MAX}(
    b: &(@[Byte][n]),
    at: int(at),
    len: int(len),
    names: !KeyNames,
    t: !KeyTab,
    s: KmSt
):<!wrt> KmSt =
    case+ s.mode of
    | MTop() =>
        if word_eq(b, at, len, 0, "xkb_keycodes") then with_mode(s, MCodesHead())
        else if word_eq(b, at, len, 0, "xkb_symbols") then with_mode(s, MSymsHead())
        else s
    | MCodesHead() => s
    | MCodes() => s
    | MCodesEq() => with_mode(s, MCodes())
    | MCodesNum() => let
            val () = define_code(b, at, len, s.name, names)
        in
            with_mode(s, MCodes())
        end
    | MSymsHead() => s
    | MSyms() => if word_eq(b, at, len, 0, "key") then with_mode(s, MSymsKey()) else s
    | MSymsKey() => with_mode(s, MSyms())
    | MKeyHead() => s
    | MKey() => if word_eq(b, at, len, 0, "symbols") then with_prop(s, PropSyms(), true) else with_prop(s, PropOther(), true)
    | MIndex() => with_group(s, group_of(b, at, len))
    | MList() => let
            val () = if s.depth = 0 then put_class(t, s.code, s.grp, s.lv, sym_class(b, at, len)) else ()
        in
            s
        end
    | MSkipList() => s
    | MSkipBlock() => s

fn on_key(s: KmSt, w: Word, names: !KeyNames):<> KmSt =
    case+ s.mode of
    | MCodes() =>
        @{
            mode = MCodesEq(), prop = s.prop, index_open = false, name = w, code = s.code, grp = s.grp, next = s.next, lv = s.lv,
            depth = s.depth
        }
    | MSymsKey() => key_begin(s, name_code(names, w))
    | MTop() => s
    | MCodesHead() => s
    | MCodesEq() => with_mode(s, MCodes())
    | MCodesNum() => with_mode(s, MCodes())
    | MSymsHead() => s
    | MSyms() => s
    | MKeyHead() => s
    | MKey() => s
    | MIndex() => s
    | MList() => s
    | MSkipList() => s
    | MSkipBlock() => s

// Metnin sonuna dek. Olcu n - i: her sozcuk en az bir bayt ilerler (Tok: i < next ya da next = n).
fun km_run{n,i:nat | i <= n; n <= KEYMAP_MAX} .<n - i>. (
    b: &(@[Byte][n]),
    n: int(n),
    i: int(i),
    names: !KeyNames,
    t: !KeyTab,
    s: KmSt
):<!wrt> void =
    if i < n then let
        val k = scan(b, n, i)
    in
        case+ k.kind of
        | TokEnd() => ()
        | TokWord() => let
                val s1 = on_word(b, k.at, k.len, names, t, s)
            in
                km_run(b, n, k.next, names, t, s1)
            end
        | TokKey() => km_run(b, n, k.next, names, t, on_key(s, key_word(b, k.at, k.len), names))
        | TokText() => km_run(b, n, k.next, names, t, s)
        | TokPunct() => km_run(b, n, k.next, names, t, on_punct(s, k.ch))
    end else
        ()

fun clear_names{i:nat | i <= KEY_CODES} .<KEY_CODES - i>. (names: !KeyNames, i: int(i)):<!wrt> void =
    if i < KEY_CODES then let
        val () = names[i] := 0u
    in
        clear_names(names, i + 1)
    end else
        ()

fun clear_tab{i:nat | i <= KEY_ENTS} .<KEY_ENTS - i>. (t: !KeyTab, i: int(i)):<!wrt> void =
    if i < KEY_ENTS then let
        val () = t[i] := @{c0 = 0, c1 = 0}
    in
        clear_tab(t, i + 1)
    end else
        ()

// Tabloda sinifi k olan bir tus var mi? Olcu KEY_ENTS - i.
fun has_class{i:nat | i <= KEY_ENTS} .<KEY_ENTS - i>. (t: !KeyTab, k: KeyCls, i: int(i)):<> bool =
    if i < KEY_ENTS then let
        val e = t[i]
    in
        if e.c0 = k then true else has_class(t, k, i + 1)
    end else
        false

// ABD konumlari (evdev + 8).
fn us_class(code: natLt(KEY_CODES)):<> KeyCls =
    if within(code, 10, 18) then code + 39     // 1..9
    else if code = 19 then 48                  // 0
    else if code = 9 then 27
    else if code = 22 then 8
    else if (code = 36) || (code = 104) then 13
    else if code = 65 then 32
    else if code = 38 then 97                  // a
    else if code = 56 then 98                  // b
    else if code = 54 then 99                  // c
    else if code = 40 then 100                 // d
    else if code = 26 then 101                 // e
    else if code = 41 then 102                 // f
    else if code = 52 then 122                 // z
    else 0

fun fill_us{i:nat | i <= KEY_CODES} .<KEY_CODES - i>. (t: !KeyTab, i: int(i)):<!wrt> void =
    if i < KEY_CODES then let
        val () = put_class(t, i, 0, 0, us_class(i))
    in
        fill_us(t, i + 1)
    end else
        ()

implement keymap_us(t) = let
    val () = clear_tab(t, 0)
in
    fill_us(t, 0)
end

implement keymap_parse(b, n, names, t) = let
    val () = clear_names(names, 0)
    val () = clear_tab(t, 0)
    val () = km_run(b, n, 0, names, t, km_start())
    val esc = has_class(t, 27, 0)
    val spc = has_class(t, 32, 0)
in
    if esc * spc then
        KeymapUsed()
    else let
        val () = keymap_us(t)
    in
        KeymapFallback()
    end
end

// --- Tus cozumu ---
fn ent_empty(e: KeyEnt):<> bool = (e.c0 = 0) * (e.c1 = 0)

// Tusun ilk dolu grubu. Olcu KEY_GROUPS - g.
fun any_group{c,g:nat | c < KEY_CODES; g <= KEY_GROUPS} .<KEY_GROUPS - g>. (t: !KeyTab, code: int(c), g: int(g)):<> KeyEnt =
    if g < KEY_GROUPS then let
        val e = t[code * KEY_GROUPS + g]
    in
        if ent_empty(e) then any_group(t, code, g + 1) else e
    end else
        @{c0 = 0, c1 = 0}

fn group_ent{c:nat | c < KEY_CODES}(t: !KeyTab, code: int(c), group: Word):<> KeyEnt =
    if group < 4u then t[code * KEY_GROUPS + uint2int_exact(group)] else @{c0 = 0, c1 = 0}

fn key_ent(t: !KeyTab, key: Word, group: Word):<> KeyEnt =
    if key < 248u then let
        val code = uint2int_exact(key) + 8
        val e = group_ent(t, code, group)
    in
        if ent_empty(e) then any_group(t, code, 0) else e
    end else
        @{c0 = 0, c1 = 0}

fn mod_shift(m: natLte(5)):<> bool = (m mod 2) = 1
fn mod_ctrl(m: natLte(5)):<> bool = m >= 4

// Ctrl+Z geri al, Ctrl+Shift+Z ileri al (win_x11/x11_events.dats key_name_of ile ayni karar).
fn name_of(c: KeyCls, m: natLte(5)):<> KeyName =
    if c = 27 then KeyEscape()
    else if c = 32 then KeySpace()
    else if (c = 122) && mod_ctrl(m) then (if mod_shift(m) then KeyRedo() else KeyUndo())
    else KeyOtherName()

// Yazilan karakter: rakam, a-f, 8, 13. Rakamlari Shift'li seviyede olan duzende (AZERTY) Shift'li rakam yazilir.
fn typed(c: KeyCls):<> KeyCls = if (c = 27) || (c = 32) || (c = 122) then 0 else c

fn char_of(e: KeyEnt, m: natLte(5)):<> KeyCls =
    if mod_shift(m) && within(e.c1, 48, 57) then e.c1 else typed(e.c0)

implement key_hit(t, key, mods, group) = let
    val e = key_ent(t, key, group)
in
    @{name = name_of(e.c0, mods), ch = char_of(e, mods)}
end
