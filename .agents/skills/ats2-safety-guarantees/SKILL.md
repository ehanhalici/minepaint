---
name: ats2-safety-guarantees
description: MinePaint'in (ATS2 Postiats 0.4.2 / C, X11 / GL) tek kural belgesi; mimari ilkeler, makinece zorlanan G01..G30 güvenlik garantileri (ne garanti edildiği, mekanizması, yazım kalıbı, yasaklar, sınırları) ve MinePaint'e özgü uyarlama, onaylı istisnalar ve kapılar (R1..R19, G*, M*, B*). ATS2 kodu yazarken, refactor ederken ya da gözden geçirirken kullanılır.
---

# Beceri: `ats2-safety-guarantees`

Bu belge MinePaint'in (ATS2/C çizim uygulaması, X11/GL) **tek** kural belgesidir; ATS2 kodu
yazarken, refactor ederken ya da gözden geçirirken başvurulur. Üç parçadır:

- **Bölüm 0**: mimari ilkeler (tasarım kuralları).
- **Bölüm A–E**: Anthracite (ATS2/C not uygulaması) projesinde **makinece zorlanan** güvenlik
  garantilerinin kataloğu: tip denetleyicisinin (`patsopt -tc`) ya da bir lint kapısının
  reddettiği her şey. Anthracite'e özgü adlar yalnız **"Anthracite'teki örnek"** etiketli
  satırlarda geçer.
- **Son bölüm**: MinePaint uyarlaması: kapılar, onaylı istisnalar, sınır tipleri ve her
  garantinin MinePaint'teki karşılığı. Katalogla çeliştiği yerde bu bölüm önceliklidir.

Okuma kuralı:

- **Garanti** = derleyicinin ya da bir kapının *makinece* reddettiği bir özellik. Gelenek,
  kod incelemesi ya da yalnız belge olan kurallar ayrıca "zorlanmaz" diye işaretlenir.
- Her garanti beş başlık taşır: **(1) Ne**, **(2) Mekanizma**, **(3) Nasıl yazılır**,
  **(4) Yasak**, **(5) Sınır** (neyi garanti ETMEZ).
- Lint kapıları kaynak *metnini* tarar (regex + sözcük çözümleyici); yorum, dize ve karakter
  sabitleri yok sayılır. Bir lint kuralı "derlenen programın" değil "kaynak metnin" özelliğidir.
- Anthracite'te belge ile lint farklı söylediğinde **lint esas alınmıştır**; farklar
  [references/belge-lint-farklari.md](references/belge-lint-farklari.md) dosyasındadır.
- Kural kimliklerinin tam tablosu (ATS001–ATS023, M001–M006, PX00–PX45):
  [references/kural-tablolari.md](references/kural-tablolari.md).
- Fonksiyon gövdesi için satır sayısı sınırı **yoktur**; ölçüt her işin mantıklı alt parçalara
  ayrılmasıdır (Bölüm 0, madde 1).

Anthracite'te kapılar şu sırayla çalışır: `patsopt -tc` (tip denetimi) → `patsopt` C üretimi →
clang; `.githooks/pre-commit` = `ats_purity.py --staged` (engeller) + `ats_paranoid.py --staged`
(yalnız uyarır) + `ats_modules.py` (engeller); CTest: `ats_purity`, `ats_modules`,
`c_bindings`, `ats_ast_check`, kural birim testleri ve `negative` etiketli derleme-reddi
testleri.

---

## Bölüm 0 — Mimari ilkeler (tasarım kuralları)

Bu bölüm kodun nasıl *tasarlanacağını* söyler. Hangi maddenin makinece zorlandığı her maddede
G numarasıyla belirtilir; G numarası olmayan madde gelenektir (bkz. "Zorlanmayan ama ilke olarak
yazılı olanlar").

Kod yazarken, düzenlerken ya da refactor ederken sıra şudur: önce **alan tipleri, durum
tipleri ve hata/ret tipleri** tanımlanır; sonra mantık, adı amacını söyleyen **tek işli
fonksiyonlara** ayrılır; girişte **koruma dalı** (guard) kullanılır, derin `if/else` kapsamlı
`case+` ya da tablo eşlemesine çevrilir; dış bağımlılık eklenmez, dilin tip sistemi kullanılır.

1. **Tek sorumluluk ve tek soyutlama düzeyi (SRP / SLAP).** Bir fonksiyon tek mantıksal iş yapar:
   doğrulama + iş mantığı + G/Ç aynı gövdede birleşmez; yönlendirici fonksiyon bit kaydırma, ofset
   aritmetiği ya da ham tampon indeksleme yapmaz. Bayrak parametresi (`f(x, true)`) yerine iki
   fonksiyon ya da `datatype` + `case+`. **Satır sınırı yoktur**; ölçüt işin mantıklı alt
   parçalara ayrılmasıdır: bölme karmaşayı artırıyorsa (varyant başına bir kol olan kapsamlı kod
   tabloları, veri tabloları) bölünmez.
2. **Stringly-typed yasak.** Durum, olay, rol, işlem türü ham `string` ya da sihirli `int` ile
   temsil edilmez: `datatype`, `sortdef`/`stadef` indeksi ya da `bool`. Tamsayı kodu yalnız
   `*_code` / `*_of` / `*_try` dönüştürücülerinde bulunur. Uzunluk, piksel, bayt değeri, X tuş
   kodu, OpenGL sabiti gibi gerçek sayılar sahte `datatype` yapılmaz.
3. **Akış.** `if/else` derinliği 2'yi geçmez; hata ve sınır durumları başta koruma dalıyla
   döner. Üç ve daha çok durumlu süreç açık durum makinesidir: kapsamlı `case+` (G05), aşama
   tipte ise tip-durum (G23).
4. **Saf çekirdek, emirli kabuk.** Hesap, dönüşüm ve kural saf fonksiyonlardadır; ekran, dosya,
   saat, log etkileri kabuğa itilir ve imzada etki kanıtı taşır (G21). Değerler varsayılan
   olarak değişmezdir.
5. **Hata ve sözleşme.** Sessiz başarısızlık yoktur: sonuç tipi (`Option_vt`, `@(bool, x)`,
   adlı sonuç `datatype`'ı) ya da tasarım ihlalinde belirleyici durma (`anth_die_*`). Ön koşul
   tipte yazılır (G09, G15); atılan sonuç gerekçe taşır (G26).
6. **Sınırda bir kez ayrıştır (parse, don't validate).** Dış değer (X sunucusu, dosya, ortam)
   sınırda bir kez kanıtlı tipe çevrilir; iç katman tekrar denetlemez (G13, G14).
7. **Veri odaklı tasarım.** Sıcak yolda ardışık bellek (düz diziler, SoA), işaretçi zinciri yok,
   gereksiz kopya ve tahsis yok; büyük sabit veri dosya düzeyinde tablodur (G08, G09).
8. **Kaynak yaşam döngüsü.** Her kaynak doğrusal bir değerin ömrüne bağlıdır (G07); elle
   "temizliğe atla" akışı yoktur. Kalıcı veri atomik yazılır: `.tmp` dosyası + `flush` + `fsync`
   + `rename`; yazma ya da eşitleme başarısızsa eski dosyanın üzerine yazılmaz.
9. **Eşzamanlılık.** Paylaşılan yazılabilir durum yerine mesajlaşma; kilit zorunluysa sabit
   edinme sırası; dış mutasyon uçları yinelenebilir (idempotent).
10. **Kompozisyon ve kapsülleme.** Kalıtım yok; küçük modüller birleştirilir. Modülün iç yapısı
    sızmaz: dışarıya opak tip ve küçük bir `.sats` yüzü açılır (G03, G24).
11. **Yapılandırılmış gözlemlenebilirlik.** Log serbest metin değil anahtar-değer satırıdır:
    olay adı, durum (`rejected`/`failed`), neden ve adlı yedek (G14).
12. **Sıfır bağımlılık.** Veri yapıları dilin doğrusal tipleriyle yazılır; C yalnız ABI
    zorunluluğu olan sınırdadır (G16, G17).

---

## Bölüm A — Tip sisteminin bütünlüğü (kaçış yok)

### G01. Tip sistemi atlanamaz (`$UN` / `$UNSAFE` yok)

1. **Ne:** Kaynakta tip denetimini askıya alan hiçbir ifade yoktur; her ifadenin tipi,
   doğrusallığı ve statik indeksi derleyici tarafından denetlenmiştir.
2. **Mekanizma:** lint `ATS001` (`\$UNSAFE\b|\$UN\b` ve `unsafe.sats`/`unsafe.dats` yükleyen
   dize). İkinci görüş: `ats_ast_check.py` `patsopt --jsonize-2` AST'sinde `unsafe.sats`
   staload'unu ve `$UN` takma adlarını arar (regex kaçırırsa `gate=MISSED` hatası).
3. **Nasıl:** Değeri tipli bir okuyucudan geçir (bkz. G08) ya da işlemi opak sahibin içinde
   ispatla.
4. **Yasak:** `$UNSAFE.cast`, `$UN.ptr0_get`, `staload UN = "prelude/SATS/unsafe.sats"`.
   İstisna listesi yoktur; sınır dosyaları da muaf değildir.
5. **Sınır:** Yalnız ATS kaynağını kapsar; C (`.cats`, `.c`, `%{ %}` blokları) kapsam dışıdır
   (bkz. G16–G19).

### G02. Aksiyom ve denetimsiz dönüşüm yok

1. **Ne:** Her önerme yapıcı olarak ispatlanmıştır: `false`'tan türetilmiş bir ispat yoktur.
2. **Mekanizma:** lint `ATS002`: `castfn`, `praxi`, `castvwtp*`, `$solver_assert` her yerde
   yasak; gövdesiz `prfun`/`prfn` ancak aynı ağaçta `primplement` ile ispatlanıyorsa geçer.
   `ats_ast_check` aynı yapıları AST'den bulur (`D2Cdcstdecs`).
3. **Nasıl:** Lemma `.sats`'ta bildirilir, `.dats`'ta `primplement` ile kanıtlanır.
   Anthracite'teki örnek (`src/data_font/glyph/position/glyph_position_lookup_graph_types.sats`
   + `..._map.dats`):
   ```ats
   prfun glyph_position_lookup_graph_row_fits{r,l,w,o,c:int | 0 <= r; r < l; 0 <= w}(
       a: MUL(r, w, o), b: MUL(l, w, c)): [o + w <= c] void
   primplement glyph_position_lookup_graph_row_fits{r,l,w,o,c}(a, b) = let
       prval a1 = mul_add_const{1}(a)
       prval [e:int] rest = mul_istot{l - r - 1,w}()
       prval () = mul_nat_nat_nat(rest)
       prval whole = mul_distribute2(a1, rest)
       prval () = mul_isfun(whole, b)
   in () end
   ```
4. **Yasak:** `praxi`, `castfn`, `extern prfun` + `primplement`siz kullanım, `$solver_assert`.
5. **Sınır:** Prelude'un kendi aksiyomları (`mul_istot` vb.) güvenilen tabandır. `ats_ast_check`
   statik bildirimleri (`$extype`, `sortdef`, `stadef`) ve makro açılımlarını göremez.

### G03. Soyut tipin içi yalnız onaylı sahipte açılır (`assume` sınırı)

1. **Ne:** Her soyut tipin (`abstype`/`absvtype`/`absviewtype`/`absview`) gerçeklenmesi tam bir
   kez, adı belli tek dosyada yapılır; tipin değişmezlerini elle koruyan kod o dosyayla sınırlıdır.
2. **Mekanizma:** lint `ATS003`: `assume X` yalnız `ats_purity.toml [assume]` tablosundaki ad
   için ve tablodaki dosyada; aynı ad iki kez ya da hiç `assume` edilmezse hata.
   Anthracite tablosu 10 satırdır: `Buf`, `BufN` (`src/mem.dats`), `DocOf`, `Font`, `Image`,
   `Rend`, `Plat`, `App`, `Ingress`, `WorkerIngress` (`src/ingress/ingress.dats`).
3. **Nasıl:** `.sats`'ta `absviewtype Buf = ptr` (arayüz), sahip `.dats`'ta tek `assume`.
   Anthracite'teki örnek (`src/mem.dats`): `assume Buf = [n:nat] Buf_(n)` ve
   `assume BufN(n) = Buf_(n)`; `Buf_` bir `datavtype`'tır (`BUF of (arrayptr, cap, len)`),
   yani temsil de ATS tipiyle tutulur.
4. **Yasak:** Tabloya yeni satır (güvenilen tabanı genişletir, "tasarım kararı"); sahip dışında
   `assume`.
5. **Sınır:** Sahip dosyanın içindeki değişmezler derleyiciyle değil yazarla korunur
   (paranoyak denetçi bunu `PX03 {izinli}` diye listeler). Tablonun büyümemesi makinece
   engellenmez (bkz. G28).

### G04. İndeks kazandırma/düşürme yalnız airlock'ta

1. **Ne:** `g0` (indekssiz) ↔ `g1` (statik indeksli) tamsayı dönüşümü tek bir dosyada olur;
   başka hiçbir yer bir değere kanıtsız indeks kazandıramaz.
2. **Mekanizma:** lint `ATS004` (`g1ofg0*`, `g0ofg1*`) `[airlock] files` dışında yasak;
   `ats_ast_check` `D2Esym` düğümlerinde de arar.
3. **Nasıl:** `airlock_int(x): [i:int] int(i)` — **hiçbir olgu iddia etmeyen** yükseltme;
   ardından sınır bir `if` ile kurulur (bkz. G08). `airlock_int0` indeksi atar,
   `airlock_string` `string(n)` verir.
4. **Yasak:** `g1ofg0`, `g0ofg1`, onları saran yeni yardımcılar.
5. **Sınır:** `airlock_int` bilgi taşımaz; çağıran her sınırı kendisi sınamak zorundadır.

### G05. Kapsamlı örüntü eşleme (`case+`, `val+`)

1. **Ne:** Her eşleme tüm kurucuları kapsar; eksik dal derleme hatasıdır, yeni kurucu
   eklendiğinde unutulan her eşleme derlemede yakalanır.
2. **Mekanizma:** `case+` için kapsam denetimi **derleyicinindir** (eksik dal hata).
   lint `ATS005`: düz `case`, `case-`, `val-`, `val Ctor(...)`/`val ~Ctor(...)` (çürütülebilir
   bağlama) ve `$showtype` yasak. lint `ATS006`: datatype üzerinde `| _ =>`, `| x =>` ya da
   `| (_, _) =>` joker dalı yasak; tek istisna diğer tüm dalları int/char sabiti olan eşleme.
3. **Nasıl:**
   ```ats
   case+ nat_ix(from_i) of
   | ~None_vt() => (* görünür ret *) ...
   | ~Some_vt(p) => ...
   ```
   Kurucu gruplamak gerekiyorsa grup tipi ayrı nullary `datatype` olur, yüklü tip `datavtype`.
4. **Yasak:** `case`, `case-`, `val-`, joker dal, `$showtype` kalıntısı.
5. **Sınır:** `ATS006` regex'tir; joker tespiti dal sözdizimine bakar. `ats_ast_check` düz
   `case` kapsamını göremez. Tamsayı/karakter üzerindeki eşlemede joker meşrudur ve sayı
   uzayının kapsandığını kanıtlamaz.

### G06. Kaçış yapıları yok (istisna, döngü, etki maskesi, ham işaretçi)

1. **Ne:** Kontrol akışı ve bellek erişimi tipli kalır: istisna fırlatılmaz, etki sistemi
   maskelenmez, metrik taşımayan döngü yoktur, işaretçi ham okunmaz.
2. **Mekanizma:** lint `ATS009` (her ATS dosyasında, sınır dosyaları dahil): `$extfcall`,
   `$extmcall`, `$effmask*`, `$vcopyenv*`, `$tempenver`, `$raise`, `try`, `exception`,
   `while`/`while*`, `for`/`for*`, `ptr0_get/set`, `ptr_get0/set0`. Sınır dışında ayrıca
   `$extval`, `$extype`, `$extype_struct`, `$extkind`, `extern val/var`. `ats_ast_check` aynı
   düğümleri (`D2Ewhile`, `D2Etrywith`, ...) AST'den doğrular.
3. **Nasıl:** Döngü = metrikli kuyruk özyinelemesi (G11, G12); hata = sonuç tipi (G09).
4. **Yasak:** Yukarıdaki yapılar.
5. **Sınır:** Prelude içindeki döngüler ve C taraf kapsam dışıdır.

---

## Bölüm B — Doğrusal sahiplik ve bellek

### G07. Doğrusal sahiplik: her kaynak tam bir kez tüketilir

1. **Ne:** `absvtype`/`datavtype`/`absview` değerleri ne kopyalanır ne unutulur: her yol
   değeri tam bir kez tüketir (serbest bırakır ya da devreder). Sızıntı ve çift serbest
   bırakma tip hatasıdır.
2. **Mekanizma:** ATS2 doğrusal tip denetimi (`error(3)` ... `needs to be consumed`).
   Negatif test: `font_temporary_ownership_type_error`
   (`tests/contracts/expect_font_temporary_error.cmake`) altı sonuç türünü
   `fun dropped(result: T): void = ()` ile bırakmayı dener; her biri reddedilmelidir.
3. **Nasıl:** `!T` ödünç alır, `T` tüketir (sahiplik devri), `&T >> T'` yerinde değiştirir.
   Anthracite'teki örnek (`src/mem.sats`):
   ```ats
   absviewtype Buf = ptr
   fun buf_free(b: Buf): void
   fun buf_index_open(b: Buf): [n:nat] BufN(n)          (* kopyasız *)
   fun buf_index_close{n:nat}(b: BufN(n)): Buf
   fun buf_index_var(b: &Buf >> BufN(n)): #[n:nat] void
   ```
   Tüketim `val+ ~BUF(A, cap, len) = b`, ödünç inceleme `case+ b of | @BUF(...) => ...
   fold@(b)` ile yapılır.
4. **Yasak:** Sahip modül dışında `__free`/`free@`/`ptr_free` ile elle tüketim (paranoyak
   `PX36` uyarır, kapı engellemez); doğrusal değeri kayda kanıtsız `ptr` olarak koymak.
5. **Sınır:** Tip, *ATS2 tarafında* tam-bir-kez tüketimi kanıtlar; C'nin gerçekten belleği
   bıraktığını (ör. `arrayptr_free`) kanıtlamaz. X11/GL/stb tahsisleri kapsam dışıdır;
   Anthracite bunları LSan ve `mem_live` sayacıyla *sınar* (ispat değildir).

### G08. Kutulu nonlinear datatype yok (GC'siz sızıntı yok)

1. **Ne:** Yüklü kurucusu olan her `datatype` her kurulumda GC'siz bir kutu ayırır; bu yüzden
   yüklü sum tipleri doğrusaldır ve `~` ile tüketilir.
2. **Mekanizma:** lint `ATS012`: `of ()` dışında yük taşıyan kurucusu olan `datatype`
   bildirimi yasak (`[payload_datatypes]` istisna tablosu Anthracite'te boştur).
3. **Nasıl:** `datavtype ContextAction = | CtxNone | CtxWrap of WrapEdit | ...` (Anthracite'teki
   örnek: `src/ui_workspace/commands/ui_menu.sats`); geçici sonuçlar `Option_vt` ya da düz
   kayıt `@{found = bool(b), at = int(k)}`.
4. **Yasak:** Yüklü `datatype`; kutulu `Option`/`Some`/`None`.
5. **Sınır:** `ATS012` yalnız *ağaçta bildirilen* datatype'ları görür; prelude'un kutulu
   `Option`/`list` kullanımı lint'le **yasaklanmaz** (Anthracite `src/`'de kullanılmıyor, ama
   bunu bir kural zorlamıyor). Bellek ayırıcı politikası için G25.

### G09. Sınır kanıtlı indeksleme (bağımlı tipler; çalışma zamanı denetimi yok)

1. **Ne:** Kapasitesi `n` olan tampona her erişim `0 <= i < n` (sözcük erişiminde
   `4*i + 4 <= n`) kısıtının çözücü tarafından kanıtlandığı yerde derlenir; aralık dışı erişim
   derleme hatasıdır, çalışma zamanında hata yolu yoktur.
2. **Mekanizma:** Tip denetimi (`unsolved constraint`). Negatif test `bufn_index_type_error`
   (`tests/memory/bufn_out_of_range.dats`: kapasite 8 tampona `bufn_get(b, 8)`; derlenirse test
   başarısız). lint `ATS015`: `buf_get/set/get32/set32/get_or_zero/set_f32` ve onları yeniden
   adlandıran `bv_*`/`field_*` çağrı sayısı dosya başına donmuş sayıyı aşamaz (tablo boş = her
   dosyada 0; yalnız `src/mem.*` muaf). lint `ATS016`: `airlock_below`, `airlock_word`,
   `airlock_span`, `bufn_index`, `slot_check` adlarının çağrısı yasak (tablo boş).
3. **Nasıl:** Anthracite'teki örnek (`src/mem.sats`):
   ```ats
   fun bufn_get{n:nat}{i:nat | i < n}(b: !BufN(n), i: int(i)): [v:nat | v < 256] int(v)
   fun bufn_get32{n:nat}{i:nat | 4 * i + 4 <= n}(b: !BufN(n), i: int(i)): StoredWord
   ```
   İndeks tipi: `typedef NodeIx(n:int) = [k:nat | k < n] int(k)`. Sonlanma metriğiyle birlikte
   tarama: `fun scan_fwd{l:addr}{n:nat}{i,h:nat | i <= h; h <= n} .<h-i>. (...)`.
4. **Yasak:** Dinamik ofsetli erişim, erişim başına çalışma zamanı denetim kapısı, denetimi
   yalnız yeniden adlandıran sarmalayıcı.
5. **Sınır:** Çözücü yalnız **doğrusal** aritmetik kanıtlar: `y*stride + x` gibi değişken
   çarpımlı indeksler statik kanıtlanamaz (`MUL` dataprop'u ve lemma gerekir, bkz. G02 örneği).
   Okunan baytın *anlamı* (ör. geçerli UTF-8) indeks garantisinin parçası değildir.

### G10. Ham C bellek erişimi yalnız sahip modülde

1. **Ne:** Adres+uzunluk çiftinin tipe bağlı olmadığı ham okuma/yazma yalnız tampon sahibinde
   bulunur.
2. **Mekanizma:** lint `ATS013`: `mem_byte`, `mem_set_byte`, `mem_i32`, `mem_set_i32`,
   `mem_set_f32`, `mem_ptr_at`, `ptr_string` yalnız sınır dosyalarında ve `[raw_memory] files`
   listesinde (`src/mem.dats` + bir test).
3. **Nasıl:** Tampon erişimi `BufN` + `bufn_*` ya da toplam tarama ilkelleri
   (`buf_peek`, `buf_range_eq`, `buf_find_byte`).
4. **Yasak:** Listeye yeni dosya; ham `ptr` okuma/yazma.
5. **Sınır:** Sahip modülün içi elle doğrulanır; kullanım-sonrası-serbest ve taşma orada
   ispatlanmaz.

---

## Bölüm C — Sınır, airlock ve dış değerler

### G11. Sonlanma: her özyinelemede azalan metrik

1. **Ne:** Her özyinelemeli fonksiyon (ve `fun ... and ...` grubu) sonlanır: statik bir doğal
   sayı (ya da sözlük sıralı demet) her çağrıda kesin azalır.
2. **Mekanizma:** Metrik yazıldığında azalmayı `patsopt` denetler. lint `ATS010`: bir
   `fun`/`fnx`/`and`/`implement` grubunda çağrı çevrimi varsa başlıkta `.<...>.` (ya da
   `implement` için bildirimde metrik) bulunmalı. İstisna: `[[nonterminating]]` (dosya, ad,
   gerekçe); Anthracite'te 5 satır: `worker_loop`, `await_init`, `push_result`, `await_pool`,
   `frame_loop`.
3. **Nasıl:**
   ```ats
   fun nul_scan{l:addr}{n:nat}{i:nat | i <= n} .<n-i>. (...)
   fun mitem ... .<7-l, rank, b-p>. ...   (* sözlük sıralı metrik *)
   ```
   Yakıt (azalan sayaçla sonlanma) yoktur; boyut tavanı ya da düşmanca girdi bütçesi adlı ve
   gerekçeli bir sabittir (`GLYPH_WORK_BUDGET`, `CAS_RETRY_LIMIT`) ve tükenmesi açık bir
   rettir ya da `anth_die_*` ile durmadır.
4. **Yasak:** Metriksiz özyineleme; `[[nonterminating]]` listesine satır eklemek.
5. **Sınır:** Sonlanma ≠ canlılık: listedeki fonksiyonların ilerlemesi tiple değil testlerle
   (TSan, ölçekleme sözleşmeleri) sınanır. Lint çevrimi yalnız **aynı `and` grubundaki**
   adlar arasında arar: ayrı bildirilmiş fonksiyonlar arası karşılıklı özyineleme lint'ten
   kaçabilir (metrik yazılmamışsa derleyici de sonlanmayı denetlemez). Metrik büyüklüğü
   çalışma süresine üst sınır vermez.

### G12. Yığın sınırlı: kuyruk olmayan özyineleme yok

1. **Ne:** Yığın derinliği girdiye bağlı büyümez: her özyineleme kuyruk konumundadır ya da
   derinliği girdiden bağımsız küçük statik bir sabitle sınırlıdır.
2. **Mekanizma:** lint `ATS014`: çevrimdeki her çağrının kuyruk konumu metinden çıkarılır
   (`then/else/in/andalso/orelse/=>` sonrası ve `end`/`)`/`|` öncesi; `val r = f(x) prval () =
   fold@(l) in r end` kuyruk sayılır). İstisna `[[bounded_recursion]]` (dosya, adlar, sınır,
   gerekçe); `ats_purity.py --list-non-tail` listeler.
3. **Nasıl:** Biriktirici parametre, yerinde `&T >> _` + `fold@`, sabit arena. Sınırlı ağaç
   özyinelemesinde derinlik statik metrikle taşınır (`quad_subdiv`: `d` başlangıç 4).
4. **Yasak:** Doğrusal yürüyüşte biriktiricisiz özyineleme; listeye satır eklemek.
5. **Sınır:** Kural kaynak metindeki *konumu* denetler; üretilen C'nin gerçekten atlama
   yaptığını denetlemez. Anthracite `CMakeLists.txt` yorumu Debug profilin "kuyruk çağrısı
   elemesi olmadan yığını kullandığını" söyler; hangi çağrı türlerinin (kendine / karşılıklı)
   Release'te döngüye çevrildiği **doğrulanmadı**. Listedeki "statik sınır" yazarın
   iddiasıdır.

### G13. Airlock: dış tamsayı çalışma zamanı denetimiyle içeri alınır, ihlalde durur

1. **Ne:** Bir `g0` tamsayı statik bir olguyla (`nat`, `pos`, 32 bit aralık) içeri alındıysa,
   program devam ettiği sürece olgu doğrudur: ihlalde süreç `abort()` ile durur.
2. **Mekanizma:** Tek dosya (`src/airlock.sats` + `.cats`): `airlock_nat` (`n < 0` →
   `event=airlock_nat status=failed value=..` + abort), `airlock_pos`, `airlock_i32` (64→32 bit
   daraltma). `ATS004` g0/g1 dönüşümünü yalnız burada bırakır; `ATS008` `anth_die_*`
   bağlamalarını yalnız `airlock.sats`'ta bırakır. Negatif test `airlock_narrow_abort`
   (taşma ve alttan taşmada abort + log beklenir).
3. **Nasıl:**
   ```ats
   fun airlock_i32(value: llint): int = "mac#anth_airlock_i32"
   fun anth_die_box{a:vtype}(): a = "mac#anth_die_box"   (* _Noreturn: değer asla üretilmez *)
   fun anth_die_drop{a:vt@ype}(x: a): void = "mac#anth_die_void"
   ```
4. **Yasak:** Yeni `airlock_nat` çağrısı (`ATS018`, tablo boş = `src/` içinde 0; Anthracite'te
   gerçekten 0 kullanım var); `airlock_nat(imax(0, ...))` sessiz kırpma (`ATS017`); yeni
   çalışma zamanı indeks kapısı (`ATS016`); `bool abort`.
5. **Sınır:** **Çalışma zamanı denetimidir, ispat değildir**: olgu yalnız C'deki `if`
   çalıştıktan sonra doğrudur ve ihlal programı öldürür. Kullanıcı girdisi ve normal biten
   sınırlar airlock'a hiç gelmemelidir (bkz. G14). `anth_die_box` sağlamlığı C'deki
   `_Noreturn`'a dayanır.

### G14. Dış değer bir kez ayrıştırılır; ret görünür ve loglanır (parse, don't validate)

1. **Ne:** Dışarıdan gelen değer sınırda bir kez kanıtlı tipe çevrilir; çevrilemeyen değer
   sessizce kırpılmaz, `Option_vt`/`found=false` olarak döner ve çağıran onu adı konmuş bir
   yedekle loglayarak reddeder. İç çekirdek tekrar denetim yapmaz.
2. **Mekanizma:** Tip denetimi (`Option_vt` tüketimi zorunlu, `found` dalında indeks kanıtı)
   + ratchet'ler: `ATS017` (sessiz `airlock_nat(imax(0,…))`), `ATS018` (`airlock_nat`),
   `ATS021` (aynı ya da önceki satırda `(* clamp: neden *)` gerekçesi olmayan `imax(0, …)`).
   Hepsinin tablosu boş: `src/`'de sayı 0 (yalnız `src/airlock.*` muaf).
3. **Nasıl:** Anthracite'teki örnekler:
   ```ats
   (* src/foundation/nat_ix.hats *)
   fn nat_ix(x: int): Option_vt([n:nat] int(n)) = let
       val i = airlock_int(x)
   in if i >= 0 then Some_vt(i) else None_vt() end

   (* src/data_ast/document/doc.sats: kutusuz, tahsissiz ayrıştırıcı sonucu *)
   typedef NodeIxRead(n:int) = [b:bool][k:int | (b && k >= 0 && k < n) || (~b && k == 0)]
       @{ found = bool(b), at = int(k) }
   fun node_ix{n:nat}(n: int(n), i: int): NodeIxRead(n)
   ```
   Ret logu biçimi: `event=<olay> status=rejected reason=<neden> fallback=<yedek_adı>`
   (ör. `event=font_outline_compound status=rejected reason=component_depth
   fallback=empty_glyph`). Üretici sözleşmesini çiğneyen sonuç için `checked_upto`/`checked_nat`
   (`src/foundation/checked_ix.hats`): `event=int_range status=rejected op=<yer> value=<x>`
   yazar, sözleşmenin adlandırdığı uca çeker.
4. **Yasak:** Gerekçesiz kırpma, sahte varsayılan, kurtarılabilir hatada (çizim/yerleşim/analiz
   reddi) `anth_die_*`.
5. **Sınır:** Log satırının yazılması, `fallback=` adı ve "ret sessiz değil" ilkesi **lint'le
   zorlanmaz**; yalnız kırpma/`airlock_nat` sayıları zorlanır. `(* clamp: *)` gerekçesinin
   *doğru* olduğu denetlenmez. Paranoyak denetçi hata kurucusunun sabite eşlenmesini (`PX18`)
   ve `else 0` gibi sessiz dalları (`PX38`) yalnız uyarı olarak listeler.

### G15. Aralık tipli dönüşler ve tipli "yok" değerleri

1. **Ne:** Açık bir `.sats` yüzündeki fonksiyonun dönüşü aralığını tipte taşır; `~1` = "yok"
   nöbetçisi tipte görünür (`r >= ~1`), çağıran onu geçerli değer sanamaz.
2. **Mekanizma:** lint `ATS020` (belgesinde `~1`/`-1` geçen ama `: int` dönen açık fonksiyon,
   tablo boş = 0) ve `ATS022` (açık yüzde çıplak `: int` dönüş, tablo boş = 0; `= "mac#…"`
   C bağlamaları sayılmaz). İşaretli doğası olan değerler adlı türle döner
   (`src/foundation/int_kinds.sats`: `ScreenX`, `ScreenY`, `PixelDelta`, `FontUnitDelta`,
   `ByteOffset`, `StoredWord`).
3. **Nasıl:**
   ```ats
   fun find_substr{n:nat}(b: !BufN(n), s: string, from_i: int): [r:int | r >= ~1] int(r)
   fun ui_fit_str_bytes(...): [k:nat] int(k)
   ```
4. **Yasak:** Açık yüzde çıplak `int` dönüşü; belgede `~1` deyip tipte saklamak.
5. **Sınır:** Adlı türler (`typedef ScreenX = int`) **yalnız belgedir**, çözücü için düz
   `int`'tir. `ATS020/022` yalnız açık `.sats`'a bakar (`private/`, `*_internal.*` hariç) ve
   satır biçimli regex'tir. Parametrelerdeki çıplak `int` zorlanmaz (paranoyak `PX21` uyarır).

### G16. Satır içi C ve C bağlamaları yalnız sınır dosyalarında

1. **Ne:** Tip denetimi dışındaki C kodu ve C'den içe alınan her sembol, adı listelenmiş az
   sayıda sınır (OS/X11/GL/ayırıcı adaptörü) dosyasındadır.
2. **Mekanizma:** lint `ATS007` (`%{ %}` yalnız `[boundary] files`; çekirdek kök hücre
   birimlerinde blok yalnız `#include "…"`, `#define X 1`, `ANTH_*()` satırları içerebilir),
   `ATS008` (`mac#`/`ext#`/`sta#` dizeleri yalnız sınırda; ATS'te gerçeklenip C adıyla dışa
   verilen fonksiyon muaf; `anth_die*` yalnız `die_owner`), `ATS009` (`$extval`/`$extype`/
   `extern val` sınır dışında).
3. **Nasıl:** C ABI zorunluluğu olan çağrı `.sats` sınır yüzünde `= "mac#c_adı"` ile bildirilir,
   iş mantığı ATS'te kalır.
4. **Yasak:** Algoritmik C, sınır dışı bağlama, sınır listesine dosya eklemek.
5. **Sınır:** `mac#` imzasının C tarafıyla uyumunu `patsopt` denetlemez (bkz. G18).

### G17. C kaynakları listeli; sınır C'si döngüsüz; eski C yalnız küçülür

1. **Ne:** Ağaçtaki her C dosyası adıyla bilinir; adaptör C'si döngü içermez; dondurulmuş eski
   C'nin döngü sayısı artamaz.
2. **Mekanizma:** lint `ATS011`: `[c_sources] files` dışında `.cats/.h/.c` yasak (`vendor/`
   hariç); `loop_free` listesindeki dosyada `for|while|goto|do` sözcüğü yasak;
   `[legacy_c_loops]` dosyalarında sayı donmuş değeri aşamaz.
3. **Nasıl:** C tarafında yalnız tek satırlık, dalsız makrolar ve `static inline` adaptörler;
   döngü ATS'e taşınınca donmuş sayı düşürülür.
4. **Yasak:** Listesiz C, adaptörde döngü.
5. **Sınır:** Sayım sözcük bazlıdır; dallı ama döngüsüz C, `malloc`, işaretçi aritmetiği
   engellenmez (paranoyak `PX33` uyarır).

### G18. C bağlama imzaları gerçek C bildirimine uyar

1. **Ne:** Her `mac#`/`ext#`/`sta#` bağlamasının parametre sayısı, tip sınıfı (tamsayı /
   kayan / işaretçi / void) ve tamsayı genişliği clang'ın gördüğü C bildirimiyle aynıdır.
2. **Mekanizma:** `tools/lint/c_bindings.py` (CTest `c_bindings`): sınır dosyalarının C
   bloklarından bir sonda birimi kurar, clang JSON AST'siyle karşılaştırır. Çözülemeyen sembol
   ve fonksiyon-benzeri makroya bağlama hatadır; makro yalnız `[[c_macro_bindings]]` listesinde
   (dosya, ad, gerekçe) izinlidir ve artık makro olmayan liste satırı da hatadır.
3. **Nasıl:** Proje makrosu yerine açık tipli `static inline` C fonksiyonu.
4. **Yasak:** Tipsiz makroya bağlama.
5. **Sınır:** Aynı genişlikte işaret farkı yalnız nottur. C fonksiyonunun *davranışı*
   (dönüş aralığı, doğrusallık, yan etki, `snprintf` kapasitesi) kanıtlanmaz.

### G19. Derleyiciden ikinci görüş (regex kapısının kaçırdığını yakalar)

1. **Ne:** G01, G02, G03, G04, G05 (`case-`/`val-`), G06, G16 yasakları makro/`#include`
   açıldıktan sonraki AST'de de yoktur; kapının hiç taramadığı bir dosyayı `patsopt` okumaz.
2. **Mekanizma:** `tools/lint/ats_ast_check.py` (CTest `ats_ast_check`): her `src/`, `tests/`,
   `tools/script/` birimi için `patsopt --jsonize-2`; `gate=MISSED` (yalnız AST görür) ve
   ATS dışı uzantılı `#include` hata.
3. **Nasıl:** Kapı ile AST denetimi birlikte koşar; politika tek yerden (`ats_purity.toml`).
4. **Yasak:** Bu dosyayı gerekçesiz büyütmek (güvenilen tabanı genişletir).
5. **Sınır:** Makro açılımı, statik bildirimler, düz `case` kapsamı, `ATS006`, `ATS010`–`ATS016`
   ve C kaynakları regex kapısında kalır.

### G20. İşaretli tamsayı taşması sessizce sarmaz

1. **Ne:** ATS2 tamsayıları matematiksel sayar; üretilen C'de `int/lint/llint` için `+ - * /
   mod neg abs succ pred` taşarsa (sıfıra bölme, `MIN / -1`, `-MIN` dahil) süreç
   `event=int_overflow status=failed op=… a=… b=…` yazıp durur; sarmalanmış bir değerle
   ispatlar sürmez.
2. **Mekanizma:** Derleme düzeni: `add_compile_definitions(_ATS_CCOMP_PRELUDE_USER_=
   "checked_int.cats")` her üretilmiş C dosyasına prelude'dan sonra `src/checked_int.cats`'i
   ekler; o dosya prelude işlemlerini `__builtin_*_overflow` kullanan `anth_checked_*`
   işlevlerine yönlendirir. Negatif test `int_overflow_abort`.
3. **Nasıl:** Kasıtlı mod-2^n aritmetiği 64 bitte hesaplanıp `airlock_i32` ile daraltılır ya da
   işaretsiz türde yazılır.
4. **Yasak:** Taşmaya dayanan işaretli aritmetik.
5. **Sınır:** **Çalışma zamanı denetimidir**, taşmamanın ispatı değil. İşaretsiz ve kayan
   nokta aritmetiği kapsam dışı; prelude'un kendi `.cats` içindeki işlemler yönlendirilmez.

---

## Bölüm D — Yetki, etki ve durum

### G21. Etki yetkisi: dış dünyaya yalnız `Ingress` kanıtı tutan dokunur

1. **Ne:** Dosya sistemi, X11 olayı, pano, ortam, argüman, saat, fontconfig okuyan ya da yazan
   her işlem doğrusal bir yetki kanıtı ister; kanıtı yalnız kabuk tutar, ispatlı çekirdek dış
   girdiyi ancak kanıtlı tip ya da görünür `Rejected` olarak alır.
2. **Mekanizma:** Tip denetimi (`absview Ingress`, `pf: !Ingress |`, derlemede silinir) +
   lint `ATS023` (`ingress_open` yalnız `src/main.dats`'ta tam bir kez; `ingress_worker_open`
   yalnız işçi iş parçacığı girişinde bir kez; `tests/` muaf) + modül kuralları `M005` (ham dış
   dünya yüzleri — `os/fs.sats`, `x11_events.sats` vb. — yalnız `src/ingress/` ve sahipleri
   tarafından içe alınır; `ingress.toml` tablosu yalnız küçülür, şu an boş) ve `M006`
   (`src/ingress/*.sats` yalnız kabuk modüllerinden içe alınır).
3. **Nasıl:** Anthracite'teki örnek (`src/ingress/ingress.sats`):
   ```ats
   absview Ingress
   absview WorkerIngress                 (* iş parçacığı başına ayrı yetki *)
   fun ingress_open(): (Ingress | void)
   prfun ingress_close(pf: Ingress): void
   fun ingress_read_note(pf: !Ingress | path: string): NoteRead
   fun ingress_worker_grant(pf: !Ingress | ): (WorkerIngress | void)
   prfun ingress_worker_return(pf: !Ingress, w: WorkerIngress): void
   ```
   Gerçekleme: `assume Ingress = unit_v` (G03 tablosunda).
4. **Yasak:** İkinci `ingress_open`; çekirdek modülde ingress yüzünü içe almak; ham yüzü
   ingress dışından içe almak.
5. **Sınır:** Yetki bir tip işaretidir, çalışma zamanında hiçbir şey taşımaz. Saf C dize/sayı
   yardımcıları (`os/cstr.sats`) dış dünya sayılmaz. `ATS023` metin araması; `M005` yalnız
   `RAW_FACES` listesindeki yüzleri bilir. `main` öncesi okunan ortam (arena ayarları) kapsam
   dışıdır. Görünürlük modül sınırıyla (G24) korunur, tiple değil.

### G22. Etki isteği ile yanıtı türce eşleşir (`Need(k)` / `Answer(k)`)

1. **Ne:** Çekirdek dışarıya ihtiyacını tipli bir istekle bildirir; devam fonksiyonu yalnız
   aynı türdeki isteğin yanıtını alabilir (not isteği bekleyen yere dosya yanıtı verilemez).
2. **Mekanizma:** Tip denetimi: `datavtype Need(int)` / `datavtype Answer(int)` aynı statik tür
   indeksini (`stadef nk_note = 0`, `nk_file = 1`, ...) taşır.
3. **Nasıl:** Anthracite'teki örnek (`src/effect/need.sats`):
   ```ats
   datavtype Need(int) = | NeedNote(nk_note) of (Buf) | NeedFile(nk_file) of (Buf, int) | ...
   datavtype Answer(int) = | AnswerNote(nk_note) of (NoteRead) | AnswerFile(nk_file) of (FileRead) | ...
   fun answer_note(a: Answer(nk_note)): NoteRead
   ```
   Tek istekli iş `X_need(...): Need(k)` + `X_answer(..., Answer(k))`; çok adımlı iş
   `step(state, answer) → Done | Ask(Need(k), state)`.
4. **Yasak:** Çekirdekte doğrudan okuma/yazma/bekleme.
5. **Sınır:** Yorumlayıcının (kabuk) isteği doğru sistem çağrısıyla yanıtladığı tiple değil
   testle sınanır.

### G23. Tip-durum (type-state) makineleri: geçersiz geçiş derlenmez

1. **Ne:** Bir kaynağın aşaması tip indeksidir; geçiş eski aşamayı tüketip yenisini döndürür;
   yanlış aşamadaki işlem tip hatasıdır.
2. **Mekanizma:** Tip denetimi. Negatif test `glyph_run_phase_error`
   (`tests/font/glyph/run/glyph_run_wrong_phase.dats`: dondurulmuş koşuya ikame denemesi;
   `error(3)` + `unsolved constraint` beklenir).
3. **Nasıl:** Anthracite'teki örnek (`src/data_font/glyph/run/glyph_run_types.sats`,
   `glyph_run.sats`):
   ```ats
   datatype GlyphRunPhase(int) = RunNominal(0) | RunSubstitution(1) | RunPositioning(2) | RunFrozen(3)
   fun glyph_run_substitute(run: GlyphRun(0)): GlyphRun(1)
   fun glyph_run_position(run: GlyphRun(1)): GlyphRun(2)
   fun glyph_run_freeze(run: GlyphRun(2)): GlyphRun(3)
   fun glyph_run_single(run: GlyphRun(1), node: int, glyph: int): GlyphRunEdit(1)
   ```
4. **Yasak:** Aşamayı çalışma zamanı bayrağıyla taşımak (`bool frozen`).
5. **Sınır:** Yalnız tipe işlenmiş aşamaları kapsar; durumlar ve roller için
   `datatype`/`Toggle` kullanımı (ham string/magic int yasağı) **lint'le zorlanmaz**.

### G24. Modül sınırları: modüle yalnız açık `.sats` yüzünden erişilir

1. **Ne:** Bir modülün `private/` dosyaları, `*_internal.*` dosyaları ve `.dats/.hats` grupları
   yalnız o modül (ve alt modülleri) tarafından görülür; bir modül başkasının arayüzünü
   gerçekleyemez, açık yüzü `extern fun` ile atlayamaz.
2. **Mekanizma:** `tools/lint/ats_modules.py` (pre-commit + CTest): `M001` (özel dosya içe
   alma), `M002` (başkasının `.sats`'ındaki fonksiyonu `implement`), `M003` (başka modülde
   gerçeklenen fonksiyonu `extern fun`), `M004` (test alanı yalnız sınadığı modülün özel
   dosyalarını görür), `M005`/`M006` (G21).
3. **Nasıl:** Modül = `src/` altında bir dizin; dışa açık uç = doğrudan o dizindeki `.sats`.
4. **Yasak:** Yukarıdaki dört ihlal.
5. **Sınır:** İçe alma/`implement`/`extern` metin taramasıdır; açık yüz döngüleri
   (iki modülün birbirini içe alması) yasak değildir.

### G25. Ayırıcı tutarlılığı (`ATS_MEMALLOC_USER`)

1. **Ne:** ATS tahsisleri ile serbest bırakmaları aynı ayırıcıdan geçer; libc `free` ATS
   belleğine, ATS de libc belleğine dokunmaz.
2. **Mekanizma:** Derleme düzeni (`cmake/ATSGenerated.cmake`): `ANTHRACITE_ARENA=ON`
   (varsayılan) iken her yürütülebilir ve nesne kütüphanesinde `ATS_MEMALLOC_LIBC` tanımı
   `ATS_MEMALLOC_USER`'a çevrilir; tahsisler ATS2 arenasından (`kernel/arena.dats`) geçer.
3. **Nasıl:** Nesne kütüphaneleri yürütülebilirle aynı ayırıcı bayrağını kullanır.
4. **Yasak:** Ayrı ayırıcıyla derlenmiş nesneleri karıştırmak.
5. **Sınır:** Bu bir derleme yapılandırmasıdır, ispat değildir; `ANTHRACITE_ARENA=OFF` ya da
   çalışma zamanında `ANTHRACITE_ARENA=0` libc'ye döner. Sızıntısızlığı kanıtlamaz (G07, G08).

---

## Bölüm E — Kapıların kendisini koruyan kurallar

### G26. Başarı/başarısızlık bildiren sonuç gerekçesiz atılamaz

1. **Ne:** Sonucu atan yardımcı (`seen_int`, `seen_uint`, `seen_buf`) her kullanımda aynı ya da
   önceki satırda bir `(* ... *)` gerekçesi taşır.
2. **Mekanizma:** lint `ATS019` (dosya bazlı ratchet, tablo boş = gerekçesiz 0).
3. **Nasıl:** `(* seen: boyut zaten doğrulandı *) val () = seen_int(r)`.
4. **Yasak:** Gerekçesiz atma.
5. **Sınır:** Yalnız yorumun *varlığı* denetlenir, doğruluğu değil. `val _ = f(x)` ile atma
   kapıda yoktur (paranoyak `PX17` uyarır). Doğrusal sonuç zaten atılamaz (G07).

### G27. Negatif tip testleri: güvenlik iddiası derlenmeyen kodla sınanır

1. **Ne:** Her önemli tip garantisi için "derlenmemesi gereken" bir örnek vardır; tip
   gevşerse ve örnek derlenirse test kırmızı olur.
2. **Mekanizma:** CTest + `tests/contracts/expect_*.cmake`: `patsopt -tc` çalıştırılır,
   `RESULT EQUAL 0` ise `FATAL_ERROR`; ayrıca beklenen tanı (`unsolved constraint`,
   `error(3)`, `needs to be consumed`) aranır ki başka bir nedenle düşen derleme "geçti"
   sayılmasın. Anthracite'te `tests/contracts/` altında 21 derleme-reddi betiği (sınır,
   sahiplik, aşama, alan, önbellek tipleri), 3 çalışma zamanı durma testi
   (`airlock_narrow_abort`, `int_overflow_abort`, `recursion_abort`: süreç durmalı ve
   `event=... status=failed` yazmalı) ve 1 üretilmiş-C testi (`expect_utf8_flat_step.cmake`:
   sıcak UTF-8 adımının C çıktısında `ATSINSmove_con1/2`, `ATSINSmove_boxrec`, `ATS_MALLOC`
   bulunmamalı, yani adım kutu/tahsis üretmez).
3. **Nasıl:**
   ```cmake
   execute_process(COMMAND "${PATSOPT}" -tc -IATS "${SOURCE_DIR}/src"
     -d "${SOURCE_DIR}/tests/memory/bufn_out_of_range.dats"
     RESULT_VARIABLE RESULT ERROR_VARIABLE ERROR)
   if(RESULT EQUAL 0)
     message(FATAL_ERROR "An out-of-range BufN index was accepted")
   endif()
   if(NOT ERROR MATCHES "unsolved constraint")
     message(FATAL_ERROR "Unexpected compiler failure: ${ERROR}")
   endif()
   ```
4. **Yasak:** Test beklentisini değiştirmek; `WILL_FAIL`/`SKIP` ile ters çevirmek ya da atlamak
   (paranoyak `PX41` uyarır).
5. **Sınır:** Yalnız yazılmış örnekleri kanıtlar; tüm ihlal uzayını değil. Negatif testlerin
   varlığı lint'le zorlanmaz.

### G28. Muafiyet listeleri ve donmuş sayılar (ratchet) yalnız küçülür

1. **Ne:** Her istisna (sahip, sınır dosyası, sonlanmayan döngü, sınırlı özyineleme, eski C
   döngüsü, dosya başına dinamik ofset/kırpma/`airlock_nat`/nöbetçi/çıplak int sayısı, ham yüz
   içe alanlar) adıyla bir tabloda durur; kod o sayının üstüne çıkamaz.
2. **Mekanizma:** `ats_purity.py`: sayı > donmuş değer → hata (`ATS011`, `ATS015`–`ATS022`).
   `ats_modules.py` `M005`: artık içe alınmayan tablo satırı da **hatadır** (tablo düşürülmek
   zorunda). `c_bindings.py`: artık makroya bağlamayan `[[c_macro_bindings]]` satırı hatadır.
   Tabloların büyütülmesi: paranoyak `PX34` (toml satırı), `PX39` (HEAD'e göre dosya başına
   artış), `PX42` (denetim aracı/hook/CMake değişikliği) — **yalnız uyarı**;
   `ANTHRACITE_PARANOID_STRICT=1` ile engelleyici olur.
3. **Nasıl:** Kod taşınınca `--freeze KEY` / `--freeze-offsets` / `--freeze-ingress` ile tablo
   yeniden üretilip küçültülür. Anthracite'te `[dynamic_buf_offsets]`,
   `[runtime_index_checks]`, ATS017–ATS022 tabloları, `[payload_datatypes]` ve
   `[raw_face_importers]` boştur.
4. **Yasak:** Tabloya satır eklemek ya da sayı yükseltmek (gerekçe ve tasarım kararı ister).
5. **Sınır:** `ats_purity.toml` sayısının *yükseltilmesini* hiçbir engelleyici kapı reddetmez;
   "yalnız küçülür" bu dosya için inceleme + paranoyak uyarısıyla korunur. Ayrıca tabloda
   gerçek sayıdan büyük kalan satır `ats_purity` için hata değildir (yalnız M005 ve
   `c_macro_bindings` bayat satırı reddeder).

### G29. Paranoyak denetçi: kanıtın kapsamadığı her yer listelenir

1. **Ne:** Kapının izin verdiği yerler de dahil, ispatın kapsamadığı her satır görünür kalır.
2. **Mekanizma:** `tools/lint/ats_paranoid.py`: kapının bütün kurallarını boş istisna ve sıfır
   ratchet ile koşar (`PX00`) ve satır bazlı `PX01`–`PX45` kurallarını ekler (kırpma, çalışma
   zamanı daraltması, atılan sonuç, sessiz varsayılan, taşma, sıfıra bölme, ham işaretçi,
   kapanış, global durum, atlanan test, denetim aracı değişikliği ...). Etiketler:
   `{izinli}`, `{gerekçeli}`, `{sınır}`, `{listede}`, `{test}`, `{adlı-tür}`, `{taşınacak}`.
3. **Nasıl:** `ats_paranoid.py --all`, `--min YÜKSEK`, `--explain PX14`.
4. **Yasak:** Denetçinin kendi dosyasını gevşetmek (`PX42`).
5. **Sınır:** **Engelleyici değildir** (pre-commit'te `|| true`); yanlış alarm beklenir.
   Bir garanti değil, bir denetim listesidir.

### G30. Çift aşamalı derleme ve C uyarı bayrakları

1. **Ne:** Hiçbir ATS birimi tip denetiminden geçmeden C'ye çevrilmez; üretilen C sıkı uyarı
   kümesiyle derlenir.
2. **Mekanizma:** `cmake/ATSCompile.cmake`: önce `patsopt -tc ... -d kaynak`, sonra
   `patsopt -o çıktı -d kaynak`. `CMAKE_C_FLAGS`: `-Wall -Wextra -Wshadow -pedantic`
   (clang, C99). Ayrı yapılandırmalar: `ANTHRACITE_SANITIZERS=ON` (ASan+UBSan,
   `-fno-sanitize-recover=all`), `ANTHRACITE_TSAN=ON` (`ctest -L tsan`), bazı sınır testleri
   `-fno-wrapv -fsanitize=undefined`.
3. **Nasıl:** Yeni hedef aynı `-tc` → üretim zincirini kullanır.
4. **Yasak:** `-tc` aşamasını atlamak.
5. **Sınır:** `-Werror` yok (uyarı derlemeyi durdurmaz); aynı bayrak kümesinde
   `-Wno-implicit-function-declaration` ve `-U_FORTIFY_SOURCE` de vardır (C tarafını gevşetir;
   bağlama imzaları G18 ile kısmen telafi edilir). Sanitizer ve TSan koşuları *sınanan
   girdiler* için sonuç verir, ispat değildir; kilitsiz protokollerin bellek sıralaması ATS2
   tipinde ifade edilemez.

---

## Zorlanmayan ama  ilke olarak yazılı olanlar

Bunlar belgelerde zorunlu yazılıdır ama hiçbir kapı makinece denetlemez; garanti değildir:
tek sorumluluk / SLAP / bayrak parametresi yasağı, ham string ve magic int yerine
`datatype`/`Toggle`, `if-else` derinliği ≤ 2, kutulu `Option` yasağı (G08 sınırı),
kurtarılabilir rette `anth_die_*` yasağı ve adlı `fallback=` logu (G14 sınırı), atomik dosya
yazımı (`.tmp` + `fsync` + `rename`), yapılandırılmış log biçimi, paralel çıktının sıralı
çıktıya eşitliği (yalnız sözleşme testleriyle), iş parçacıklarının paylaşılan yazılabilir
durumu olmaması.

---

## MinePaint: uyarlama, onaylı istisnalar ve kapılar

Bu bölüm yukarıdaki genel katalogla çeliştiği her noktada MinePaint için önceliklidir.

### Kapılar

`scripts/verify.sh` (nix-shell içinde) sırayla çalıştırır ve hepsi engelleyicidir:

| Kapı | Ne denetler | Garanti |
|---|---|---|
| `patsopt -tc` | her `.sats`/`.dats`, her `.hats` tek başına; `cprelude.h` için `clang -fsyntax-only` | G07, G09, G23, G30 |
| `scripts/check_rules.py` | R1–R19 (R17 yok) ve G01–G28 adlı kaynak-metni kuralları; "burada izinli" listeleri dosyanın içinde (`ASSUME_OWNERS`, `EXT_BOUNDARY`, `BIND_BOUNDARY`, `C_SOURCES`, `CAP_SITES`, `TEXT_C_ALLOWED`, `R16_LOOP_ALLOWED`, `BOUNDED_RECURSION`), donmuş sayılar `scripts/rules.toml`'da | aşağıdaki tablo |
| `scripts/check_modules.py` | M001–M007 modül sınırları, ham yüz içe alanlar, tek açılış, saf çekirdek (M007: `draw_engine`/`brushes`/`effect` → `gl`/`x11`/`window`/`canvas`/`ui`/`app` yüzü, etki yüzü ve `*_IO` adı yok); `--selftest` | G21, G22, G24 |
| `scripts/check_ast.py` | `patsopt --jsonize-2` AST'sinde aynı yasaklar; regex kapısının kaçırdığı (`gate=MISSED`) hatadır; tüm ağaç çağrı grafında metriksiz çevrim | G19, G11 |
| `scripts/check_c_bindings.py` | B001–B006: her `mac#`/`ext#` bağlamasının clang AST'siyle imza karşılaştırması | G18 |
| `scripts/negative_tests.sh` | `tests/negative/*.dats` derlenmemeli ve beklenen tanıyı vermeli; `tests/runtime/*.dats` beklenen çıkış kodu ve yapılandırılmış satırla bitmeli | G27 |
| `tests/alloc/run.sh` | ayırıcı testleri: dengeli tahsis 0 canlı blok, sızıntı raporu, tahsis hatası, çift serbest bırakma | G25 |
| `tests/engine/run.sh` | fırça motoru altın testi: yalnız `draw_engine` + `brushes` + `sys` birimleri, X11/GL kütüphanesiz kaydedici sürücü (`engine_trace.c`); dab izinin satır sayısı ve SHA-256'sı `golden.txt` ile aynı, fırça arenası bırakılınca 0 canlı blok | davranış testi, Bölüm 0 madde 4 |
| `scripts/check_tailcall.py` | T001: üretilen C ve elle yazılmış C'nin çağrı grafiğinde öz/karşılıklı özyineleme yok; T002: C'si üretilemeyen birim ihlaldir; `--selftest` | G12 |
| `scripts/check_paranoid.py` | engelleyici **değildir**: kanıtın kapsamadığı her satırı listeler (tek özet satırı). Kabul edilen tasarım kararları dar, gerekçeli `ACCEPTED` tablosundadır (`{listede}`); bayat satır hatadır (`--kabul-ozet`, engelleyici). Açık (`{acik}`) satır sayısı 0'dır | G29 |
| `scripts/xi2_tests.sh` | gerçek `xi2.dats`/`xi2_axis.dats`/`input.dats` + sahte libX11/libXi (`tests/x11/xi2_harness.c`): cihaz taraması, basınç normalizasyonu, maske sayımı, retler, `RAW_LIVE` tam bir kez serbest | davranış testi |
| kapı öz-sınamaları | `check_rules.py`, `check_ast.py`, `check_tailcall.py`, `check_paranoid.py` `--selftest`: her dedektör kendi fikstüründe ateş etmeli | G27 |
| CMake derlemesi | `cmake/ATSCompile.cmake`: her birim önce `patsopt -tc`, sonra C üretimi; clang `-Wall -Wextra -Wshadow -pedantic`; `sys/checked_int.cats` her birime eklenir; `ATS_MEMALLOC_USER` | G20, G25, G30 |
| `scripts/app_smoke.sh` | gerçek ikili başsız X altında (Xvfb + xdotool varsa; yoksa atlanır): oturum yazma/yükleme, bozuk oturum retleri, yazılamayan dizin, canlı blok sayısının girdiyle büyümemesi, ekransız açılış | davranış testi |
| `scripts/fault_tests.sh` | gerçek ikili + `LD_PRELOAD` hata enjeksiyonu (`tests/fault/fault_shim.c`): `fputs`/`fflush`/`fsync`/`fclose`/`rename`/`mkdir`/`unlink`/`fgets` hatalarında eski oturum dosyası bayt bayt korunur | davranış testi |

Yeni bir kural ihlalliyken eklenecekse `RULE_MODE`'da `"report"` ile başlar (`[rapor]` önekiyle
yazılır, çıkış kodunu etkilemez) ve ihlal 0'a inince `"block"` yapılır; `--strict` hepsini
engelleyici koşar.

### Onaylı istisnalar (kullanıcı kararı; genişletmek tasarım kararı ister)

- **Aksiyom yok (G02):** `praxi` hiçbir yerde yoktur. `CAP(kind,id)` soyuttur; tek modeli
  `src/sys/capability.dats`'tadır (`assume CAP = unit_v`; `cap_mint`/`cap_burn` `primplement` ile
  ispatlıdır, yani eski aksiyomların bir modeli vardır). Üretim ve yakma tipçe sahibe bağlıdır:
  `cap_mint(own: CAP_OWNER(a,k), auth: a)`. `CAP_AUTH_{LAYER,CANVAS,MAPPING,BRUSH,WINDOW,ENV}`
  yalnız sahip `.dats`'ta `= unit_p` olarak `assume` edilir. Sahip dışında kanıt üretmek ya da
  düşürmek `patsopt -tc` hatasıdır (`cap_mint_unauthorized`, `cap_burn_unauthorized`,
  `cap_forge_effect`, `cap_mint_wrong_kind`). R18 ikinci savunma hattıdır ve `CAP_AUTH_X` adının
  sahip dışına sızmasını da yasaklar. Güvenilen kısım: tek-sahip `assume` kuralı (G03, kapıyla
  zorlanır; ATS ikinci bir `assume`'u kendisi reddetmez) ve sahibin `*_claim` içindeki "yaşıyor +
  alınmamış" çalışma zamanı denetimi (tutamaçlar arenada `int` saklandığı için).
- **Yirmi beş `assume` (G03):** dokuz temsil: `MpApp`, `Display`, `GlCtx`, `Vis`
  (`window/window.dats`); `File`, `Buf`, `Text`, `TextRaw` (`sys/libc.dats`); `DevList`
  (`x11/xi2.dats`). `File`/`Buf`/`Text`/`TextRaw` `[l:agz] ptr l`'dir (boş olmama tipte);
  kalan değişmezler `libc.dats`'ta `assume` satırında yazılıdır: B1 (en az n bayt, serbest
  bırakılmamış), B2 (tam bir kez serbest bırakılır), T1 (`Text`: n-1. bayt 0). Bir model:
  `CAP` (`sys/capability.dats`). Altı yetki: `CAP_AUTH_*` (çalışma zamanı temsili yok). Dört
  tutamaç: `LayerId`, `CanvasId`, `MappingId`, `BrushId` (`= int(i)`, yalnız sahip `.dats`'ta).
  Beş durum sahibi: `LayerArena`, `CanvasArena`, `BrushArena`, `Xi2State`, `InputState`
  (`datavtype` kutusu, ham işaretçi değil). Ad bazında denetlenir, her ad tam bir kez.
- **Tek yakıt (G11):** `canvas/dab_driver.dats` `dab_loop` (`FUEL_DABS_PER_MOTION`); döngü
  kabuktadır, motor yalnız adımı verir (`minepaint_brush_motion_pending/step`). İndirgenemez:
  kalan dab miktarı her adımda RNG ve eşleme çıktılarından float olarak yeniden hesaplanır;
  her adımda azalan bir tamsayı nicelik yoktur ve float32'de döngü sabit noktaya oturabilir
  (ör. X=1e6'da adım yarım ulp'un altında kalır). Veriden türetilen her sınır ya meşru bir
  çizimi keser ya da yakıtın adını değiştirir; çıktının bit düzeyinde aynı kalması için sabit
  tavan kalır. Aşılırsa `{"event":"recursion_fuel","site":"dab_loop"}` ile durur. Bilinen sonuç:
  tek örnekte çok büyük sıçrama (ör. 4 ms'de ~3000 px, yoğun fırça) tavana ulaşıp uygulamayı
  durdurabilir.
- **Saf çekirdek / emirli kabuk (fırça):** fırça motoru (`src/draw_engine`) etki kanıtı tutmaz
  ve çizmez. Bir girdi örneği `minepaint_brush_stroke_kind` ile sınıflanır; yeniden başlatma
  `minepaint_brush_restart`, hareket `motion_begin` → `motion_pending` iken `motion_step`
  (`@(Dab, Motion)`) → `motion_finish` ile işlenir. `Dab` ve `Motion` düz kayıttır (dab başına
  tahsis yok). Dab'ı hedefe yalnız kabuk sürücüsü (`canvas/dab_driver.dats`, `!GL_IO` +
  `LayerArena`) basar; motor durumu çizim sonucundan bağımsızdır, bu yüzden ayrım bit düzeyinde
  davranışı korur (`tests/engine` altın izi ayrım öncesi izle aynıdır). Çizim hedefi (`MpTarget`,
  `canvas/surface_target.sats`) ve renk dönüşümü (`draw_engine/color.sats`) buna göre taşındı;
  M007 geri sızmayı engeller. "Saf" burada etkisiz demektir: motor kendi doğrusal arenasını
  yerinde günceller ve float sonuçların doğruluğu kanıtlı değil, altın izle sabitlenmiştir.
- **Tek sonsuz döngü (G11):** olay döngüsü, "tek izinli sonsuz dongu" işaretiyle (R5).
- **Derleme bayrakları (G30):** `-Wall -Wextra -Wshadow -pedantic`; `-Werror` kullanılmaz.
  Sanitizer'lar isteğe bağlıdır ve varsayılan kapalıdır: `MINEPAINT_UBSAN=ON` gerçek uygulamayla
  kullanılabilir; `MINEPAINT_SANITIZERS=ON` (ASan + UBSan) yalnız `tests/runtime` ve `tests/alloc`
  içindir (ASan GLX'te sıfır `fbconfig` döndürür). ATS2'nin ürettiği kapanış çağrıları yüzünden
  sanitizer derlemelerinde `-fno-sanitize=function` vardır.
- **Süreç ömürlü global tablo yoktur (G25):** arenalar (tuval, katman, vuruş kuyruğu, fırça, eğri,
  rng), XI2/girdi durumu ve arayüz durumu doğrusal sahiplidir ve normal kapanışta serbest
  bırakılır (`app/ui.dats`: `env_open`'dan sonra kurulur, `env_close`'un `mem_live` raporundan
  önce bırakılır). Sabit veri tabloları (id ters tabloları, ayar metaverisi, font, fırça adları)
  yığın dizisidir; fırça set tabloları yükleme başına kurulup aynı çağrıda bırakılır. Dosya
  düzeyinde `arrayref_*`/`ref<...>` `val`'i yazılmaz. Duman testi temiz çıkışta ve ekransız erken
  çıkışta tam 0 blok / 0 bayt iddia eder. Ölümcül çıkış (`exit 70`) rapor yazmaz.

### Sınır tipleri ve hava kilidi

- **Sahipli doğrusal tipler:** yukarıdaki dokuz tip `absvtype`'tır; `*_create`/`*_open`/`*_new`
  üretir, `*_destroy`/`*_close`/`*_free` tüketir, diğerleri `!` ile ödünç alır. `app_create` hata
  yollarında kaynak sızdırmak derleme hatasıdır. `Layer`/`Canvas`/`Brush`/`Mapping` C işaretçisi
  değil arena indeksidir; açık yüzde soyut tutamaç tipleridir (`LayerId(i)`, `CanvasId(i)`,
  `BrushId(i)`, `MappingId(i)`; `abst@ype X(i) = int`, C ABI'si `int`): başka türde tutamaç
  vermek, tamsayıdan tutamaç uydurmak ve tutamaç aritmetiği tip hatasıdır (`handle_*` negatif
  testleri). `CAP(kind, id)` kanıtıyla korunur (`LAYER_LIVE`, `MAP_LIVE`,
  `CANVAS_LIVE`, `BRUSH_LIVE`); farklı türdeki kanıtlar tipçe değiştirilemez.
- **Tamponlar:** `Buf(k, n)` tür ve kapasite indekslidir (`XEvBuf`, `SwaBuf`, `HintsBuf` = 256
  bayt, C99 derleme zamanı denetimiyle `sizeof` doğrulanır; `src/sys/buf.sats`). Kapasite alan her işlem
  kapasiteyi tampondan alır; `c <= n` kısıtını derleyici çözer. Ödünç "görünüm" tipleri
  (`MpText`, `MpXEvent`, `MpDisplay` …) ve `buf_ptr`/`text_of` yoktur (R13).
- **Metin tip-durumu:** `Text(n)` son baytın 0 olduğunu taşır; her C yazıcısı
  `!Text(n) >> TextRaw(n)` tipindedir ve geri dönüş yalnız `text_seal` iledir; `TextRaw`
  tüketiciye verilemez (R19, `src/sys/text_io.dats`). Tampon `string`'e dönüştürülmez.
  Biçimleyiciler `FmtLen = [r:int | r >= ~1] int(r)` döner (`>= kapasite` = kırpıldı, `~1` = hata).
- **XI2 ham olay verisi:** `MpRaw`, `RAW_LIVE` kanıtıyla korunur: `c_xi2_cookie_get_data`
  doğurur, `c_xi2_cookie_free_data` tüketir, okuyucular `!RAW_LIVE` ister.
- **Hava kilidi (`src/sys/airlock.sats`, `airlock.hats`, `arena.hats`):**
  - `airlock_int(x): [i:int] int(i)` hiçbir olgu iddia etmez; sınır ardından `if` ile kurulur.
  - `nat_try(i): @(bool, [n:nat] int(n))` ve `ix_try(i, n): @(bool, Ix(n))` saf ATS'tir,
    tahsis yapmaz; ret görünür `@(false, 0)`'dır ve çağıran `bool`'u denetler.
  - `airlock_nat` çalışma zamanı denetimidir: negatifte
    `{"level":"fatal","event":"airlock_nat","status":"failed","value":N}` yazıp `exit(70)`.
    `src/sys` dışında çağrısı yoktur (G13). Çalışma zamanı indeks kapıları
    (`airlock_below/span/word/cstr_at`) ATS tarafında kaldırıldı.
  - Ölümcül çıkış tiplidir: `anth_die_void/int/dbl`, `anth_die_box{a:vtype}`,
    `anth_die_flat<a>` (her `vt@ype`), `anth_die_drop<a>` (elde tutulan doğrusal değeri
    tüketir). C tarafı `MP_NORETURN`'dür; `$raise` kullanılmaz. Olaylar `DieEvent` ile adlanır.
- **Ret biçimi (G14):** kurtarılabilir ret `anth_die_*` ile durmaz; `LOG_IO` tutan en yakın
  kabukta tek satırlık JSON olarak loglanır:
  `{"level":…,"event":…,"status":"rejected","reason":…,"fallback":…}` (ör. oturum yükleme, XI2
  cihaz taraması, `XPending < 0`); `reason` ve `fallback` alanları zorunludur (G14c). Sessiz
  kırpma `(* clamp: neden *)` gerekçesi taşır (G14b). Olay başına tekrarlanan ya
  da log yetkisi olmayan sıcak yoldaki retler (GL dab yolu) tipli işlemsiz dönüştür.
- **Etki kanıtları (G21):** `GL_IO` (`gl/gl_io.sats`), `X_IO` (`x11/x_io.sats`), `FS_IO`
  (`sys/fs_io.sats`), `CLOCK_IO` (`sys/clock_io.sats`), `LOG_IO` (`sys/log_io.sats`); hepsi
  `CAP(kind, 0)`. `X_IO`'yu başarılı `display_open`, `GL_IO`'yu başarılı `glctx_create` doğurur;
  `FS/CLOCK/LOG` süreç boyunca vardır (`sys/effect_root.dats`). Zaman kenarda okunur ve `now`
  olarak aşağı verilir. Saf okuyucular kanıtsızdır.
- **C sınırı:** satır içi C (`%{`) `src/` içinde tümden yasaktır (R1); C yalnız `C_SOURCES`
  dosyalarındadır (`sys/cprelude.h`, `sys/checked_int.cats`, `x11/event.cats`,
  `x11/xi2_raw.cats`) ve algoritma taşımaz (R16). `gl*` yalnız `gl/gl_io.sats`, `glX*` yalnız
  `gl/glx.sats`, X11/dosya/zaman bildirimleri tek yerde (R9, R11); ham bellek yalnız
  `sys/libc.dats` (R10); ekran/bağlam yaşam döngüsü yalnız `window/window.dats` (R14).
- **Modüller (G24):** modül = `src/` altındaki dizin; açık yüz = o dizindeki `.sats`. Herkese
  açık `.hats`: `sys/airlock.hats`, `sys/arena.hats`, `draw_engine/minepaint_types.hats`.
  Ham dış dünya yüzlerini (`sys/fs_io`, `sys/clock_io`, `x11/x_io`, `x11/event`, `x11/raw_box`,
  `gl/glx`) yalnız sahibi ve kabuk (`main.dats`, `app`, `window`) içe alır (M005, tablo boş);
  `sys/effect_root.sats` yalnız kabuktan içe alınır ve `env_open` tam bir kez çağrılır (M006);
  testler sınadıkları modülü `// modul: <ad>` ile bildirir (M004).
- **Etki istekleri (G22):** arayüz çekirdeği dosya ve log etkisi yapmaz; ihtiyacını
  `src/effect/need.sats`'taki doğrusal `Need(k)` ile bildirir ve aynı türden `Answer(k)` alır
  (`nk_session_read`, `nk_session_write`, `nk_log`). Yorumlayıcı kabuktadır:
  `window/effects.dats` `perform{k}(fsio, logio | Need(k)): Answer(k)`. `src/ui` altında
  `FS_IO`/`LOG_IO` yoktur; ayrıştırma retleri veri (`SessionRejects`) olarak kabuğa döner.
  Yükleme sonucu tipli bir `SavePolicy` üretir: okuma hatasında (`read_failed`) hiçbir satır
  uygulanmaz ve çıkışta kayıt bastırılır; 4096 satır tavanında kesilen dosyada da kayıt
  bastırılır (okunmayan kısım silinmesin); satır bazlı retlerde kayıt serbesttir.
- **Ayırıcı (G25):** `ATS_MEMALLOC_USER`; tüm ATS tahsisleri ve `heap_new`/`heap_free`
  `src/sys/memalloc.c`'deki sayan ayırıcıdan geçer (canlı blok/bayt sayacı; tahsis hatası,
  çift serbest bırakma ve NULL serbest bırakma yapılandırılmış satırla durur). Sayaçlar
  `sys/mem_io.sats` ile okunur; `MINEPAINT_MEMCHECK=1` çıkışta `mem_live` satırını yazar
  (`=2` blok başına çağrı yerini de). X11/GL ve libc'nin kendi tahsisleri kapsam dışıdır.
- **Kapasite değişmezi:** `BRUSH_CAP * ayar_sayısı <= MAPPING_CAPACITY` ve `BRUSH_CAP <= RNG_CAP`
  derleme zamanı kısıtıdır (`draw_engine/brush.dats` `brush_arenas_fit`).
- **Bellek:** kutulu `Option`/`Some`/`None` (R7) ve yüklü `datatype` (G08) yasaktır (GC yok);
  düz demet `@(bool, x)`, düz kayıt, `Option_vt` ya da `datavtype` kullanılır.
- **Veri ve kod tabloları:** büyük sabit veri yığın dizisi ya da yükleme başına kurulan doğrusal `arrayptr` tablosudur,
  erişim `Ix(n)` iledir; sabit tabloya aralık dışı indeks tasarım ihlalidir (`anth_die_*`).
  Dışarıdan gelen tamsayılar `*_try(i): @(bool, T)` ile ayrıştırılır; `*_ix(T): Ix(n)` varyant
  başına bir kol olan kapsamlı `case+`'tir. Joker kol hiçbir yerde yoktur (R15, G05b).

### Garanti eşlemesi

| # | Garanti | MinePaint'te |
|---|---|---|
| G01 | `$UN`/`$UNSAFE` yok | Var: R1 + G01. |
| G02 | Aksiyom yok | Var: R1 `castfn`, R3 `praxi` her yerde yasak (`check_ast.py` `DCKpraxi`), G02 `castvwtp`/`$solver_assert`/`primplement`siz `prfun`. Aksiyom yok: `cap_mint`/`cap_burn` ispatlıdır ve sahip yetkisi ister. |
| G03 | `assume` sınırı | Var: G03 ad → sahip dosya (25 ad: 9 temsil, 1 model, 6 yetki, 4 tutamaç, 5 durum sahibi), R2 dosya başına sayı. |
| G04 | `g1ofg0`/`g0ofg1` yok | Var: G04 her yerde yasak; yükseltme `airlock_int` + `if`. |
| G05 | Kapsamlı eşleşme | Var: G05 (düz `case`, `val-`, `$showtype`), R6 `case-`, R15 + G05b joker kollar. |
| G06 | Kaçış yapıları yok | Var: G06; `$extval`/`$extype` yalnız `EXT_BOUNDARY` (G06b). |
| G07 | Doğrusal sahiplik | Var (tip sistemi) + negatif testler (`app_leak`, `buf_leak`, `file_leak`). |
| G08 | Kutulu nonlinear datatype yok | Var: G08 yüklü `datatype`, R7 kutulu `Option`. |
| G09 | Sınır kanıtlı indeksleme | Var: `Ix(n)` + `arrayref`, `Buf(k, n)`; negatif testler (`ix_out_of_range`, `buf_capacity`, `text_capacity`). `ix_try` saf ATS ayrıştırıcıdır. |
| G10 | Ham C bellek yalnız sahipte | Var: R10. |
| G11 | Sonlanma metriği | Var: R5 (öz çağrı), G11 (`and` grubu), `check_ast.py` G11x (ayrı bildirilmiş fonksiyonlar arası çevrim, tüm ağaç çağrı grafı). İstisnalar: `dab_loop` yakıtı, olay döngüsü. |
| G12 | Kuyruk özyineleme | Var: G12 kuyruk konumu kuralı (kaynak) + `check_tailcall.py` T001: üretilen C'nin (patsopt çıktısı, `src/**/*.c`, `*.cats`, `cprelude.h`) çağrı grafiğinde çevrim yok (clang JSON AST, SCC); T002: C'si üretilemeyen birim sessizce atlanmaz. `BOUNDED_RECURSION` tabloları boş. Sınır: işlev işaretçisi/kapanış üzerinden dolaylı çağrı grafikte kenar değildir. |
| G13 | Airlock durma semantiği | Var: `airlock_nat` ihlalde durur; `src/sys` dışında çağrı 0 (G13); çalışma zamanı testi `airlock_nat_abort`. |
| G14 | Bir kez ayrıştır + görünür ret | Var: `nat_try`/`ix_try`/`*_try`; G14a (`airlock_nat(imax(0,…))`), G14b (gerekçesiz kırpma), G14c (`rejected` logunda `reason`/`fallback`). Log satırının yazılması zorlanmaz; gerekçenin doğruluğu denetlenmez. |
| G15 | Aralık tipli dönüş | Var: G15 açık `.sats` yüzünde çıplak `: int` dönüş 0. Kaynak tutamaçları soyut düz tiplerdir (`CanvasId`, `BrushId`, `LayerId`, `MappingId`; temsil yalnız sahip dosyada). Modül içi aralık tipli tutamaçlar (`StrokeQ`, `RngH`, `TileIx`) soyut değildir; diğer parametrelerdeki çıplak `int` zorlanmaz. |
| G16 | C bağlamaları yalnız sınırda | Var: R1 (`%{` yok), G16 `BIND_BOUNDARY`, R9/R11/R14/R4. |
| G17 | C dosya listesi, döngüsüz sınır C | Var: G17 `C_SOURCES`, R16 (`for/while` yalnız `airlock_cstr_len`). |
| G18 | C bağlama imzaları | Var: `check_c_bindings.py` (B001–B006). Aynı genişlikte işaret farkı (GL `GLenum` ↔ `int`) yalnız nottur. |
| G19 | AST ikinci görüşü | Var: `check_ast.py` (G01–G06, G06b, ATS dışı `#include`, taranmayan dosya). Statik yapılar (`castvwtp`, `$solver_assert`, `$extype`) ve joker kollar AST'ye ulaşmaz; regex kapısında kalır. |
| G20 | İşaretli taşma denetimi | Var: `sys/checked_int.cats` (`_ATS_CCOMP_PRELUDE_USER_`); çalışma zamanı testleri `int_overflow_abort`, `int_div_zero_abort`. Float→int dönüşümü ve daraltma kapsam dışı. |
| G21 | Etki yetkisi | Var (farklı biçim): beş `*_IO` kanıtı, R9/R11/R14/R18; M005 ham yüz içe alanlar, M006 etki kökü ve tek açılış, M007 saf çekirdek (`draw_engine`/`brushes`/`effect` kabuk ya da etki yüzü içe almaz, `*_IO` adı geçmez). Kanıt yalnız sahip yetkisiyle (`CAP_AUTH_WINDOW`/`CAP_AUTH_ENV`) üretilir. |
| G22 | `Need(k)`/`Answer(k)` | Var (oturum için): `effect/need.sats` + `window/effects.dats`; negatif test `wrong_answer_kind`. Fırça motoru aynı kalıbı düz veriyle izler: `brush_view.sats` adım arayüzü (`StrokeKind`, `Motion`, `Dab`) kabuğa dab isteği döndürür, kabuk (`canvas/dab_driver.dats`) çizer; tahsis yok. Saat ve X olayları hâlâ kanıtla doğrudan okunur; `canvas` ve `ui` çizim kodunda hesap ile GL çağrısı hâlâ iç içedir. |
| G23 | Tip-durum makinesi | Var: `Text`↔`TextRaw` (R19), `RAW_LIVE`, `CAP(kind, id)`; negatif testler (`textraw_consumer`, `raw_after_free`, `cap_kind_mix`, `gl_no_proof`, `gl_without_cap`). |
| G24 | Modül sınırları | Var: `check_modules.py` M001–M006 (doğrudan `staload`; geçişli içe alma aranmaz). Modül durumu sahip modülün soyut doğrusal tipidir (`CanvasArena`, `BrushArena`, `LayerArena`, `Xi2State`, `InputState`). İstisna: çok dosyalı `ui` modülünün `UiState`'i `ui/ui.sats`'ta saydam doğrusal kayıttır; tek tüketicili modül içi arenalar (`MapArena`, `RngArena`, `StrokeArena`) yüzlerinde saydam kayıttır. |
| G25 | `ATS_MEMALLOC_USER` ayırıcı | Var: sayan ayırıcı `sys/memalloc.c`, `tests/alloc`. Süreç ömürlü tahsis yoktur: tüm durum doğrusal sahiplidir; duman testi temiz çıkışta ve ekransız erken çıkışta tam 0 blok / 0 bayt iddia eder, XI2 koşum takımı 0 blokla biter. Sayaç libc üstündedir; ölümcül çıkış (`exit 70`) rapor yazmaz. |
| G26 | Atılan sonuç gerekçesi | Var: G26 `val _ =` aynı ya da önceki satırda gerekçe ister (yorumun doğruluğu denetlenmez). |
| G27 | Negatif tip testleri | Var: 32 derleme-reddi + 15 çalışma zamanı testi (`tests/negative`, `tests/runtime`), 6 ayırıcı testi, AST ve kural fikstürleri (`--selftest`). |
| G28 | Muafiyetler yalnız küçülür | Var: bayat liste satırı hatadır (G28s), donmuş sayı aşımı hatadır (G28r, `rules.toml`, `--freeze`). Tablonun HEAD'e göre büyümesi (G28) yalnız `--strict` / `MINEPAINT_FREEZE_STRICT=1` ile engeller. |
| G29 | Paranoyak denetçi | Var: `check_paranoid.py` (PX00–PX49), engelleyici değil (`MINEPAINT_PARANOID_STRICT=1` ile engelleyici); `{acik}` = 0, kabuller `ACCEPTED` tablosunda. |
| G30 | Çift aşamalı derleme ve bayraklar | Var: CMake her birimi C üretiminden önce `-tc` ile denetler; isteğe bağlı `MINEPAINT_UBSAN` / `MINEPAINT_SANITIZERS`. `-Werror` yok; `.hats` yalnız `verify.sh`'te tek başına denetlenir. |

MinePaint'te olup Anthracite'te olmayan: R13 ödünç görünüm tipi yasağı, R19 `Text` NUL
tip-durumu, R14 yaşam döngüsü çağrı yeri kuralı, R18 kanıt üretim yeri kuralı.
