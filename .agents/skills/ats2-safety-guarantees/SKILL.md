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

Bu bölüm yukarıdaki genel katalogla çeliştiği her noktada MinePaint için önceliklidir. Özellikle:
ATS tarafında belirleyici durma (`anth_die_*`, `airlock_nat`, `$raise`) ve sonlanmayan fonksiyon
**yoktur** (Bölüm 0 madde 5 ve G13'ün "ihlalde durur" kipi burada uygulanmaz: her eski durma yolu
tipli ret ya da statik kanıttır); sabit veri tabloları dosya düzeyinde değil yığın dizisidir (madde 7).

### Kapılar

`scripts/verify.sh` (nix-shell içinde) sırayla çalıştırır ve hepsi engelleyicidir (paranoyak denetçi
hariç):

| Kapı | Ne denetler | Garanti |
|---|---|---|
| `patsopt -tc` | her `.sats`/`.dats`, her `.hats` tek başına | G07, G09, G23, G30 |
| elle yazılmış C `-Werror` | `cmake/hand_c_probe.c` (`cprelude.h` ve içe aldığı `x11/event.cats`, `x11/xi2_raw.cats`, `window/driver.cats`; `sys/checked_int.cats`) ve `sys/memalloc.c`: uygulama bayrakları + `-Werror -Wconversion -Wsign-conversion -Wfloat-conversion` | G30 |
| `scripts/check_rules.py` | R1–R19 (R12 ve R17 yok) ve G01–G28 adlı kaynak-metni kuralları, G03f (kayan literal tablosu; `flit_val` ↔ `flit_dval` metni), G03d (kayan bölme adları ve literal işlenenli `/` yalnız `sys/nzfloat.dats`), G26 (`val _ =` / `val _ad =` yasak, gerekçe yorumu kabul edilmez), G18f (`snprintf` biçim dizesi ↔ adaptör argüman türleri); "burada izinli" listeleri dosyanın içinde (`ASSUME_ALLOWED`, `ASSUME_OWNERS`, `EXT_BOUNDARY`, `BIND_BOUNDARY`, `C_SOURCES`, `CAP_SITES`, `TEXT_C_ALLOWED`, `R16_LOOP_ALLOWED`; `BOUNDED_RECURSION` boş), donmuş sayılar `scripts/rules.toml`'da | aşağıdaki tablo |
| `scripts/check_modules.py` | M001–M008: modül sınırları, ham yüz içe alanlar (M005, tablo boş), etki kökü ve tek açılış (M006), saf çekirdek modülleri (M007), kabuk modülü içinde saf/kabuk ayrımı (M008); `--selftest` | G21, G22, G24 |
| `scripts/check_ast.py` | `patsopt --jsonize-2` AST'sinde aynı yasaklar; regex kapısının kaçırdığı (`gate=MISSED`) hatadır; tüm ağaç çağrı grafında metriksiz çevrim (G11x); E01 etki annotasyonu; regex kurallarının AST ikizleri (R1, R3, R4, R7–R11, R13–R15, R18, G05b, G08, G13, G15, G16, G26, G31; `src/` kapsamı, `(_)`/demet/satır bölme regex'ten kaçmaz). AST'ye inmeyen "metin kuralları" `check_rules.py` üst açıklamasındaki kapsam tablosunda | G19, G11 |
| `scripts/check_c_bindings.py` | B001–B009: her `mac#`/`ext#` bağlamasının parametre sayısı, tip sınıfı ve genişliği clang AST'siyle; `$extval` tamsayı sabitlerinin değeri ATS tipine sığar (B007); etki eki "tüm etkiler"den az (`:<>`, `:<!wrt>`, açık küme) olan her bağlama `EFFECT_CLAIMS` tablosunda ATS adı + birebir ek + C sözleşme notuyla yer alır, bayat satır da ihlal (B009) | G18 |
| `scripts/check_tailcall.py` | T001: üretilen ve elle yazılmış C'nin çağrı grafiğinde öz/karşılıklı özyineleme yok; T002: C'si üretilemeyen birim ihlaldir; T003: `src/` altındaki hiçbir birimin C'sinde prelude işaretli tamsayı işlemi yok; T004: `sys/nzfloat.dats` dışındaki hiçbir birimin C'sinde kayan bölme (`atspre_g0float_div_*`, `mp_nzf_div_*`) yok; T005: her `ATSassume` simgesi tam bir birimde, o da `ASSUME_OWNERS` sahibi, sayı `ASSUME_OWNERS` boyu (bugün 9), `_ATS_CCOMP_ASSUME_CHECK_NONE_` tanımsız; T008: `main` kökünden yığın üst sınırı (birim başına `clang -fstack-usage`, CMake Debug ve Release bayrakları, LTO'suz; çağrı grafiğinde en ağır yol + dönüş adresleri + 128 B kırmızı bölge) `STACK_BOUND` ile sabit (Debug ≤ 78592, Release ≤ 49920 bayt; ölçülen 76160 / 48264, %10'dan fazla düşerse sınır bayat), `dynamic` çerçeve (alloca/VLA), dolaylı çağrı ve çevrim ihlal; T009: tahsis sitesi kümesi `ALLOC_SITES` ile tam eşit (17 adlı başlangıç kurucusu; tablo dışı site ve bayat satır ihlal); T010: `pthread_create`/`clone`/`fork`/`posix_spawn`/`system`... çağrısı yok, derleme düzeninde pthread/Threads/OpenMP bağlanmaz; T011: `signal`/`sigaction`/`sigprocmask`/`raise`/`kill`/`alarm`... çağrısı yok; `--selftest`, `--yigin-ozet` | G12, G20, G03 |
| `scripts/gate_mutation.py` | kapı mutasyon taraması: her kapının (`check_rules`, `check_modules`, `check_ast`, `check_c_bindings`, `check_tailcall`, `check_paranoid`, `check_counters`) HER kural kimliği için gerçek bir kaynağın geçici kopyasına ihlal ekler, kapının o kuralı o konumda raporladığını doğrular; kimlikler kapı kaynağından çıkarılır, vakasız kimlik (yeni kural) tarama hatasıdır; ~5–6 dk | G27, G28 |
| `scripts/check_counters.py` | modül başına sayaç tablosu (etki çağrısı, kanıtsız aritmetik, cast/airlock, olamaz dalı vekili, bool bayrak, yakıt); taban `scripts/counters.toml`; C001 büyüme, C002 bayat taban (`--freeze`), C003 tabanın HEAD'e göre büyümesi, C004 sayılamayan birim; `--selftest` | G28 |
| `scripts/negative_tests.sh` | `tests/negative/*.dats` (68) derlenmemeli ve beklenen tanıyı vermeli; `tests/runtime/*.dats` (13): 8'i bağlanmamalı (`int_*_unproved`, G20; `float_div_unproved`, T004), 5'i beklenen çıkış kodu ve satırla bitmeli; `tests/link_fixtures/*.dats` (2): ikinci `assume` derlenmemeli/bağlanmamalı (G03, `ATSassume` çift tanımı) | G27 |
| `tests/alloc/run.sh` | 6 ayırıcı testi: dengeli tahsis 0 canlı blok, sızıntı raporu, tahsis hatası, `calloc` taşması, çift / NULL serbest bırakma | G25 |
| `tests/engine/run.sh` | fırça motoru altın izi: yalnız `draw_engine` + `brushes` + `sys`, X11/GL'siz kaydedici sürücü (`engine_trace.c`); iz 409 513 satır, SHA-256 `golden.txt` ile aynı (ayrım öncesi izle bayt bayt); `aa_unbounded.c` (`DabUnbounded` spesifikasyonu); 0 canlı blok | davranış testi |
| `tests/canvas/run.sh` | gerçek canvas (saf dosyalar + GL kabuğu) + motor, kaydedici GL (`gl_record.c`, libGL yok); GL izi 2 796 277 satır, altın SHA-256 (ayrım öncesi ağaçla bayt bayt); `dab_limit.c` (`MAX_DABS_PER_MOTION` kesme spesifikasyonu); `dab_limit_report.c` + `limit_report.dats` (uçtan uca: tek dev hareket tavana ulaşır, kare raporu kabuğun saf yolundan — `frame_reject_kind_at`/`frame_reject_due`/`frame_reject_line` — `dab_limit` satırını tam bir kez yazar, sonraki kare boş); 0 canlı blok | davranış testi |
| `tests/ui/run.sh` | kenar çubuğu GL izi (tüm `ui` birimleri + kaydedici GL; 1 457 974 satır, ayrım öncesi ağaçla bayt bayt) ve GL'siz yerleşim testi (`layout_test.dats`: isabet ↔ çizim dikdörtgeni) | davranış testi |
| `tests/history/run.sh` | geri al / yinele defteri (`canvas/history_pure`): bağımsız C referans modeline karşı 200 bin işlemlik deterministik dizi + halka sarması (1000 kayıt), yineleme dalı kesme, yama havuzu tahliyesi (16384 yama), taşma, seri numarası taşması ve dab blok aralığı; ASan + UBSan + LSan | davranış testi |
| `tests/app/run.sh` | olay döngüsünün saf adımı: çözülmüş olay ve yanıt dizisi → plan izi `tests/app/golden.txt` ile aynı (aralık dışı X olayı dahil: `XevOutOfRange` → `canvas=idle`, `FollowRejectInput` ve `x_event` ret satırı); X/GL/canvas/yorumlayıcı bağlanmaz; 0 canlı blok | davranış testi |
| `scripts/xi2_tests.sh` | gerçek `xi2.dats`/`xi2_pure.dats`/`xi2_axis.dats`/`input.dats` + sahte libX11/libXi (`tests/x11/xi2_harness.c`): cihaz taraması, basınç normalizasyonu, maske sayımı, retler, `RAW_LIVE` tam bir kez serbest; `--san` ASan+UBSan | davranış testi |
| kapı öz-sınamaları | `check_rules.py`, `check_modules.py`, `check_ast.py`, `check_tailcall.py`, `check_paranoid.py`, `check_counters.py` `--selftest`; `check_paranoid.py --kabul-ozet` (bayat kabul satırı hatadır) | G27, G28 |
| `scripts/check_paranoid.py` | engelleyici **değildir**: kanıtın kapsamadığı her satırı listeler (tek özet satırı). `ACCEPTED` tablosu boştur; açık (`{acik}`) satır sayısı 0'dır | G29 |
| CMake derlemesi | `cmake/ATSCompile.cmake`: her birim önce `patsopt -tc`, sonra C üretimi; clang `-Wall -Wextra -Wshadow -pedantic`; `sys/checked_int.cats` her birime eklenir; `ATS_MEMALLOC_USER` | G20, G25, G30 |
| `scripts/app_smoke.sh` | gerçek ikili başsız X altında (Xvfb + xdotool varsa; yoksa atlanır), senaryolar (a)–(h): oturum yazma/yükleme, bozuk oturum retleri ve 4096 satır tavanı, yazılamayan dizin, temiz çıkışta 0 canlı blok, ekransız açılış, (g) `MINEPAINT_MEMCHECK=3` ile oturum yükleme öncesi / döngü başı / döngü sonu / oturum kaydı sonrası tahsis çağrısı sayısı eşit (başlangıç kurulumundan sonra tahsis yok), (h) xwd ile piksel denetimi: Ctrl+Z sonrası görüntü = vuruş öncesi, Ctrl+Shift+Z sonrası = vuruş sonrası (`xorg.xwd` yoksa yalnız (h) atlanır) | davranış testi |
| `scripts/fault_tests.sh` | gerçek ikili + `LD_PRELOAD` hata enjeksiyonu (`tests/fault/fault_shim.c`): `fputs`/`fflush`/`fsync`/`fclose`/`rename`/`mkdir`/`unlink`/`fgets` hatalarında eski oturum dosyası bayt bayt korunur | davranış testi |

Yeni bir kural ihlalliyken eklenecekse `RULE_MODE`'da `"report"` ile başlar (`[rapor]` önekiyle
yazılır, çıkış kodunu etkilemez) ve ihlal 0'a inince `"block"` yapılır; `--strict` hepsini
engelleyici koşar. Biçimlendirme: `tests/ast_fixtures` ve `tests/rule_fixtures/r18_cap_auth.dats`
bilerek biçimlendirilmez (kapıların girdisidir).

### Hedef işlemci tabanı (kullanıcı kararı, 2026-12-12)

- Taban **x86-64-v3** (yaklaşık 2013 ve sonrası: Intel Haswell, AMD Excavator/Zen): AVX2, FMA, BMI2 var sayılır.
  Daha eski işlemciler (2010 öncesi kesinlikle, 2010–2012 FMA'sız kuşak da) desteklenmez; geriye uyum için yedek
  yol, çalışma zamanı işlemci sorgusu ya da ikinci kod yolu yazılmaz.
- `-mfma` zorunlu derleme bayrağıdır: `fma` yerleşiği (`__builtin_fma`) her zaman tek `vfmadd` komutudur, libm'e
  ya da yazılım yedeğine düşmez. ATS'e taşınan libm fonksiyonlarının (Faz 6) bit bit aynılığı bu tabana dayanır.
- Plan ve yeni kod bu tabanı varsayar; tabanı genişletmek (eski işlemci desteği) kullanıcı kararıdır.

### Onaylı istisnalar (kullanıcı kararı; genişletmek tasarım kararı ister)

- **Aksiyom yok (G02):** `praxi`, genel kanıt üreticisi (`cap_mint`/`cap_burn`) ve yetki önermesi
  (`CAP_AUTH_*`, `CAP_OWNER`) yoktur; `sys/capability.dats` silindi. Etki kanıtları iki soyut
  view'dur (`sys/capability.sats`): `WIN_IO(k)` (sahibi `window/window.dats`; `X_IO = WIN_IO(0)`,
  `GL_IO = WIN_IO(1)`) ve `ENV_IO(k)` (sahibi `sys/effect_root.dats`; `LOG_IO = ENV_IO(0)`,
  `CLOCK_IO = ENV_IO(1)`, `FS_IO = ENV_IO(2)`). Temsil yalnız sahipte yerel bir dataview'dur
  (`EFF_X`/`EFF_GL`, `EFF_LOG`/`EFF_CLOCK`/`EFF_FS`); kanıtı yalnız açılış işlevleri
  (`display_open`, `glctx_create`, `env_open`) üretir, kapanışlar tüketir. Sahip dışında uydurmak,
  düşürmek ya da türleri karıştırmak `patsopt -tc` hatasıdır (`effect_forge_fs`, `effect_forge_gl`,
  `effect_drop_outside_owner`, `effect_kind_mix`, `effect_owner_wrong_view`, `x_io_with_fs_io`,
  `gl_without_cap`). R18 ikinci savunma hattıdır (`EFF_*` yalnız `CAP_SITES`'ta; eski adlar hiçbir
  yerde). "Her ad tek sahip" (G03) araç zincirince de zorlanır: patsopt her `assume X`'i C'de
  `ATSassume(<sats yolu>__X)` yazar, çalışma zamanı başlığı bunu ilklendirilmiş global tanıma açar; aynı tipin
  ikinci `assume`'u aynı birimde derleme (`redefinition`), aynı ikiliye bağlanan başka birimde bağlama
  (`multiple definition`) hatasıdır (`tests/link_fixtures/assume_*.dats`, T005).
- **Dokuz `assume` (G03, ad → tek sahip dosya, her ad tam bir kez; Faz 5 tablosu, 2026-12-12):** temsil
  `assume`'u kalmadı (eski `Display`, `GlCtx`, `Vis`, `DevList`, `FileP` adres indeksli C tutamaçları; `Text`/`TextRaw`
  saydam). Her satırın değişmezi ve gerekçesi kaynakta `assume`'un üstünde ayrıntılı yazılıdır; tablo özetidir.

  | `assume` | Sahip | Değişmez | Neden indirgenemez | Koruyan makine denetimi |
  |---|---|---|---|---|
  | `NzF(s) = float` | `sys/nzfloat.dats` | s ≥ 0: x ≠ ±0; s ≥ 1: ayrıca ¬(x ≤ 0); s ≥ 2: ayrıca ¬(x < 1); s = −1/−2 aralık sınıfları (NaN her sınıfta olabilir) | ATS statikleri float değeri bilmez; olgu yalnız soyut tipin tek sahibinde kurulabilir | CBMC P1 (`tests/proofs` `nzf.*`: kurucu son koşulları), G03f (`FLit` metin ↔ indeks), T004 (kayan bölme yalnız sahipte), negatif `float_*`, `link_fixtures/assume_dup_nzf.dats` |
  | `ENV_IO(k)` | `sys/effect_root.dats` | LOG/CLOCK/FS kanıtları süreç başına bir kez `env_open`'da üretilir, `env_close`'da tüketilir | Ortamı "açan" bir C çağrısı yok; kanıtı döndüren bağlama uydurulmuş olurdu. Gizli temsil yalnız abstype + assume ile | `effect_forge_fs`, `effect_kind_mix`, `effect_owner_wrong_view`, `effect_drop_outside_owner`, R18, G32 (yeniden bildirimle kanıt uydurma), T005 |
  | `WIN_IO(k)` | `window/window.dats` | X_IO var ⇔ ekran açık; GL_IO var ⇔ GL bağlamı geçerli | Kaldırılabilirdi (XOpenDisplay/glXCreateContext kanıt döndürür), ama güven tipten bağlama satırlarına taşınırdı: kullanıcı kararıyla kalır (2026-12-12) | `effect_forge_gl`, `gl_without_cap`, `x_io_with_fs_io`, `effect_drop_outside_owner`, R18, G32, T005 |
  | `CanvasId(c) = int(c)` | `canvas/canvas.dats` | değer c'dir; yalnız `canvas_create` üretir | Geçerlilik indekste; korunan şey köken. Saydam tip (int, kayıt sarmalayıcı, fantom indeks) tamsayıdan uydurmayı, tür karıştırmayı ve tutamaç aritmetiğini kabul eder (denendi) | `handle_int_forge`, `handle_canvas_as_brush`, `handle_canvas_beyond_count`, `handle_layer_forge`, `handle_layer_as_brush`, T005 |
  | `BrushId(b) = int(b)` | `draw_engine/brush.dats` | değer b'dir; yalnız `minepaint_brush_new` ve `brush_first` üretir | aynı (köken) | `handle_brush_as_canvas`, `handle_brush_beyond_count`, `handle_int_forge`, T005 |
  | `CanvasArena(n, nb)` | `canvas/canvas.dats` | c < n ⇒ kayıt `canvas_create` ile kurulmuş; katman yuvası c bu canvas'ın; `g_brushes` kayıtlardaki tutamaçların arenası | Alanların hepsi dışarıda üretilebilir; saydam kurucu keyfi n ile kutu uydurmaya izin verirdi | `arena_count_forge`, `arena_leak`, `arena_use_after_free`, T005 |
  | `BrushArena(n)` | `draw_engine/brush.dats` | b < n ⇒ yuva `brush_create` ile kurulmuş; eğri/rng arenaları bu fırçaların | aynı (sayaç ve diziler uydurulabilir) | `arena_count_forge`, `arena_leak`, `arena_use_after_free`, T005 |
  | `LayerArena` | `canvas/layer.dats` | tile karması `g_tx/g_ty` ile tutarlı; doku/FBO adları geçerli GL bağlamında | Yalnız "CanvasArena içinde mühürlü" savı + lint ile kalkardı (tip garantisinden lint'e düşüş): kullanıcı kararıyla kalır | T005; dolaylı: `CanvasArena` negatif testleri |
  | `Xi2State` | `x11/xi2.dats` | opcode/devs/rejs X sunucusu sorgularının sonucu; yalnız xi2.dats yazar | Kabı `MpApp` saydam; kutuyu saydam yapmak sahte Xi2Box'ı mümkün kılar, `MpApp`'i soyut yapmak bir assume ekleyip birini kaldırır (net sıfır) | T005; G25 (süreç ömürlü global yok) |

  Hedef: eski plan "≤ 5" diyordu; Faz 5 incelemesi (2026-12-12) sahtecilik koruması tipte kaldıkça tabanın 9 olduğunu
  gösterdi. Hedef "her `assume` değişmez + makine denetimiyle bu tabloda" olarak düzeltildi (kullanıcı kararı). Tek
  sahiplik: Python kapıları (G03, R2, `check_ast.py` G03) + araç zinciri (`ATSassume` çift tanımı derleme/bağlama hatası;
  T005 simge ↔ sahip eşlemesi). `MpApp`, `InputState`, `UiState` ve modül içi arenalar (`MapArena`, `RngArena`)
  saydamdır (`assume` yok).
- **Sonsuz döngü ve yakıt yok (G11):** ATS'te sonlanmayan fonksiyon yoktur; R5'in ve G11'in
  istisnası yoktur. Fırça kabuğu `canvas/dab_driver.dats` `dab_loop` toplamdır: ölçü kalan dab
  bütçesidir, `MAX_DABS_PER_MOTION` = 65536 (`canvas/dab_driver.sats`) bir **spesifikasyondur**:
  bütçe biterken hâlâ dab bekleniyorsa hareket kesilir (`motion_finish` + fırça yeniden
  başlatmaya işaretlenir), `LimitHit` veri olarak döner, canvas arenada biriktirir, kabuk kare
  sonunda `cv_take_rejects` ile okuyup (bayrak sıfırlanır) kare başına en çok bir satır loglar:
  `{"level":"warn","event":"dab_limit","status":"rejected","reason":"max_dabs_per_motion","fallback":"truncate_motion"}`
  (metin `window/step_pure.dats`'ta). Olay döngüsünün bir karesi `app_step` (C adı
  `minepaint_app_step`, `window/events.dats`) toplamdır; olay boşaltma kare başındaki `XPending`
  ile sınırlıdır ve en çok `MAX_EVENTS_PER_FRAME` = 4096 olay işlenir (kalan X kuyruğunda kalır).
  Kareleri tekrarlayan **tek** sınırsız döngü güvenilen C sürücüsüdür: `window/driver.cats`
  `mp_app_drive` = `while (minepaint_app_step(w)) {}` (R16_LOOP_ALLOWED). Sürücü dünya kutusunu
  (`World(n, nb)`) yalnız ödünç alır.
- **Saf çekirdek / ince kabuk (Bölüm 0 madde 4):**
  - saf modüller (M007): `src/draw_engine`, `src/brushes`, `src/effect`: kabuk/etki yüzü içe
    almaz, `*_IO` adı geçmez;
  - kabuk modüllerinde saf dosyalar (M008): `canvas/*_pure.{sats,dats}` (`view_pure`,
    `tile_pure`, `dab_pure`, `stroke_pure`, `history_pure`), `ui`'nin `render_gl.dats` ve `ui.sats` dışındaki
    tüm dosyaları (`layout`, `scene`, `font`, `widgets`, `sidebar_state`, `state`, `palette`,
    `session`, `slider_id`), `window/step_pure.*`, `x11/xi2_pure.*`: etki yüzü, başka kabuk
    dosyası ve `*_IO` adı yok;
  - kabuk dosyaları: canvas GL kabuğu (`canvas.dats`, `layer.dats`, `gl_surface.dats`,
    `stroke_queue.dats`, `dab_driver.dats`), `ui/render_gl.dats` (tek GL yorumlayıcısı; sahne düz
    `DrawCmd` akışını `scene$emit<v>` şablonuyla verir, yorumlayıcı `scene$emit<GL_IO>`),
    `window/events.dats` (olay döngüsü yorumlayıcısı), `window/effects.dats`, `window/window.dats`,
    `x11/xi2.dats`, `x11/xi2_axis.dats`. Bunlarda bir etki kanıtı (`*_IO`; canvas/ui'de `GL_IO`)
    tutan fonksiyonun gövdesinde aritmetik işleç ve matematik yardımcısı yoktur; tek izin kendi
    özyinelemeli çağrısında `ad ± 1` metrik adımıdır (M008b). Hesap ve karar saf dosyadadır;
    saf adım düz planlar döndürür (`DrainPlan`, `EventPlan`, `FramePlan`, `CanvasCmd`, `QuitSave` …).
  - Fırça motoru adım API'si (`draw_engine/brush_view.sats`): `minepaint_brush_stroke_kind` →
    `restart` ya da `motion_begin` → `motion_pending` iken `motion_step` (`@(Dab, Motion)`) →
    `motion_finish`. `Dab` ve `Motion` düz kayıttır (dab başına tahsis yok). `Dab.extent`:
    `DabFinite` ya da `DabUnbounded` (eski +inf yarıçaplı anti-alias durumu; motor bölme yapmaz,
    canvas reddeder, hiçbir şey çizilmez, ret verisi üretilmez).
  - "Saf" burada etkisiz demektir: motor kendi doğrusal arenasını, saf adım `UiState`'i ve canvas
    arenasının kanıtsız alanlarını yerinde günceller. Float sonuçların doğruluğu kanıtlı değil, altın
    izlerle sabitlenmiştir.
- **Derleme bayrakları (G30):** üretilen C `-Wall -Wextra -Wshadow -pedantic` ile derlenir,
  `-Werror` **almaz** (patsopt çıktısı `-Wunused-label`, `-Wunused-parameter` … uyarıları verir).
  Elle yazılmış C `-Werror -Wconversion -Wsign-conversion -Wfloat-conversion` ile derlenir
  (yukarıdaki tablo). Sanitizer'lar isteğe bağlıdır ve varsayılan kapalıdır: `MINEPAINT_UBSAN=ON`
  gerçek uygulamayla, `MINEPAINT_SANITIZERS=ON` (ASan + UBSan) yalnız GL'siz testlerle (ASan GLX'te
  sıfır `fbconfig` döndürür); `-fno-sanitize=function` (ATS2 kapanış çağrıları).
- **Süreç ömürlü global tablo yok, başlangıçtan sonra tahsis yok (G25):** her durum `World(n, nb)`
  kutusuna ya da kabuktaki doğrusal sahiplere bağlıdır ve normal kapanışta serbest bırakılır; duman testi
  temiz çıkışta ve ekransız erken çıkışta tam 0 blok / 0 bayt iddia eder. Katalog yüklemesi ve sabit veri
  tabloları (id ters tabloları, ayar metaverisi, font, fırça adları) yığın dizisidir. Oturum G/Ç'si satır
  satırdır ve çağıranın sabit tamponlarını kullanır (`window/effects.sats` `SessionBufs`: tek 256 baytlık
  satır tamponu, iki 512 baytlık yol tamponu, 4096 girişlik satır retleri tamponu `RejectBuf`; başlangıçta
  bir kez ayrılır): satır, istek ya da yanıt başına kutu yoktur. `run_app` önce bütün başlangıç
  tahsislerini (olay/oturum tamponları, girdi durumu, dünya kutusu) yapar; `MINEPAINT_MEMCHECK=3` oturum
  yüklemesinden önce (`load_start`), döngü başında/sonunda (`loop_start`/`loop_end`) ve oturum kaydından sonra
  (`save_end`) tahsis çağrısı sayacını yazar, duman (g) dördünün eşitliğini iddia eder (ölçümdür, ispat
  değildir). Ölümcül çıkış (`exit 70`, yalnız ayırıcıda) rapor yazmaz.

### Sınır tipleri ve hava kilidi

- **Sahipli doğrusal tipler:** `FileP(l)` (`File`), `Buf`, `Text`, `TextRaw`, `Display`, `GlCtx`, `Vis`, `DevList`
  `absvtype`'tır; `*_create`/`*_open`/`*_new` üretir, `*_destroy`/`*_close`/`*_free` tüketir,
  diğerleri `!` ile ödünç alır. Hata yollarında kaynak sızdırmak derleme hatasıdır
  (`*_leak` negatif testleri).
- **Tutamaçlar ve arenalar statik sayılıdır:** `BrushArena(n)` = şimdiye dek oluşturulmuş n fırça
  (`n <= BRUSH_CAP` = 8), `CanvasArena(n, nb)` = n canvas ve nb fırçalı arena (`n <= CANVAS_CAP` =
  4). `minepaint_brush_new{n | n < BRUSH_CAP}` ve `canvas_create{n | n < CANVAS_CAP}` toplamdır:
  dolu arenada çağrı derlenmez, ret yolu ve "yaşıyor" çalışma zamanı denetimi yoktur. Geçerli
  tutamaç `BrushId(b)`, `b < n`; `CanvasId(c)`, `c < n`. Katman yuvası canvas indeksinin kendisidir
  (`LayerSlot = CanvasId(l)`, `LAYER_CAP >= CANVAS_CAP`); eğri yuvası `bv_slot(b, i)` tipte
  `[0, MAPPING_CAPACITY)` aralığındadır. Ayrı katman/eğri tutamacı, claim/stash ve `*_LIVE`
  kanıtı yoktur. Başka türde tutamaç vermek, tamsayıdan uydurmak, tutamaç aritmetiği ve sayının
  ötesinde tutamaç tip hatasıdır (`handle_*`, `arena_count_forge`, `brush_new_full_arena`,
  `canvas_create_pool_full`).
- **Tamponlar:** `Buf(k, n)` tür ve kapasite indekslidir (`XEvBuf`, `SwaBuf`, `HintsBuf` = 256
  bayt; `sizeof` `cprelude.h`'de negatif dizi boyu hilesiyle derleme zamanında doğrulanır;
  `src/sys/buf.sats`). Kapasite alan her işlem kapasiteyi tampondan alır; `c <= n` kısıtını
  derleyici çözer. Ödünç "görünüm" tipleri (`MpText`, `MpXEvent`, `MpDisplay` …) yoktur (R13).
- **Metin tip-durumu:** `Text(n)` son baytın 0 olduğunu taşır; her C yazıcısı
  `!Text(n) >> TextRaw(n)` tipindedir ve geri dönüş yalnız `text_seal` iledir; `TextRaw`
  tüketiciye verilemez (R19, `src/sys/text_io.dats`). Biçimleyiciler `FmtLen = [r:int | r >= ~1]
  int(r)` döner (`>= kapasite` = kırpıldı, `~1` = hata); biçim dizesi ↔ argüman türü G18f'tedir.
- **XI2 ham olay verisi:** `MpRaw`, `RAW_LIVE` kanıtıyla korunur: `c_xi2_cookie_get_data`
  doğurur, `c_xi2_cookie_free_data` tüketir, okuyucular `!RAW_LIVE` ister.
- **Hava kilidi (`src/sys/airlock.sats`, `arena.hats`, `bounded_int.hats`):**
  - `airlock_int(x): [i:int] int(i)` hiçbir olgu iddia etmez; sınır ardından `if` ile kurulur.
  - `nat_try`, `ix_try` (`arena.hats`), `screen_extent_try`, `screen_pos_try`, `wheel_step_try`
    (`bounded_int.hats`; tipler `sys/screen_px.sats`: `ScreenExtent`, `ScreenPos`, `WheelStep`),
    `xi2_card16_try`, `xi2_mask_len_try` (`x11/xi2_pure`) saf ATS'tir, tahsis yapmaz; ret görünür
    `@(false, 0)`'dır ve çağıran `bool`'u denetleyip reti veri olarak kabuğa döndürür.
  - Çalışma zamanı daraltması (`airlock_nat`) ve ölümcül çıkış (`anth_die_*`, `DieEvent`) ATS
    tarafında yoktur; `airlock_below`/`airlock_word` yalnız C okuyucularının iç korumasıdır, ATS
    bildirimi yoktur (G13: `src/sys` dışında çağrı 0).
- **Tamsayılar (G20, statik):** `src/` altındaki her birimin işaretli `int` aritmetiği
  `sys/bounded_int.{sats,hats}` üzerinden yapılır: `+ - * ~` sonucunun `[INT_MIN, INT_MAX]`
  içinde olduğunu, `/` ve `mod` bölünenin doğal, bölenin pozitif olduğunu çözücü her çağrı yerinde
  kanıtlar; gövdeler kanıtlı C ilkellerini (`sys/checked_int.cats` `mp_proved_*_int`) çağırır.
  `checked_int.cats` prelude'un `int`/`lint`/`llint` işlemlerini tanımsız `mp_unproved_int_op_*`
  simgelerine yönlendirir: kanıtsız işlem bağlama hatasıdır (`tests/runtime/int_*_unproved.dats`);
  T003 aynı şeyi kaynak yeriyle bildirir. Çalışma zamanı taşma denetimi ve `exit 70` yolu yoktur.
- **İşaretsiz tamsayılar ve daraltma (G20, statik; Faz 6):** işaretsiz `+ * succ` ve tek bit kaydırma yalnız
  `sys/bounded_uint.{sats,hats}` üzerinden (sonuç `[0, UINT_MAX]`/`[0, SIZE_MAX]` içinde, çözücü kanıtlar; sarma yok);
  `sub/pred/div/mod` prelude g1 imzasında kanıtlıdır. Daraltan her dönüşüm (`int→float`, `double→float`, `ulint/uint/
  size_t→int`, `lint→double`, `int→uchar`) yalnız `sys/narrow.{sats,hats}`, `sys/nzfloat` ve `sys/fmath` içindedir:
  aralığı tipte bilinen yer kesin dönüşüm (`int2float_exact` |i| ≤ 2^24 ...), bilinmeyen yer belgeli en-yakına
  yuvarlama (`*_round`), dış kaynaklı değer (X Time/Atom/buton, strnlen) çalışma zamanı `*_try` ile ret verisi.
  `check_tailcall.py` T003u/T007 üretilen C'de başka her yeri ihlal sayar; borç tablosu yoktur.
  Dış tamsayılar bir kez aralık tipine ayrıştırılır (yukarıda) ve aralık dışı değer tipli, görünür
  rettir.
- **Kayan sayılar (`src/sys/nzfloat.{sats,dats}`):** `NzF(s)` sınıfları: `s >= 0` sıfır değil,
  `PosF` (`s >= 1`, `> 0`), `s >= 2` (`>= 1`), `UnitF = NzF(~1)` (`[0, 1]`), `NnF = NzF(~2)`
  (`>= 0`); her sınıfta NaN olabilir. Kurucular kod tabanında zaten var olan koruma
  karşılaştırmasının aynısıdır (çıktı bit bit aynı kalır). Kayan bölme YALNIZ `sys/nzfloat.dats`'tadır:
  float `nzf_div(a, b: NzF(s))` (`s >= 0`; bölen `posf_lit(FLit)`, `posf_of_pos{n:pos | n <= 2^24}`
  — tipte pozitif tamsayının aynı `g0int2float` dönüşümü, kesin, `>= 1` — ya da diğer kurucular), double
  `dlit_div(a, FLit)` (pozitif literal; `flit_dval` metni `flit_val`'in `f` soneksizidir, G03f) ve
  `dbl_range_div` (XI2 basıncı: `range <= 0` → bölen 1.0, `range > 0` → `range`, ikisi de yanlış →
  `RangeNaN` kolu, bölen NaN, sonuç eskisiyle aynı bitler). Başka birimde kayan bölme bağlanmaz
  (`sys/checked_int.cats` `atspre_g0float_div_*` → tanımsız `mp_unproved_float_op_div_*`;
  `tests/runtime/float_div_unproved.dats`), T004 aynısını kaynak yeriyle bildirir, G03d metin ikizidir.
  `rng.dats`'taki sabit `(1.0 / 2^30) / 2^22` bölmesi kesin ondalık literale (2^-52) çevrildi. Literal tablosu
  `FLit(n, d)` statik indeksi literalin tam değeridir; metin ↔ değer ve binary32 sırası G03f'tedir.
  Float → int yalnız `float_trunc_try` (aralık reti) ve `float_trunc_sat` (doyurmalı) içindedir.
- **Ret biçimi (G14):** kurtarılabilir ret durmaz; ret veri olarak `LOG_IO` tutan kabuğa döner ve
  tek satırlık JSON olarak loglanır:
  `{"level":…,"event":…,"status":"rejected","reason":…,"fallback":…}` (ör. oturum yükleme, XI2
  cihaz taraması, `XPending < 0`, X olayı aralık dışı, `dab_limit`); `reason` ve `fallback`
  zorunludur (G14c). Sessiz kırpma `(* clamp: neden *)` gerekçesi taşır (G14b). Olay başına
  tekrarlanan retler kare başına bir kez raporlanır (`FrameRejects`).
- **Etki yanıtları (G22):** çekirdek dış dünyadan yalnız düz `Reply(k, a)` yanıtları alır
  (`effect/need.sats`; tahsissiz). Oturum: kabuk (`window/effects.dats`) satırı çağıranın tamponuna okur ve
  `ui/session.sats` `session_load_line(Reply(nk_session_line, int(i)), …)`'e verir (ret, ret tamponunun `n`.
  yerine; `n <= i < 4096` tipte), okumanın bitişini `session_load_finish(Reply(nk_session_read, LoadReply), …)`,
  kaydın sonucunu `session_save_done(Reply(nk_session_write, SaveReply))` ile bildirir. Olay döngüsü
  (`nk_pending`, `nk_xevent`, `nk_peek`, `nk_clock`): kabuk (`window/events.dats` `perform_*`) X olayını ve
  saati kendi kanıtıyla okur, sınırda bir kez `XInput`'a çözer ve saf adıma verir; yanlış türde yanıt tip
  hatasıdır (`wrong_answer_kind`, `wrong_line_reply_kind`, `wrong_reply_kind_*`). Yükleme sonucu tipli
  `SavePolicy` üretir: okuma hatasında ya da 4096 satır tavanında kayıt bastırılır. Okuma hatasında o ana dek
  uygulanmış satırlar `ui_session_defaults` ile geri alınır (tek kaynak: `ui_state_new` de onu çağırır) ve satır
  retleri loglanmaz; yazılan dosya baytları, stderr satırları ve sırası, atomik yazım ve 25 hata enjeksiyonu
  değişmedi.
- **C sınırı:** satır içi C (`%{`) `src/` içinde yasaktır (R1); C yalnız `C_SOURCES` dosyalarındadır
  (`sys/cprelude.h`, `sys/checked_int.cats`, `sys/memalloc.c`, `x11/event.cats`, `x11/xi2_raw.cats`,
  `window/driver.cats`); C'de döngü yalnız `airlock_cstr_len` ve `mp_app_drive`'dadır (R16). `gl*`
  yalnız `gl/gl_io.sats`, `glX*` yalnız `gl/glx.sats`, X11/dosya/zaman bildirimleri tek yerde (R9,
  R11); ham bellek yalnız `sys/libc.dats` (R10); ekran/bağlam yaşam döngüsü yalnız
  `window/window.dats` (R14).
- **Modüller (G24):** modül = `src/` altındaki dizin; açık yüz = o dizindeki `.sats`. Herkese açık
  `.hats`: `sys/airlock.hats`, `sys/arena.hats`, `sys/bounded_int.hats`,
  `draw_engine/minepaint_types.hats`. Ham dış dünya yüzlerini (`sys/fs_io`, `sys/clock_io`,
  `x11/x_io`, `x11/event`, `x11/raw_box`, `gl/glx`) yalnız sahibi ve kabuk (`main.dats`, `app`,
  `window`) içe alır (M005, tablo boş); `sys/effect_root.sats` yalnız kabuktan içe alınır ve
  `env_open` tam bir kez çağrılır (M006); testler sınadıkları modülü `// modul: <ad>` ile bildirir
  (M004).
- **Ayırıcı (G25):** `ATS_MEMALLOC_USER`; tüm ATS tahsisleri ve `heap_new`/`heap_free`
  `src/sys/memalloc.c`'deki sayan ayırıcıdan geçer (canlı blok/bayt ve tahsis çağrısı sayacı; tahsis
  hatası ve geçersiz serbest bırakma yapılandırılmış satır + `exit(70)`). `MINEPAINT_MEMCHECK=1`
  çıkışta `mem_live`, `=2` blok başına çağrı yeri, `=3` ayrıca `mem_allocs` işaretleri. X11/GL ve
  libc'nin kendi tahsisleri kapsam dışıdır.
- **Bellek ve tablolar:** kutulu `Option`/`Some`/`None` (R7) ve yüklü `datatype` (G08) yasaktır
  (GC yok); düz demet `@(bool, x)`, düz kayıt, `Option_vt` ya da `datavtype` kullanılır. Tablo
  erişimi `Ix(n)` iledir; `*_ix(T): Ix(n)` varyant başına bir kol olan kapsamlı `case+`'tir. Joker
  kol hiçbir yerde yoktur (R15, G05b).

### Garanti eşlemesi

| # | Garanti | MinePaint'te |
|---|---|---|
| G01 | `$UN`/`$UNSAFE` yok | Var: R1 + G01. |
| G02 | Aksiyom yok | Var: R1 `castfn`, R3 `praxi` ve `extern prfun` her yerde yasak (`check_ast.py` `DCKpraxi`), G02 `castvwtp`/`$solver_assert`/`primplement`siz `prfun`. Etki kanıtları sahipte yerel dataview'dur; aksiyom ve genel üretici yoktur. |
| G03 | `assume` sınırı | Var: G03 ad → sahip dosya (17 ad: 8 temsil, 2 etki kanıtı, 2 tutamaç, 4 durum sahibi, 1 kayan ön koşul), R2 dosya başına sayı; araç zinciri: ikinci `assume` derlenmez/bağlanmaz (`ATSassume` çift tanımı; `tests/link_fixtures`, T005). G03f `FLit` literal tablosu, G03d/T004 kayan bölme yalnız `sys/nzfloat.dats`. |
| G04 | `g1ofg0`/`g0ofg1` yok | Var: G04 her yerde yasak; yükseltme `airlock_int` + `if`. |
| G05 | Kapsamlı eşleşme | Var: G05 (düz `case`, `val-`, `$showtype`), R6 `case-`, R15 + G05b joker kollar. |
| G06 | Kaçış yapıları yok | Var: G06; `$extval`/`$extype` yalnız `EXT_BOUNDARY` (G06b). |
| G07 | Doğrusal sahiplik | Var (tip sistemi) + negatif testler (`app_leak`, `buf_leak`, `file_leak`, `arena_leak`, `display_leak`, `glctx_leak`, `devlist_leak`, `buf_double_free`, `arena_use_after_free`). |
| G08 | Kutulu nonlinear datatype yok | Var: G08 yüklü `datatype`, R7 kutulu `Option`. |
| G09 | Sınır kanıtlı indeksleme | Var: `Ix(n)` + `arrayptr`, `Buf(k, n)`, statik sayılı arenalar; negatif testler (`ix_out_of_range`, `buf_capacity`, `text_capacity`, `*_out_of_range`, `handle_*_beyond_count`). |
| G10 | Ham C bellek yalnız sahipte | Var: R10. |
| G11 | Sonlanma metriği | Var: R5 (öz çağrı), G11 (`and` grubu), `check_ast.py` G11/G11x (tüm ağaç çağrı grafı); negatif test `metric_not_decreasing`, `count_loop_unbounded`. İstisna yok: `dab_loop` bütçe ölçülü, kare tekrarı C sürücüsünde (güvenilen). |
| G12 | Kuyruk özyineleme | Var: G12 kuyruk konumu kuralı (kaynak) + `check_tailcall.py` T001 (üretilen ve elle yazılmış C'nin çağrı grafiğinde çevrim yok; clang JSON AST, SCC), T002. `BOUNDED_RECURSION` tabloları boş. Sınır: işlev işaretçisi/kapanış üzerinden dolaylı çağrı grafikte kenar değildir (`main`'den erişilen dolaylı çağrı bugün 0; T008 sıfır olmayanı ihlal sayar). Yığın üst sınırı T008: Debug 76160, Release (birim başına, ThinLTO'suz) 48264 bayt; `ulimit -s` varsayılanı 8 MiB'ın %1'inden az. En ağır yol fırça kataloğu yüklemesidir (`dieterle_apply` çerçevesi Debug 60832, Release 42640 bayt). Dış işlevlerin (Xlib, GL/Mesa, libc) yığını sayılmaz. |
| G13 | Airlock durma semantiği | Uyarlandı: ATS'te durma yok; `airlock_int` + `*_try` tipli ret; `airlock_below/span/word/cstr_at` çağrısı `src/sys` dışında 0 (G13); çalışma zamanı testi `airlock_try_reject`. |
| G14 | Bir kez ayrıştır + görünür ret | Var: `nat_try`/`ix_try`/`screen_*_try`/`xi2_*_try`/`float_trunc_try`; G14b (gerekçesiz kırpma), G14c (`rejected` logunda `reason`/`fallback`). Log satırının yazılması zorlanmaz; gerekçenin doğruluğu denetlenmez. |
| G15 | Aralık tipli dönüş | Var: G15 açık `.sats` yüzünde çıplak `: int` dönüş 0. Tutamaçlar soyut (`CanvasId`, `BrushId`); ekran tamsayıları aralık tipli (`ScreenExtent`, `ScreenPos`, `WheelStep`). Diğer parametrelerdeki çıplak `int` zorlanmaz (PX21 listeler). |
| G16 | C bağlamaları yalnız sınırda | Var: R1 (`%{` yok), G16 `BIND_BOUNDARY`, R9/R11/R14/R4. |
| G32 | ATS-gerçekli C adı tek bildirimli | Var: G32 `check_single_decl`: `implement` edilen bir C/ATS adının ikinci `ext#`/`mac#` bildirimi (bir .dats içindeki `extern fun` dahil) engellenir; yeniden bildirim imzayı değiştirip etki kanıtını yoktan üretirdi. Muafiyet tablosu yok; fikstür `tests/rule_fixtures/g32_redecl.dats`. |
| G17 | C dosya listesi, döngüsüz sınır C | Var: G17 `C_SOURCES` (6 dosya), R16 (`for/while` yalnız `airlock_cstr_len` ve `mp_app_drive`). |
| G18 | C bağlama imzaları | Var: `check_c_bindings.py` (B001–B009; B009 etki eki iddiaları tek tabloda, C tarafının sözleşmesi güvenilir not), G18f `snprintf` biçim ↔ argüman. Aynı genişlikte işaret farkı yalnız nottur; anlam (sahiplik, dizi uzunluğu, NULL) denetlenmez; `sscanf` biçimleri G18f dışındadır. |
| G19 | AST ikinci görüşü | Var: `check_ast.py` (G01–G06, G06b, G11, G11x, G19, E01 ve regex kurallarının AST ikizleri: R1, R3, R4, R7–R11, R13–R15, R18, G05b, G08, G13, G15, G16, G26, G31). Statik yapılar (`castvwtp`, `$solver_assert`, `$extype`) AST'ye ulaşmaz; regex kapısında kalır. Etki kümeleri AST'de yoktur (`--jsonize-2` boş yazar): E01 başlık metnini okur, asıl zorlayıcı tip denetleyicidir. Her kural kimliği `gate_mutation.py` ile mutasyonla sınanır. |
| G20 | İşaretli taşma | Var (statik): `sys/bounded_int` kanıtlı işlemler; kanıtsız prelude işlemi bağlanmaz (`sys/checked_int.cats`, 7 `int_*_unproved` bağlama-reddi testi); T003; negatif testler `bounded_add_unbounded`, `bounded_div_nonpositive`. Kayan bölme de yönlendirilir (yalnız `sys/nzfloat.dats` bağlanır; `float_div_unproved`, T004); işaretsiz aritmetik `sys/bounded_uint` ile kanıtlı (T003u), daraltan dönüşümler yalnız `sys/narrow`/`nzfloat`/`fmath` sahiplerinde (T007); kayan toplama/çıkarma/çarpma yönlendirilmez; float→int yalnız `float_trunc_*`. |
| G21 | Etki yetkisi | Var: iki soyut view (`WIN_IO`, `ENV_IO`) ve beş adı; R9/R11/R14/R18; M005 ham yüz içe alanlar, M006 etki kökü ve tek açılış, M007 saf modüller, M008 saf dosyalar ve ince kabuk. |
| G22 | `Need(k)`/`Answer(k)` | Uyarlandı (düz, tahsissiz): oturum satır satır `Reply(nk_session_line/read/write, …)` (`effect/need.sats`, `ui/session.sats`, `ui/ui.sats` ↔ `window/effects.dats`), olay döngüsü `Reply(k, a)` (`window/step_pure.sats` ↔ `window/events.dats`); kutulu `Need`/`Answer` yok. Fırça motoru adım API'si dab'ı veri olarak döndürür, kabuk (`canvas/dab_driver.dats`) çizer; ui sahnesi `DrawCmd` akışı, tek yorumlayıcı `ui/render_gl.dats`. Negatif testler `wrong_answer_kind`, `wrong_line_reply_kind`, `wrong_reply_kind_*`, `reject_buf_overrun`. |
| G23 | Tip-durum makinesi | Var: `Text`↔`TextRaw` (R19), `RAW_LIVE`, `WIN_IO(k)`/`ENV_IO(k)` tür indeksi, `BrushArena(n) >> BrushArena(n+1)`; negatif testler (`textraw_consumer`, `raw_after_free`, `text_after_free`, `effect_kind_mix`, `gl_no_proof`, `log_no_proof`, `gl_without_cap`). |
| G24 | Modül sınırları | Var: `check_modules.py` M001–M008 (doğrudan `staload`; geçişli içe alma aranmaz). Modül durumu sahip modülün soyut doğrusal tipidir (`CanvasArena`, `BrushArena`, `LayerArena`, `Xi2State`). İstisna: `UiState` (`ui/ui.sats`), `InputState` (`window/input.sats`), `MpApp` (`window/app_box.sats`) saydam doğrusal tiplerdir; tek tüketicili modül içi arenalar (`MapArena`, `RngArena`) yüzlerinde saydam kayıttır. |
| G25 | `ATS_MEMALLOC_USER` ayırıcı | Var: sayan ayırıcı `sys/memalloc.c`, `tests/alloc`. Süreç ömürlü tahsis yok; temiz ve ekransız erken çıkışta tam 0 blok / 0 bayt; başlangıç kurulumundan sonra (oturum yükleme, döngü, oturum kaydı) tahsis çağrısı 0 (duman (g), ölçüm). Sayaç libc üstündedir; ölümcül çıkış (`exit 70`) rapor yazmaz. |
| G26 | Atılan sonuç gerekçesi | Sıkılaştırıldı: `src/`'de `val _ =` / `val _ad =` hiç yoktur ve G26 onu gerekçeyle de reddeder. ATS sonuçları kapsamlı eşleşmeyle tüketilir (`Xi2RawOutcome`, `CloseFate`, `DirFate`, `TmpFate`, `SleepFate`) ya da yalnız test gözlemiyse ayrı test yüzüne ayrılır (`widgets_on_mouse_*_consumed`, `xi2_process_raw_event`); bilgi taşımayan C dönüşleri (`XStoreName`, `XFree`, `XFreeCursor`, `XNextEvent`, `XPeekEvent`, `gettimeofday`) sözleşme yorumlu `void` adaptörlerde tek C satırında atılır (`x11/event.cats`, `sys/cprelude.h`). |
| G27 | Negatif tip testleri | Var: 68 derleme-reddi (`tests/negative`), 13 çalışma zamanı testi (`tests/runtime`; 8 bağlama-reddi), 2 `assume` derleme/bağlama-reddi (`tests/link_fixtures`), 6 ayırıcı testi, AST/kural/kuyruk-çağrı fikstürleri (`--selftest`). |
| G28 | Muafiyetler yalnız küçülür | Var: bayat liste satırı hatadır (G28s), donmuş sayı aşımı hatadır (G28r, `rules.toml`, `--freeze`). Tablonun HEAD'e göre büyümesi (G28) yalnız `--strict` / `MINEPAINT_FREEZE_STRICT=1` ile engeller. |
| G29 | Paranoyak denetçi | Var: `check_paranoid.py` (PX00–PX49), engelleyici değil (`MINEPAINT_PARANOID_STRICT=1` ile engelleyici); `{acik}` = 0, `ACCEPTED` tablosu boş. |
| G30 | Çift aşamalı derleme ve bayraklar | Var: CMake her birimi C üretiminden önce `-tc` ile denetler; elle yazılmış C `-Werror` (+ dönüşüm uyarıları); üretilen C `-Werror` almaz; isteğe bağlı `MINEPAINT_UBSAN` / `MINEPAINT_SANITIZERS`. `.hats` yalnız `verify.sh`'te tek başına denetlenir. |

MinePaint'te olup Anthracite'te olmayan: R13 ödünç görünüm tipi yasağı, R19 `Text` NUL
tip-durumu, R14 yaşam döngüsü çağrı yeri kuralı, R18 kanıt kurucusu yeri kuralı, G03f kayan literal
tablosu, G03d/T004 kayan bölme sahibi, G18f biçim dizesi kuralı, M008 ince kabuk kuralı, T003 kanıtsız tamsayı
işlemi kuralı, T005 `assume` ↔ `ATSassume` eşlemesi.

### Paranoyak denetçinin gerekçeli satırları

`check_paranoid.py --ozet`: `{gerekceli}` = 19 (önce 46: 28 PX17 satırı — 14 `val _ =` ve 14 `seen` gerekçesi —
kalktı, `mp_nzf_div_*` bağlaması eklendi), `{ipucu}` = 11 (değişmedi, uzun fırça tablosu/kod tablosu işlevleri), `{acik}` = 0:

- PX30 `sys/bounded_int.hats` `mp_proved_add_int` (ve aile): kanıtlı int ilkelleri, koşul imzada.
- PX30 `sys/libc.dats` `c_mem_calloc`, `heap_new`, `c_mem_live_blocks`, `c_text_store_last`: ham bellek ve sayaç
  sınırının tek sahibi (R10).
- PX30 `sys/nzfloat.dats` `mp_nzf_div_float` (`_double` aynı blok): kayan bölmenin tek bağlaması (T004).
- PX30 `window/events.dats` `app_step`, `app_drive`: C sürücüsüyle karşılıklı dış kenar (`driver.cats`).
- PX30 `x11/xi2.dats` `c_xi2_free_devices`, `strcasestr`; `x11/xi2_axis.dats` `c_xi2_raw_mask_byte`,
  `xi2_axis_sample`: XI2 okuyucularının sahip dosyadaki bağlamaları.
- PX33 `sys/memalloc.c` iki sihirli sayı `size_t` dönüşümü ve `mp_mem_live_blocks` doyurmalı `int` dönüşümü.
- PX33 `x11/event.cats` `mp_xevent_type`, `mp_xevent_btn_button`: `void *` → `XEvent *` okuyucu dönüşümü.
- PX37 `sys/libc.dats` `mem_dump_blocks` (ayırıcının canlı listesi ham `ptr`), `x11/xi2.dats` `strcasestr` dönüşü
  (yalnız NULL karşılaştırması).

### Hâlâ güvenilen / tipçe kanıtlanmayan

Yukarıdaki garantiler aşağıdakilerin doğru olduğu varsayımıyla geçerlidir. Bunlar tipçe kanıtlanmaz; bir kısmı
yalnız kapı ya da testle sınanır. Liste indirgenemez olanlardır (ilkesel neden parantez içinde); indirgenebilir
olup yapılmamış madde yoktur.

- **Araç zinciri (ilkesel: denetleyicinin kendisi):** ATS2 tip denetleyicisi ve kısıt çözücüsü, `patsopt`'un C
  üretimi (kuyruk çağrısı → `goto`, `assume` → `ATSassume` global tanımı dahil), ATS prelude'u ve çalışma zamanı
  başlıkları (`pats_ccomp_basics.h` `ATSassume`), clang ve bağlayıcı.
- **IEEE-754 anlamı (ilkesel: ATS statikleri float değeri bilmez):** binary32/binary64, en yakına yuvarlama, alt
  normal sayılar açık; `-ffast-math`, FTZ, DAZ yok. `NzF` olguları (a)–(e), `posf_of_pos` (`n <= 2^24` kesin
  dönüşüm), `dlit_div` (pozitif ondalık literal pozitif double'a yuvarlanır) ve `dbl_range_div` (NaN bölen sıfır
  değildir) buna dayanır; derleme bayrakları bunu korur ama çalışma zamanı FPU kipi denetlenmez.
- **Dış dünya (ilkesel: tipin dışında):** işletim sistemi, X sunucusu, Xlib/XInput2, GL sürücüsü, libc, libm.
- **17 `assume` (ilkesel: soyut tipin ATS'teki tek gerçeklemesi `assume`'dur; değişmez yazarın sorumluluğunda):**
  - `Display`: `XOpenDisplay`'in NULL olmayan, henüz kapatılmamış `Display *`'ı;
  - `GlCtx`: aynı ekranda `glXCreateContext`'in NULL olmayan, yok edilmemiş bağlamı;
  - `Vis`: `glXChooseVisual`'ın döndürdüğü, henüz `XFree` edilmemiş `XVisualInfo *`;
  - `DevList`: `XIQueryDevice`'ın döndürdüğü, tam bir kez `XIFreeDeviceInfo` edilecek dizi;
  - `FileP(l)`: `fopen`'ın döndürdüğü adres; `l > null` ise henüz `fclose` edilmemiş `FILE *` (adres ve NULL
    ayrımı tipte);
  - `Buf(k, n)`: sayan ayırıcıdan en az n bayt, serbest bırakılmamış, tam bir kez serbest (B1, B2);
  - `Text(n)`: B1 + B2 + n-1. bayt 0 (T1);
  - `TextRaw(n)`: B1 + B2, T1 yok;
  - `WIN_IO(k)`: kanıt var ⇔ ekran açık (`k = 0`) / GL bağlamı geçerli (`k = 1`);
  - `ENV_IO(k)`: süreç başına tam bir kez `env_open`'da üretilir, `env_close`'da tüketilir;
  - `CanvasId(c)` / `BrushId(b)`: değer c / b'dir ve yalnız `canvas_create` / `minepaint_brush_new`
    (`brush_first` = 0) üretir;
  - `CanvasArena(n, nb)`: yuva `c < n` `canvas_create` ile kurulmuştur, katman yuvası c bu
    canvas'ındır, fırça arenası nb fırçalıdır;
  - `BrushArena(n)`: yuva `b < n`'nin durum/ayar/eğri/rng kayıtları kurulmuştur;
  - `LayerArena`: tile karma tablosu `g_tx`/`g_ty` ile tutarlıdır, `g_tex`/`g_fbo` o anki GL
    bağlamında geçerli adlardır;
  - `Xi2State`: opcode/aygıt yuvaları X sunucusunun tarama sonucuyla tutarlıdır;
  - `NzF(s)`: sınıf değişmezi (`!= ±0`, `> 0`, `>= 1`, `[0, 1]`, `>= 0`, her birinde NaN olabilir).

  Tek sahiplik artık araç zincirince de zorlanır (ikinci `assume` derleme/bağlama hatası; T005), ama bu yalnız aynı
  ikiliye bağlanan birimler içindir: bağlanmayan bir birimdeki (ör. yalnız `patsopt -tc` ile denetlenen) ikinci
  `assume` yalnız Python kapılarına (G03, R2, `check_ast.py`) takılır.
- **Elle yazılmış C (ilkesel: C sınırı ATS tipinde değildir):** `sys/memalloc.c` (sayaçlar, canlı liste, tahsis
  hatası ve geçersiz/çift serbest bırakmada yapılandırılmış satır + `exit(70)`), `sys/cprelude.h` (`airlock_*`,
  `mp_snprintf_*` adaptörleri, `mp_text_*`, uyku, `getenv`, `mp_gettimeofday`), `sys/checked_int.cats`
  (`mp_proved_*_int` ve `mp_nzf_div_*` gövdeleri koşul altında tanımlıdır; koşul ATS imzasında/sahibinde, C'de
  denetim yoktur), `x11/event.cats` (XEvent alan okuyucuları, `void` Xlib adaptörleri), `x11/xi2_raw.cats` (XI2
  okuyucuları), `window/driver.cats` (kare döngüsü).
- **C bağlama anlamı (ilkesel: C imzası sahiplik/uzunluk taşımaz):** G18 yalnız parametre sayısını, tip sınıfını ve
  genişliği denetler; sahiplik, NULL, dizi uzunluğu ve yan etki sözleşmesi denetlenmez. XI2 okuyucularındaki dizi
  uzunlukları X sunucusunun bildirdiği değerlere güvenir (`*_try` ile aralık tipine alınır ama doğruluğu sunucuya
  aittir). `sscanf` biçim dizeleri G18f dışındadır. `void` adaptörlerin dayandığı dönüş sözleşmeleri (Xlib
  `XStoreName`/`XFree`/`XFreeCursor`/`XPeekEvent` → 1, `XNextEvent` → 0; POSIX `gettimeofday` hata değeri ayırmaz)
  kaynak/standart okumasıdır, denetlenmez.
- **Dış veri ayrıştırma yerleri (ilkesel: dış veri çalışma zamanında gelir):** karşılaştırmalar ayrıştırıcı
  gövdesindedir: `nat_try`/`ix_try`, `screen_*_try`, `wheel_step_try`, `xi2_card16_try`, `xi2_mask_len_try`,
  `float_trunc_try`/`float_trunc_sat`, `XPending` sayısı, oturum satırları (`sscanf` + aralık denetimleri), X olayı
  çözümü (`XevOutOfRange`).
- **Float sonuçları (ilkesel: float değerleri ATS statiğinde yok):** motor, canvas ve ui float hesaplarının doğruluğu
  ve libmypaint'e denkliği kanıtlı değildir; yalnız altın izlerle (`tests/engine`, `tests/canvas`, `tests/ui` SHA-256)
  sabitlenir. Fırça tablolarındaki (`src/brushes`) float değerler veridir, doğrulanmaz.
- **Çalışma zamanı özellikleri (ilkesel: canlılık/derinlik/eşzamanlılık ATS2 tipinde ifade edilemez):** C sürücüsünün
  sonlanması ve canlılığı (kullanıcı çıkana kadar döner; yalnız duman testleriyle sınanır), tahsis başarısızlığı (`exit 70`).
  Yığın derinliği artık sınırlıdır ama sınırın kendisi güvenilen araç çıktısıdır (T008: clang `-fstack-usage` +
  ad tabanlı çağrı grafiği; dış kütüphane yığını, ThinLTO birimler arası satır içi açma ve süreç başlangıcı
  sayılmaz). Tek iş parçacığı ve sinyal yokluğu T010/T011 ile bizim çağrı grafiğimizde kanıtlıdır; Mesa'nın kendi
  iş parçacıkları iddia dışıdır.
  "Başlangıçtan sonra tahsis yok" ölçümdür (duman (g): `load_start` = `loop_start` = `loop_end` = `save_end`),
  kanıt değildir. Okuma hatasında satırların geri alınması (`ui_session_defaults`) yüklemenin taze `ui_state_new`
  durumunda yapıldığı varsayımına dayanır (`run_app` sırası; tipte değil).
- **Test kapsamının sınırı (ilkesel):** `XevOutOfRange` gerçek bir X sunucusundan gelemez (X protokolünde konum
  INT16, boyut CARD16: `ScreenPos`/`ScreenExtent` aralığına sığar); yol saf adım altın testiyle (`tests/app`) sınanır,
  sahte X koşum takımı (`tests/x11`) olay çözümünü (`window/events.dats`) bağlamaz. `dab_limit` arayüzden
  tetiklenemez; en üst sınanan katman gerçek canvas + kabuğun saf kare raporu yoludur (`tests/canvas`
  `dab_limit_report`); `window/events.dats` `report_frame_rejects`'in `log_error` çağrısı ve kare retlerinin `World`
  kutusundan okunması (X/GL kabuğu) yalnız duman testlerinde çalışır, satırı orada tetikleyen girdi yoktur.
- **Etki kümeleri AST'de yoktur:** `patsopt --jsonize-2` fonksiyon tipinin etki alanını boş yazar; `check_ast.py` E01
  annotasyonu başlık metninden okur ve yalnız "unutma" kapısıdır. Etkinin asıl zorlayıcısı tip denetleyicidir (`patsopt -tc`).
- **Kapılar sezgiseldir:** `check_rules.py` regex + sözcük çözümleyici (G03d dahil), `check_ast.py` patsopt AST'si,
  `check_c_bindings.py`/`check_tailcall.py` clang JSON AST'si ve üretilen C metni; kaçırdıkları olabilir. Testler
  sınanan girdiler için sonuç verir, ispat değildir. Üretilen C `-Werror` ile derlenmez.
