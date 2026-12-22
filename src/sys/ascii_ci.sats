// src/sys/ascii_ci.sats
// Buyuk/kucuk harf ayirmayan alt dizge aramasi: SAF ATS, yalniz ASCII katlamasi ('A'..'Z' -> 'a'..'z'; diger her bayt
// kendisidir). GNU uzantisi olan libc aramasinin yerini alir (POSIX'te esi yoktur; scripts/check_posix.py). Yerel ayara
// (locale) bagli degildir: uygulama setlocale cagirmaz, yani "C" yerel ayarindaki eski sonucla aynidir (CBMC:
// tests/proofs/ascii_ci.c, bagimsiz tanima karsi). Bos aranan her yerde bulunur.
staload "sys/buf.sats"

// Aranan dizgenin en buyuk uzunlugu (tipte: cagri yerindeki sabitin uzunlugu statiktir) ve samanlikta denenen son
// baslangic konumu. XI2 aygit adi protokolde CARD16 uzunluktadir (<= 65535), yani tavan hicbir gercek adi kesmez.
#define ASCII_NEEDLE_MAX 64
#define ASCII_SCAN_MAX 65535

// Bayt kodu [0, 255] ve ASCII kucuk harf katlamasi. Sonuc hicbir zaman 'A'..'Z' (65..90) degildir (tipte).
typedef ByteCode = [c:nat | c <= 255] int(c)
typedef FoldedByte = [c:nat | c <= 255; c < 65 || c > 90] int(c)
fun ascii_fold(c: ByteCode):<> FoldedByte = "ext#ascii_fold"

// p, h'nin icinde (katlanmis baytlarla) geciyor mu.
fun str_has_ci{m:nat | m <= ASCII_NEEDLE_MAX}(h: string, p: string(m)):<> bool = "ext#str_has_ci"
// Ayni arama muhurlu metin tamponunda; samanlik ilk NUL'a kadardir (buf.sats text_len < n: okuma tampon icinde kalir).
fun text_has_ci{n:pos | n <= ASCII_SCAN_MAX}{m:nat | m <= ASCII_NEEDLE_MAX}(
    h: !Text(n),
    n: int(n),
    p: string(m)
):<> bool = "ext#text_has_ci"
