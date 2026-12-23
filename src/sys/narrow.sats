// src/sys/narrow.sats
// Daraltan sayisal donusumlerin tek sahibi (Faz 6 madde 2; kullanici karari D3: narrow.hats + nzfloat + fmath).
// Gerceklemesi sys/narrow.hats'tadir: kullanan birim o dosyayi #include eder; bu .sats tek basina ice alinmaz. Sahip
// disinda uretilen C'de daraltan prelude donusumu bulunamaz: scripts/check_tailcall.py T007 (NARROW_OWNERS).

// binary32'nin kesin tamsayi araligi: |i| <= 2^24 her int binary32'de tam temsil edilir.
stadef F32_EXACT_INT = 16777216

// int -> float, KESIN: |i| <= 2^24 tipte; donusum yuvarlamaz (deger korunur).
fun{} int2float_exact{i:int | ~F32_EXACT_INT <= i; i <= F32_EXACT_INT}(i: int(i)):<> float
// int -> float, YUVARLAR: aralik tipte bilinmeyen yer icin; |i| > 2^24 iken en yakin binary32'ye (esitlikte cift)
// yuvarlar (IEEE 754 varsayilan kip; C int -> float donusumu).
fun{} int2float_round(i: int):<> float
// double -> float, YUVARLAR: projede double degerin araligi tipte tasinmaz (indeksli double yok), bu yuzden tek bicim
// budur. IEEE 754 varsayilan kip: en yakin binary32'ye (esitlikte cift); |x| binary32 araligini asarsa +-inf, NaN ->
// NaN (C double -> float donusumu, tek cvtsd2ss).
fun{} double2float_round(x: double):<> float
// lint -> double, YUVARLAR: |x| > 2^53 iken en yakin binary64'e (esitlikte cift); aralik tipte bilinmeyen yer icin
// (timespec saniye/nanosaniye: libc'den gelen long).
fun{} lint2double_round(x: lint):<> double
// int -> double, KESIN (her int 53 bite sigar).
fun{} int2double_exact(i: int):<> double
// Iki int'in carpimi, KESIN: |i j| <= 2^53 tiptedir (MUL), yani carpim binary64'te temsil edilir ve IEEE 754 carpimi onu
// aynen verir (sifir carpimin isareti olabilir). 64 bitlik tamsayidan gecmez: `long`un boyuna bagli degildir.
stadef F64_EXACT_INT = 9007199254740992
fun{} mul2double_exact{i,j,p:int | ~F64_EXACT_INT <= p; p <= F64_EXACT_INT}(pf: MUL(i, j, p) | x: int(i), y: int(j)):<> double

// --- Tamsayi daraltma (S5) ---
stadef NARROW_INT_MAX = 2147483647
// X protokolu CARD32 (Time, Atom): [0, 2^32 - 1].
stadef CARD32_MAX = 4294967295

// KESIN donusumler: deger tipte hedef araligindadir, donusum degeri korur.
// ulint -> int: on kosul k <= INT_MAX tiptedir; sonuc indeksi k'ya bagli DEGILDIR (prelude'da indeksli ulint -> uint/int
// donusumu yok; g1uint2uint_ulint_uint imzasi uint -> uint yazilmis), airlock_int ile kisitsiz indeks alir. C zinciri
// (unsigned) -> (int).
fun{} ulint2int_exact{k:nat | k <= NARROW_INT_MAX}(u: ulint(k)):<> [n:int] int(n)
fun{} uint2int_exact{k:nat | k <= NARROW_INT_MAX}(u: uint(k)):<> int(k)
fun{} ssize2int_exact{k:int | ~1 <= k; k <= NARROW_INT_MAX}(z: ssize_t(k)):<> int(k)
fun{} size2int_exact{k:nat | k <= NARROW_INT_MAX}(z: size_t(k)):<> int(k)
// CARD32 -> double (k <= 2^32 - 1 < 2^53: kesin): iki 16 bitlik yarisi int'ten gecer; `long`un boyuna bagli degildir.
fun{} card32_to_double{k:nat | k <= CARD32_MAX}(u: ulint(k)):<> double
fun{} uchar_of_byte{b:nat | b <= 255}(b: int(b)):<> uchar(b)
// Bayta tek bit OR'u: old (0..255) | (1 << s), s < 8; sonuc [0, 255] (uchar <-> uint <-> int deger korur).
fun{} byte_or_bit{s:nat | s < 8}(old: uchar, s: int(s)):<> uchar
// Baytin s. biti 1 mi (b & (1 << s) != 0; bit islemi tasmaz).
fun{} byte_has_bit{s:nat | s < 8}(b: uchar, s: int(s)):<> bool

// CALISMA ZAMANI DENETIMLI daraltmalar (kullanici karari D4): aralik dis kaynaktan gelir (X sunucusu, libc). Ret
// gorunur `@(false, 0)`dir (dolgu degeri bayrakla tipte bagli: b || k == 0); cagiran basarisizlik kolunu isler.
typedef Card32Try = [b:bool][k:nat | k <= CARD32_MAX; b || k == 0] @(bool(b), ulint(k))
// X Time (ulint icinde CARD32 milisaniye).
fun{} card32_try(u: ulint):<> Card32Try
// ClientMessage data.l[0] (long) icindeki Atom (CARD32).
fun{} atom_try(l: lint):<> Card32Try
// uint -> int (X buton numarasi): k <= INT_MAX.
fun{} uint_int_try(u: uint):<> [b:bool][k:nat | k <= NARROW_INT_MAX; b || k == 0] @(bool(b), int(k))
// size_t -> int, k <= hi (strnlen sonucu).
fun{} size_int_try{hi:nat | hi <= NARROW_INT_MAX}(
    z: size_t,
    hi: int(hi)
):<> [b:bool][k:nat | k <= hi; b || k == 0] @(bool(b), int(k))
