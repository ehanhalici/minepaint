// src/sys/airlock.sats
// Sinir hava kilidi sozlesmesi. Dis deger bir kez ayristirilir (G14): `nat_try` / `ix_try` (sys/arena.hats) ve ekran
// ayristiricilari (sys/bounded_int.hats) saf ATS'tir (airlock_int + if), ret gorunur `@(false, 0)`dir. ATS tarafinda
// olumcul durus (anth_die_*) ve calisma zamani daraltmasi (airlock_nat) yoktur: her eski durus yolu tipli rete ya da
// statik kanita cevrildi. Calisma zamani indeks kapilari (`airlock_below`/`airlock_span`/`airlock_word`/
// `airlock_cstr_at`) ATS tarafinda yoktur: indeks `Ix(n)` ile kanitlanir. Kalan olumcul satirlar yalniz C
// sinirindadir: ayirici hatasi (ATS libc ayiricisi: exit(1)). Tamsayi tasmasi tipte kanitlanir (sys/bounded_int.hats); kanitsiz
// int islemi uretilen C'de bulunamaz (scripts/check_tailcall.py T003), calisma zamani tasma durusu yoktur.
// `airlock_int` ve `airlock_cstr_len` bos argumanli sablondur (`fun{}`): bildirimleri burada (tek sabit; staload edilen
// sablon govdeleri baska birimde orneklenirken ayni sabiti gormeli), govdeleri sys/airlock.hats'ta; kullanan birim hats'i
// #include eder (C yardimcisi yoktur).

// NUL'a kadar en fazla AIRLOCK_CAP bayt sayan sinir korumasi (strnlen(3) + ATS siniri).
fun{} airlock_cstr_len(s: string):<> [k:nat] int(k)
// Dinamik int degerini indeks terimine yukseltir (kisit yok; yalniz olcu/sinir terimi olarak kullanilir). Girdi tanim geregi
// tipsiz dis tamsayidir; parametre adsiz yazilir (acik yuzde ciplak `int` parametresi denetimi bu hava kilidi icin anlamsiz).
fun{} airlock_int(int):<> [n:int] int(n)
// Ayni sozlesme isaretsiz / unsigned long / size_t icin (S5 daraltma denetimleri, sys/narrow.hats *_try): kisit yok.
fun{} airlock_uint(uint):<> [n:nat] uint(n)
fun{} airlock_ulint(ulint):<> [n:nat] ulint(n)
fun{} airlock_size(size_t):<> [n:nat] size_t(n)
// NUL'lu dizgeyi uzunluk indeksli bicimine yukseltir (kisit yok: n, C'deki ilk NUL'un konumudur ve yalniz prelude'un
// string_is_atend denetimiyle ogrenilir). Deger degismez.
fun{} airlock_string(string):<> [n:nat] string(n)
// char'in kodu tipte [-128, 127] (prelude Char = [c:int8] char(c); x86-64'te char isaretlidir).
fun{} airlock_char(c: char):<> [c:int8] char(c)

// libc strnlen(3): s NUL'la biter (ATS `string`), sonuc <= cap.
fun c_strnlen(s: string, cap: size_t):<> size_t = "mac#strnlen"
