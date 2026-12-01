// src/sys/airlock.sats
// Sinir hava kilidi sozlesmesi. Dis deger bir kez ayristirilir (G14): `nat_try` / `ix_try` (sys/arena.hats) ve ekran
// ayristiricilari (sys/bounded_int.hats) saf ATS'tir (airlock_int + if), ret gorunur `@(false, 0)`dir. ATS tarafinda
// olumcul durus (anth_die_*) ve calisma zamani daraltmasi (airlock_nat) yoktur: her eski durus yolu tipli rete ya da
// statik kanita cevrildi. Calisma zamani indeks kapilari (`airlock_below`/`airlock_span`/`airlock_word`/
// `airlock_cstr_at`) ATS tarafinda yoktur: indeks `Ix(n)` ile kanitlanir. Kalan olumcul satirlar yalniz C
// sinirindadir: ayirici hatasi (sys/memalloc.c). Tamsayi tasmasi tipte kanitlanir (sys/bounded_int.hats); kanitsiz
// int islemi baglanamaz (sys/checked_int.cats), calisma zamani tasma durusu yoktur.

fun airlock_cstr_len(s: string): [k:nat] int(k) = "mac#airlock_cstr_len"
// Dinamik int degerini indeks terimine yukseltir (kisit yok; yalniz olcu/sinir terimi olarak kullanilir).
fun airlock_int(i: int): [n:int] int(n) = "mac#airlock_int"
