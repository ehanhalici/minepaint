// src/os_win/os_win_pure.sats
// SAF: Windows isletim sistemi arka ucunun hesaplari, genis metin gorunumleri ve kararlari. Kapali dizindir (kural M005):
// yalniz src/os_win ice alir. Windows basligi istemez: Linux'ta derlenir ve CBMC ile ispatlanir (tests/proofs os_win.*).
staload "sys/clock_io.sats"
staload "sys/fs_io.sats"

// --- Saat ---
// Sayac -> saniye: tam saniye (t / f) + kalan / f. Sayac double'a hic cevrilmez: iki parca da 2^31'den kucuktur, yani
// donusumleri kesindir; hata yalniz bir bolme ve bir toplamanin yuvarlamasidir (<= 2^-22 sn, os_win.clock_value). Ret
// (false): f sifir ya da 2^31 - 1 Hz'den buyuk, ya da 2^31 saniyeyi (68 yil) asan sayac. Negatif sayac isaretsiz okununca
// 2^63'ten buyuktur ve ayni kolda reddedilir.
fun ticks_seconds(t: size_t, f: size_t):<> TimeRead

// --- Uyku ---
stadef UINT_TOP = 4294967295
// Zamanlayicinin vadesi: 100 ns adim, negatif = goreli. Sonuc tipte: en az istenen sure, en cok 1 us fazlasi
// (-20 * tavan(usec / 2)); 2^32 girdinin hicbirinde tasma yok. usec C'de `unsigned int`tir: UINT_TOP'u asamaz.
fun wait_due{u:nat}(usec: uint(u)):<> [d:int | d <= 0; u > UINT_TOP || (d <= ~10 * u && d >= ~10 * u - 10)] llint(d)
// Sleep milisaniyesi (yedek yol). Sleep, sistem saatinin bir adimi (en cok 15.625 ms) kadar ERKEN donebilir: istenen
// surenin ustune en az 16 ms eklenir. Sonuc INFINITE (UINT_TOP) olamaz.
fun wait_ms{u:nat}(usec: uint(u)):<> [m:nat | m <= 4294984; u > UINT_TOP || (1000 * m >= u + 16000 && 1000 * m <= u + 17000)] uint(m)

// --- C donusleri ---
// Win32 BOOL: sifirdan farkli = basari. CRT: 0 = basari. Sonuc tipte r'ye baglidir (kanitlar bununla acilir).
fun win_true{r:int}(r: int(r)):<> bool(r != 0)
fun crt_ok{r:int}(r: int(r)):<> bool(r == 0)
// MultiByteToWideChar: 0 = basarisiz.
fun units_written{r:nat}(r: int(r)):<> bool(r > 0)
fun dword_zero{r:int}(r: uint(r)):<> bool(r == 0)

// --- Genis metin (UTF-16) ---
// wch = wchar_t: Windows'ta isaretsiz 16 bit. wide_v(l, m, n): n birimlik dizinin ilk m birimi metin, m. birim SIFIR
// (tipte), kalani ilklendirilmemis. Genis yol isteyen C islevi yalniz bu gorunumu odunc alir: sonlandiricisiz ya da
// yarim kalmis tampon ona verilemez (derleme hatasi).
typedef wch = usint
// Yalniz boy etiketi (olgu iddia etmez; sys/buf.sats text_cap gibi): derleyici m ve n'i once ondan cozer.
dataprop wide_cap(int, int) =
    | {m,n:int} WIDE_CAP(m, n) of ()
viewdef wide_v(l:addr, m:int, n:int) =
    (wide_cap(m, n), array_v(wch, l, m), usint(0) @ l + m * sizeof(wch), array_v(wch?, l + (m + 1) * sizeof(wch), n - m - 1))

// MultiByteToWideChar sonucu (r): 0 = cevrilemedi / sigmadi, r > 0 = sonlandirici dahil yazilan birim.
dataview widen_out(l:addr, n:int, int) =
    | {r:pos | r <= n} WIDEN_OK(l, n, r) of wide_v(l, r - 1, n)
    | {r:int | r <= 0} WIDEN_FAILED(l, n, r) of array_v(wch?, l, n)
// GetEnvironmentVariableW sonucu (r): 0 = degisken yok ya da bos; 0 < r < c: r birim ve sonlandirici yazildi; r >= c:
// sigmadi (gereken boy), icerik belirsiz.
dataview getenv_out(l:addr, n:int, c:int, r:int) =
    | {0 < r; r < c; c <= n} ENV_FOUND(l, n, c, r) of wide_v(l, r, n)
    | {r <= 0 || r >= c} ENV_ABSENT(l, n, c, r) of array_v(wch?, l, n)
// Kurulmus genis metin (1) ya da yalniz tampon (0); PathFate degerin yanindaki tanigidir.
dataview path_v(l:addr, n:int, int) =
    | {m:nat | m < n} PATH_BUILT(l, n, 1) of wide_v(l, m, n)
    | PATH_NONE(l, n, 0) of array_v(wch?, l, n)
datatype PathFate(int) =
    | PathReady(1)
    | PathMissing(0)
// Yolla yapilan tek is: dizini olustur ya da dosyayi sil.
datatype PathDeed =
    | MakeDir
    | DeleteFile

// Metni birakir: tampon yine ilklendirilmemis dizidir.
prfun wide_drop{l:addr}{n:int}{m:nat | m < n}(pf: wide_v(l, m, n)): array_v(wch?, l, n)
prfun path_drop{l:addr}{n,b:int}(pf: path_v(l, n, b)): array_v(wch?, l, n)
// Sonuna ekleme: m birimlik metnin sonlandiricisindan baslayan bos kuyruk, kuyruk yazilamadiysa geri
// donus, yazildiysa birlesme.
prfun wide_tail{l:addr}{n:int}{m:nat | m < n}(
    pf: wide_v(l, m, n)
): (array_v(wch, l, m), array_v(wch?, l + m * sizeof(wch), n - m))
prfun wide_untail{l:addr}{n:int}{m:nat | m <= n}(
    head: array_v(wch, l, m), tail: array_v(wch?, l + m * sizeof(wch), n - m)
): array_v(wch?, l, n)
prfun wide_join{l:addr}{n:int}{m,k:nat | m + k < n}(
    head: array_v(wch, l, m), tail: wide_v(l + m * sizeof(wch), k, n - m)
): wide_v(l, m + k, n)

// --- Ayar yolu: %APPDATA% + asagidaki ek ---
fun config_suffix_win{k:int}(which: ConfigFile(k)):<> string
// _wfopen kipi: ikili ("b"), yani satir sonu cevrilmez.
fun mode_text_win{m:int}(mode: FileMode(m)):<> string
// Yolun birim siniri (sonlandirici dahil): cagiranin kapasitesi ile w'nin (MAX_PATH) kucugu.
fun path_room{n,w:pos | w <= 32767}(cap: int(n), w: int(w)):<> [c:pos | c <= n; c <= w] int(c)
fun env_found{r:nat}{c:pos | c <= 32767}(r: uint(r), c: int(c)):<> bool(0 < r && r < c)
fun env_units{r:nat}{c:pos | r < c; c <= 32767}(r: uint(r), c: int(c)):<> int(r)
fun room_after{m,c:nat | m < c; c <= 32767}(c: int(c), m: int(m)):<> int(c - m)

// --- Gunluk ---
// Bir WriteFile cagrisinin payi: kalanin tamami, en cok 32768 bayt (z > 0 iken pozitif: yazma ilerler).
fun log_chunk{z:pos}(z: size_t(z)):<> [c:pos | c <= z; c <= 32768] uint(c)
fun log_left{z:nat}(z: size_t(z)):<> bool(z > 0)
// WriteFile basarili VE ilerledi mi? (0 bayt yazan "basari" donguyu bitirir: olcu iner)
fun wrote_some{r:int}{w:nat}(r: int(r), w: uint(w)):<> bool(r != 0 && w > 0)
// Kismi yazmada kalan metin ve boyu.
fun text_rest{n:nat}{w:nat | w <= n}(s: string(n), w: uint(w)):<> string(n - w)
fun size_rest{z:nat}{w:nat | w <= z}(z: size_t(z), w: uint(w)):<> size_t(z - w)
fun text_sized(s: string):<> [n:nat] @(string(n), size_t(n))
