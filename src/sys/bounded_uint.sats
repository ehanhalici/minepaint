// src/sys/bounded_uint.sats
// Isaretsiz aritmetigin TASMAMASI tipte kanitlanir (S5; bounded_int.sats'in isaretsiz ikizi). Gerceklemesi
// sys/bounded_uint.hats'tadir: kullanan birim o dosyayi #include eder; bu .sats tek basina ice alinmaz. Sarma (mod 2^n)
// islemi YOKTUR (kullanici karari): sonucun [0, UINT_MAX] / [0, SIZE_MAX] icinde oldugunu cozucu her cagri yerinde
// kanitlar. prelude g1uint_{sub,pred,div,mod} imzalarinda zaten kanitlidir (i >= j, i > 0, j > 0) ve burada yoktur.
// Kanitsiz prelude isaretsiz islemi uretilen C'de bulunamaz: scripts/check_tailcall.py T003u.

stadef UINT_MAX = 4294967295
stadef SIZE_MAX = 18446744073709551615

fun{} bounded_uadd{i,j:nat | i + j <= UINT_MAX}(x: uint(i), y: uint(j)):<> uint(i + j)
fun{} bounded_umul{i,j:nat | i * j <= UINT_MAX}(x: uint(i), y: uint(j)):<> uint(i * j)
fun{} bounded_usucc{i:nat | i + 1 <= UINT_MAX}(x: uint(i)):<> uint(i + 1)
// Tek bit: 1 << s (s < 32; kaydirma genisligi asilmaz, sonuc pozitif).
fun{} bounded_ubit{s:nat | s < 32}(s: int(s)):<> [r:pos] uint(r)
// size_t (LP64: uintptr_t ile ayni tur; scripts/check_c_bindings.py B007).
fun{} bounded_zadd{i,j:nat | i + j <= SIZE_MAX}(x: size_t(i), y: size_t(j)):<> size_t(i + j)
fun{} bounded_zmul{i,j:nat | i * j <= SIZE_MAX}(x: size_t(i), y: size_t(j)):<> size_t(i * j)
fun{} bounded_zsucc{i:nat | i + 1 <= SIZE_MAX}(x: size_t(i)):<> size_t(i + 1)
