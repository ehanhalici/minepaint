// src/sys/airlock.sats
// Sinir hava kilidi sozlesmesi. Olumcul durumlar anth_die_* ile belirleyici sekilde biter (stderr'e tek
// yapilandirilmis satir + exit(70); C tarafi MP_NORETURN). Dis deger bir kez ayristirilir (G14):
// `nat_try` / `ix_try` (sys/arena.hats) saf ATS'tir (airlock_int + if), ret gorunur `@(false, 0)`dir.
// `airlock_nat` CALISMA ZAMANI denetimidir: negatif girdi `"event":"airlock_nat","status":"failed"` yazip durur
// (sessiz 0'a kirpma yok); src/sys disinda cagrisi yoktur (kural G13). Calisma zamani indeks kapilari
// (`airlock_below`/`airlock_span`/`airlock_word`/`airlock_cstr_at`) kaldirildi: indeks `Ix(n)` ile kanitlanir.

// Veri-gudumlü ozyinelemelerin fiziksel ust sinirlari. Bu dongulerin olcusu tipten cikmaz
// (C bellegindeki zincir, RLE tamponu, float durumu...); yakit = veri yapisinin kapasitesi,
// yani asilmasi gercek bir tasarim ihlalidir (anth_die_* ile durur). Gerekce her kullanimda yazilidir.
#define FUEL_DABS_PER_MOTION 65536
// Dizin tarama tavani.
#define MAX_DIR_ENTRIES 65536

// Yakit tukenmesi olaylari yer başına ayridir: stderr cikisinda "site" alani hangi dongunun tavani asildigini soyler.
datatype DieEvent =
    | DieAllocFailed
    | DieContractViolation
    | DieFuelDab

fun die_event_code(e: DieEvent): [c:pos] int(c)

// --- Tipli olumcul cikis (belgelenmis yol) ---
// Hepsi donmez; "deger uretir" tipi C'deki MP_NORETURN'a dayanir (anth_die_c exit(70) yapar).
//   anth_die_void            : void baglam
//   anth_die_int / _dbl      : duz int / double donen dal
//   anth_die_box{a:vtype}    : kutulu (type/vtype) donus: ref, datatype, absvtype ...
//   anth_die_flat<a>         : her vt@ype (duz kayit, demet, indeksli int, dogrusal) donus; sys/airlock.hats
//   anth_die_drop<a>(e, x)   : elde tutulan dogrusal degeri tuketerek olur; sys/airlock.hats
fun anth_die_void(e: DieEvent): void
fun anth_die_int(e: DieEvent): [i:int] int(i)
fun anth_die_dbl(e: DieEvent): double
fun anth_die_box{a:vtype}(e: DieEvent): a
fun{a:vt@ype} anth_die_flat(e: DieEvent): a
fun{a:vt@ype} anth_die_drop(e: DieEvent, x: a): void
fun anth_require(ok: bool): void

// anth_die_flat / anth_die_drop'un C ucu: `r` hic yazilmaz (anth_die_into donmez).
fun anth_die_into_c{a:vt@ype}(code: int, r: &a? >> a): void = "mac#anth_die_into"
fun anth_die_take_c{a:vt@ype}(code: int, r: &a >> a?): void = "mac#anth_die_into"

fun airlock_cstr_len(s: string): [k:nat] int(k) = "mac#airlock_cstr_len"
// Negatif girdi: yapilandirilmis olumcul satir + exit(70). Kullanici girdisi icin nat_try kullanin.
fun airlock_nat(i: int): [n:nat] int(n) = "mac#airlock_nat"
// Dinamik int degerini indeks terimine yukseltir (kisit yok; yalniz olcu/sinir terimi olarak kullanilir).
fun airlock_int(i: int): [n:int] int(n) = "mac#airlock_int"
