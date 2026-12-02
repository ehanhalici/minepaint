// src/sys/buf.sats
// Sahipli metin tamponlari (dogrusal), KAPASITE ile indekslenir: Text(n) / TextRaw(n). Kapasite tipte oldugu icin
// kapasite alan her islem (fgets, snprintf, text_at) n'i tampondan alir: tampon boyutundan buyuk kapasite vermek derleme
// hatasidir. Odunc "gorunum" tipi yoktur (yikimdan sonra kullanim derleme hatasi). X olay ve pencere yapilari tampon
// degil, x11/event.sats'taki `$extype_struct` degerleridir. Bu dosyada `assume` yoktur: tipler gercek gorunumlerdir.

// --- Metin: tip durumu (typestate) ile NUL sonluluk KANITI (gercek gorunumler; assume YOK) ---
// Text(n)    : n karakterlik dizinin ilk n-1 bayti `array_v(char, l, n-1)`, son bayti (indeks n-1) `char(0) @ ...`
//              gorunumudur: NUL sonlandirici TIPTEDIR. Tuketiciler (sscanf/fopen/mkdir/rename/fputs/unlink/strcasestr)
//              yalniz bunu odunc alir (`!Text(n)`: gorunum degismeden geri doner).
// TextRaw(n) : n baytlik `array_v(char, l, n)`; bir C yazicisi (snprintf/fgets/strncpy) icerigi degistirdi, sonlandirici
//              garantisi YOK; Text bekleyen tuketiciye verilemez (tip hatasi: gorunumler farkli).
// Her iki tip de `mfree_gc_v(l)` tasir: blok prelude ayiricisindan (ATS_MALLOC = ATS libc ayiricisi, ATS_MEMALLOC_LIBC) gelir ve
// tam bir kez text_free ile birakilir (dogrusallik). text_new tum baytlari sifirlar (ATS dongusu) ve son bayti 0 yazar.
// text_unseal (Text >> TextRaw) yalniz gorunum donusumudur (array_v_extend); text_seal (TextRaw >> Text) son bayta ATS'te
// 0 yazar (ptr_set) ve gorunumu array_v_unextend ile ayirir: muhur unutulursa `!Text(n)` geri kazanilamaz (derleme hatasi).
// C yazicilari yalniz `!TextRaw(n)` odunc alir ve kapasite tipte n'e esit verilir (guven: C yazicisi n bayti asmaz).
// Tampon `string`e donusturulmez; okuma sinirlidir (i + 1 < n statik; son bayt tipte 0'dir).
// text_cap(n) yalniz kapasite etiketidir (hicbir olgu iddia etmez; herkes kurabilir): tuplenin ILK bileseni oldugu icin
// derleyici n'i once ondan cozer, `n - 1` iceren gorunumler ardindan sabit esitliklere iner (cagri yerinde {n} gerekmez).
dataprop text_cap(int) =
    | {n:int} TEXT_CAP(n) of ()

viewdef text_v(l:addr,n:int) = (array_v(char, l, n - 1), char(0) @ l + (n - 1) * sizeof(char))
// *At bicimleri adresi acik tasir: muhur/muhur acma ve C yazicilari adresi korur (odunc alinan `!Text(n)` parametresi
// cikista ayni adresle geri kazanilir).
vtypedef TextAt(l:addr,n:int) = (text_cap(n), text_v(l, n), mfree_gc_v(l) | ptr(l))
vtypedef TextRawAt(l:addr,n:int) = (text_cap(n), array_v(char, l, n), mfree_gc_v(l) | ptr(l))
vtypedef Text(n:int) = [l:agz] TextAt(l, n)
vtypedef TextRaw(n:int) = [l:agz] TextRawAt(l, n)

fun text_new{n:pos}(n: int(n)):<!wrt> Text(n) = "ext#text_new"
fun text_free{n:pos}(b: Text(n)):<!wrt> void = "ext#text_free"
fun text_unseal{l:addr}{n:pos}(b: !TextAt(l, n) >> TextRawAt(l, n)):<> void = "ext#text_unseal"
fun text_seal{l:addr}{n:pos}(
    b: !TextRawAt(l, n) >> TextAt(l, n),
    n: int(n)
):<!wrt> void = "ext#text_seal"
// Muhursuz tamponun adresi (C yazicisinin donusunu hedefle karsilastirmak icin; gorunum degismez).
fun text_raw_addr{l:addr}{n:int}(b: !TextRawAt(l, n)):<> ptr(l) = "ext#text_raw_addr"
// Bayt i (i + 1 < n: ilk n-1 baytlik dizinin icinde; son bayt tipte 0'dir, okunmasina gerek yoktur). Ham char doner;
// 0..255 kodu isteyen cagiran prelude'un char2u2int0'ini kullanir (isaretli char donusumu yok).
fun text_at{n,i:int | 0 <= i; i + 1 < n}(b: !Text(n), i: int(i)):<> char = "ext#text_at"
// NUL'a kadar uzunluk; sonlandirici (son bayt) garantili oldugundan sonuc < n. n bir C int'idir (statik on kosul).
fun text_len{n:pos | n <= 2147483647}(
    b: !Text(n),
    n: int(n)
):<> [m:nat | m < n] int(m) = "ext#text_len"
