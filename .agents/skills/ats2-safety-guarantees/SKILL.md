---
name: ats2-safety-guarantees
description: MinePaint'in (ATS2 Postiats 0.4.2 / C; pencere X11 ya da Wayland, çizim GL ya da CPU) tek kural belgesi; mimari ilkeler, makinece zorlanan G01..G30 güvenlik garantileri (ne garanti edildiği, mekanizması, yazım kalıbı, yasaklar, sınırları) ve MinePaint'e özgü uyarlama, onaylı istisnalar ve kapılar (R1..R19, G*, M*, B*). ATS2 kodu yazarken, refactor ederken ya da gözden geçirirken kullanılır.
---

# Beceri: `ats2-safety-guarantees`

Bu belge MinePaint'in (ATS2/C çizim uygulaması; X11 ya da Wayland, GL ya da CPU) **tek** kural belgesidir; ATS2 kodu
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

## Zorlanmayan ama ilke olarak yazılı olanlar

Bunlar belgelerde zorunlu yazılıdır ama hiçbir kapı sıfıra zorlamaz; garanti değildir: tek sorumluluk / SLAP, ham
string ve magic int yerine `datatype`/`Toggle`, kutulu `Option` yasağı (G08 sınırı), kurtarılabilir rette durma
yasağı ve adlı `fallback=` logu (G14 sınırı). MinePaint'te bir kısmı **ölçülür ama sıfıra zorlanmaz**: `if-else`
derinliği ≤ 2 (paranoyak PX46, sayaç `if_derinligi`), bayrak parametresi (PX47, sayaç `bool_bayrak`); sayaçlar
yalnız iner (`check_counters.py`). MinePaint'te zorlanır hâle gelenler: yapılandırılmış log biçimi (her `"event"`
dizesi tam JSON şablonu, `check_log_inventory.py`; serbest metin log PX49), atomik dosya yazımı (`.tmp` + `fsync` +
`rename`; `fault_tests.sh` her hata dalını enjekte eder), tek iş parçacığı (T010; paralel çıktı ve paylaşılan durum
konusu düşer).

---

## MinePaint: uyarlama, onaylı istisnalar ve kapılar

Bu bölüm yukarıdaki genel katalogla çeliştiği her noktada MinePaint için önceliklidir. Özellikle:
`src/` tam ATS2'dir (elle yazılmış C yoktur, G17); ATS tarafında belirleyici durma (`anth_die_*`, `airlock_nat`,
`$raise`) yoktur ve sonlanmayan **tek** fonksiyon `window/events.dats` `app_drive`'dır (Bölüm 0 madde 5 ve G13'ün
"ihlalde durur" kipi burada uygulanmaz: her eski durma yolu tipli ret ya da statik kanıttır); sabit veri tabloları
dosya düzeyinde değil yığın dizisidir (madde 7).

### Kapılar

`scripts/verify.sh` (nix-shell içinde) önce araç sürümlerini yazar, sonra aşağıdakileri **bu sırayla** çalıştırır.
Hepsi engelleyicidir (paranoyak denetçi hariç); Python kapıları varsayılan `--strict` koşar (tablo ve sayaçların
HEAD'e göre büyümesi engeller; `VERIFY_ALLOW_GROWTH=1` görünür bir satırla eski rapor kipine döner).
`compile.sh` bunların yalnız ilkini, o da seçilen birleşim için koşar (`verify.sh --types`): kapıları ve testleri commit'ten
önce `.githooks/pre-commit` koşar (`git config core.hooksPath .githooks`); commit edilecek içeriği `.git/verify/src` kopyasında denetler.

| Kapı | Ne denetler | Garanti |
|---|---|---|
| `patsopt -tc` | her `.sats`, her `.dats`, her `.hats` tek başına | G07, G09, G11, G23 |
| `scripts/check_rules.py` | R1–R19 (R12 ve R17 yok) ve garanti adlı kaynak-metni kuralları: G01–G06b, G03 (`assume` adı → sahip), G03f (kayan literal tablosu), G03d (kayan bölme metin ikizi), G08, G11, G12, G13, G14b/c, G15, G16, G17 (`src/` altında `.c`/`.cats`/`.h` yok), G18f (`snprintf` biçimi), G26, G31 (`memcpy` tek sahipte), G32 (ATS-gerçekli C adı tek bildirimli), G35 (ham `glBlendFunc` yalnız `gfx_gl/gl_io.sats`, `gfx_gl/gl_store.dats`, `gfx_gl/gl_ui.dats`'ta; tuval karışımı tek `gl_blend(BlendEq)` yolundan), G28 (büyüme, bayat satır, ratchet); "burada izinli" listeleri dosyanın içinde (`ASSUME_OWNERS`, `EXT_BOUNDARY`, `BIND_BOUNDARY`, `CAP_SITES`, `TEXT_C_ALLOWED`, `NONTERM_ALLOWED` tek satır; `R16_LOOP_ALLOWED`, `BOUNDED_RECURSION` boş), donmuş sayılar `scripts/rules.toml`'da | aşağıdaki tablo |
| `scripts/check_modules.py` | M001–M009: modül sınırları, ham yüz içe alanlar (M005, tablo boş), etki kökü ve tek açılış (M006), saf çekirdek modülleri (M007), kabuk modülü içinde saf/kabuk ayrımı (M008, `src/sys` için M008s), kanıt tutan kabuk fonksiyonu yalnız yorumlar (M009) | G21, G22, G24 |
| `scripts/check_ast.py` | `patsopt --jsonize-2` AST'sinde aynı yasaklar; regex kapısının kaçırdığı (`gate=MISSED`) hatadır; tüm ağaç çağrı grafında metriksiz çevrim (G11x); E01 etki annotasyonu; regex kurallarının AST ikizleri (R1, R3, R4, R7–R11, R13–R15, R18, G05b, G08, G13, G15, G16, G26, G31). AST'ye inmeyen "metin kuralları" `check_rules.py` üst açıklamasındaki kapsam tablosunda | G19, G11 |
| `scripts/check_c_bindings.py` | B001–B010: her `mac#`/`ext#` bağlamasının parametre sayısı, tip sınıfı ve genişliği clang AST'siyle (B001–B006; derleyici yerleşikleri yalnız `C_BUILTINS`: `__builtin_fma`, `__builtin_sqrt`, `__builtin_sqrtf`); `$extval` sabitleri (B007; `sizeof(int) == 4` dahil); `$extype_struct` alanları C yapısıyla (B008); etki eki "tüm etkiler"den az olan her bağlama `EFFECT_CLAIMS`'te ATS adı + birebir ek + C sözleşmesiyle (B009); bilinen tekil güvenler `KNOWN_TRUST`'ta (B010; tablo dışı dosyada bağlama ve bayat satır ihlal) | G18 |
| `scripts/check_tailcall.py` | üretilen C üzerinde: T001 çağrı grafiğinde özyineleme yok, T002 C'si üretilemeyen birim ihlal; T003 prelude işaretli tamsayı işlemi yok (tek muafiyet: kaynağı `sys/bounded_int.hats` olan altı `atspre_g0int_*_int32` ve 64 bit `atspre_g0int_mul_llint`: `wide_mul`), T003u işaretsiz ikizi (`sys/bounded_uint.hats`); T004 kayan bölme yalnız `sys/nzfloat.dats`; T005 her `ATSassume` simgesi tam bir birimde ve `ASSUME_OWNERS` sahibinde, sayı tablo boyu (9), `_ATS_CCOMP_ASSUME_CHECK_NONE_` tanımsız; T006 `app_step`, `session_load`, `session_save` köklerinden tahsis eden çağrıya yol yok (tek istisna: `NOALLOC_ALLOWED`'daki dört adlı işlevin doğrudan `calloc` kenarı; `MEM_IO` ister, NULL sonucu tiptedir); T007 daraltan dönüşümler yalnız `NARROW_OWNERS`'ta; T008 `main` kökünden yığın üst sınırı `STACK_BOUND` (Debug ≤ 78592, Release ≤ 49920 bayt; ölçülen 76160 / 48264; %90 altı bayat; `dynamic` çerçeve, dolaylı çağrı, çevrim ihlal); T009 tahsis siteleri `ALLOC_SITES` ile tam eşit (32 adlı site; her arka uç yalnız kendi satırlarını kullanır); T010 iş parçacığı/süreç oluşturma yok; T011 sinyal yok; T012 kayan nokta ortamını değiştiren çağrı (`fesetround`, `fesetenv`, `_mm_setcsr` …) yok, derleme düzeninde değer değiştiren bayrak (`-ffast-math`, `-Ofast`, `-ffp-contract=fast|on` …) yok, `cmake/c_sysflags.txt` `-ffp-contract=off` ve `-fno-math-errno` içerir | G12, G20, G03, G25 |
| `scripts/check_posix.py` (+ `--selftest`, `--binary IKILI`) | yalnız POSIX: P001 libc/libm bağlaması izinli POSIX.1-2008 / ISO C tablosunda (`POSIX_API`) değil; P002 tabloda bayat satır; P003 özellik makrosu `_XOPEN_SOURCE=700` dışında (GNU/BSD makrosu yasak); P004 ikilinin tanımsız dış sembolü tablo dışında (glibc'ye özgü ya da yeniden adlandırılmış ad, ör. `__isoc23_sscanf`); P005 ISO C dışı işlev arka uç dizini (`src/os_*`, `src/win_*`, `src/surf_*`) dışında bağlanıyor (tek istisna `P005_EVERYWHERE`: `strnlen`). `gate_mutation.py` vakaları | kullanıcı kuralı (TB-09, TB-15) |
| `scripts/check_win32.py` (+ `--selftest`, `--binary EXE`) | Windows arka uçları: N001 bağlanan her Win32 işlevi belge notuyla `WIN32_API` tablosunda ya da belgelenmiş COM yöntemi; N002 bayat satır; N003 `.exe` yalnız sistem DLL'lerini ve tablodaki adları içe alır | G16 |
| `scripts/check_log_inventory.py` | kaynaktaki her yapılandırılmış log şablonu (120) `tests/log_inventory.txt`'te adlı bir testle eşli ve o test satırı üretip denetler (116); `ulasilamaz:` satırları gerekçeli (4: `xlib_copy/unexpected_return`, `session_save/format_overflow`, `wl_globals/output_buffer_full`, `wl_globals/registry_not_sent`) | G14 |
| `scripts/check_proof_coverage.py` (+ `--selftest`) | sınıflı float (`NzF`/`PosF`/`UnitF`/`NnF`) döndüren her kurucunun (`sys/nzfloat.sats`, `sys/fmath.sats`; bugün 23) sınıf koşumu İMZADAN ÜRETİLİR (`scripts/gen_class_harness.py`: `tests/proofs/gen_class_{nzfloat,fmath}.c`, `proofs.list`'in `# >>> uretildi` bloğunda `cls.<ad>` satırları; argüman sınıfları ve statik kısıtlar `MP_ASSUME_TYPE`, dönüş sınıfı `MP_CHECK(inv_*(r))`, demette `r.atslab__k`); elle yazılmış koşumlar yalnız ek özellik taşır. K001 `g_<ad>` satırı yok; K002 koşum gövdesi dönüş sınıfının değişmezini (ya da daha güçlüsünü) üreticiden bağımsız ayrıştırıcıyla iddia etmiyor; K003 `EXCEPTIONS` bayat satır (yalnız küçülür); K004 üretilmiş dosya bayat (yeniden üretimle bayt bayt aynı değil: `.sats` değişti ama üretilmedi ya da elle düzenlendi) ya da imza çevrilemedi; `gate_mutation.py` vakaları | K2 köprüsü |
| `scripts/check_counters.py` | modül başına yedi sayaç (etki çağrısı, kanıtsız aritmetik, cast/airlock, olamaz dalı vekili PX38, bool bayrak, yakıt, `if` derinliği PX46); taban `scripts/counters.toml`; C001 büyüme, C002 bayat taban (`--freeze`), C003 tabanın HEAD'e göre büyümesi, C004 sayılamayan birim | G28 |
| `scripts/check_settings.py` (+ `--selftest`) | Ayar/girdi destek tablosu (toplam): 65 ayarın her biri okunur/eksik/yok (eksik kodu ile), 18 girdinin her biri hesaplanır ya da açıkça nötr (`InputFrame`, `draw_engine/input_id.sats`; eksik alan tip hatası). S001 tablo toplam değil ya da eksik satır gerekçesiz, S002/S003 tablo ile motorun gerçekten okuduğu ayarlar çelişiyor (okunur satır okunmuyor / okunan ayar yok ya da eksik yazılmış), S004 katalog fırçası motorun okumadığı ayarı kuruyor (kabul edilmiş eksik değilse; bayat eksik satırı da), S005 kenar çubuğu sürgüsünün ayarı motorca okunmuyor (`SLIDER_ACCEPTED` dışında; bugün PİGMENT: gizli, `ui/slider_id.sats` SLIDER_ROWS), S006 `InputFrame` alanları ve girdi dizisi kurucu sırasında değil, S007 nötr girdi `INPUT_NEUTRAL_OK`/`INPUT_GAPS`'te tam bir kez değil; `gate_mutation.py` vakaları. Kabul edilmiş eksikler `tests/proofs/ASSUMPTIONS.md` | G35 |
| `scripts/negative_tests.sh` | `tests/negative/*.dats` (208) derlenmemeli ve beklenen tanıyı vermeli; `tests/runtime/*.dats` (4) beklenen çıkış kodu ve satırla bitmeli; `tests/link_fixtures/*.dats` (2) ikinci `assume` derlenmemeli/bağlanmamalı (`ATSassume` çift tanımı). Eski int/float bağlama-reddi testleri `tests/tailcall_fixtures` (T003/T004 öz-sınaması) oldu | G27 |
| `tests/alloc/run.sh` | 5 bellek testi, uygulamayla aynı bayraklar (ATS libc ayırıcısı) + ASan/LeakSanitizer: dengeli program temiz, sızıntı raporlanır, çift / geçersiz serbest bırakma ASan'da durur, taşan `calloc` araç zincirinin ayırıcısında durur | G25 |
| `tests/engine/run.sh` | fırça motoru altın izi: yalnız `draw_engine` + `brushes` + `sys`, X11/GL'siz kaydedici sürücü; SHA-256 `golden.txt` ile aynı; `aa_unbounded.c` (`DabUnbounded`); LeakSanitizer temiz; aynı üretilen C gcc -O0, gcc -O2, clang -O3 -march=native ile derlenince iz bayt bayt aynı (T012 iddiasının sınaması) | davranış testi |
| `tests/refdiff/run.sh` | aynı süreçte bizim motor ve gerçek libmypaint 1.6.1 (başka sürüm reddedilir); dab dizileri bit düzeyinde karşılaştırılır, üç kip (`ref`, `neu`, `ncr`); her exact olmayan bölüm `tests/refdiff/expected.txt`'te aynı durum, aynı ilk fark ve ulp sınırıyla, sebep koduyla (S, I, U, R, A, L, M, T, P, X) listelenmeli; bayat satır başarısız | davranış testi |
| `tests/canvas/run.sh` | gerçek canvas (saf dosyalar + GL kabuğu) + motor, kaydedici GL; GL izi altın SHA-256; `dab_limit.c` (`MAX_DABS_PER_MOTION` kesme spesifikasyonu); `dab_limit_report` (uçtan uca kare raporu yolu, `history_overflow` senaryosu dahil); LeakSanitizer temiz | davranış testi |
| `tests/gfx_cpu/run.sh` | CPU arka ucu: çekirdekler bağımsız çift duyarlıklı referansa karşı (kanal farkı < 1), geri al/yinele bit bit, birleştirici GL örneklemesine karşı, sahne; ASan + UBSan + LSan. Tam sayımlar: `deg_cos_sin` tüm derece float'ları, ağırlıklar, `edge_col`, kirli blok kenarları | davranış testi (tam sayım) |
| `tests/ui/run.sh` | kenar çubuğu GL izi (tüm `ui` birimleri + kaydedici GL) ve GL'siz yerleşim testi (isabet ↔ çizim dikdörtgeni) | davranış testi |
| `tests/app/run.sh` | olay döngüsünün saf adımı: çözülmüş olay ve yanıt dizisi → plan izi `tests/app/golden.txt` ile aynı (aralık dışı X olayı dahil); X/GL/canvas/yorumlayıcı bağlanmaz | davranış testi |
| `tests/history/run.sh` | geri al / yinele defteri (`canvas/history_pure`): bağımsız C referans modeline karşı 200 bin işlemlik deterministik dizi + halka sarması, yineleme dalı kesme, yama havuzu tahliyesi, taşma; ASan + UBSan + LSan | davranış testi |
| `tests/fmath/run.sh` | `sys/fmath` (libm'in ATS'e taşınmış, doğru yuvarlanmış işlevleri) MPFR'a karşı bit bit: hızlı kip örnek alt kümeler; `sys/fmath` ya da `tests/fmath` HEAD'e göre değiştiyse tam kip (tek değişkenliler tüm 2^32 girdi, 10^9 rastgele çift) | davranış testi |
| `tests/dab_angle/run.sh` | `canvas/dab_pure.dats` `dab_angle_deg` (glRotatef açısı, `Dab.angle` derece): TÜM 2^32 float girdide üretilen işlev işaretli `fmodf(\|a\|, 360)` ile bit bit, NaN / ±inf → +0, \|sonuç\| < 360 (16 iş parçacığı, birkaç saniye; her koşuda) | davranış testi (tam sayım) |
| `tests/os/run.sh` | işletim sistemi katmanı: `contract.dats` aynı program olarak `src/os_posix`'e ve sahte arka uca (`tests/os/fake`; bellekte dosya sistemi, elle ilerleyen saat, Windows'a benzer kurallar) bağlanır, çıktılar bayt bayt aynı (dolu disk dahil); gerçek `session_save`/`session_load` sahte arka uçta her tek ve ikili çağrı hatasıyla ve her çağrıdan sonra güç kesintisiyle (3233 iddia); tarafsız nesneler işletim sistemi işlevi istemez; ASan + UBSan + LSan | davranış testi |
| `tests/windows/run.sh`, `tests/windows/gfx_run.sh pure` | Windows arka uçlarının Linux'ta koşan yarısı (ASan + UBSan): pencere sahte Win32 ile, Direct3D'nin saf çekirdekleri (üçgenler, piksel sınırları, köşe halkası, kararlar) | davranış testi |
| `verify.sh` `verify_windows` | **yalnız `nix-shell windows.nix`** (yoksa ATLANDI): iki `.exe`, N003, sonra wine'da `tests/os/run_win.sh` (POSIX ile aynı çıktı), `run_window.sh`, `surf_test.py`, `gfx_run.sh scene/faults` (CPU, OpenGL ve Direct3D kareleri; her kurucunun hatası, aygıt kaybı, sızıntı) ve `e2e.py`: bütün program, Linux'la aynı ekran, oturum dosyası, günlük, çıkış kodu | davranış testi |
| `scripts/xi2_tests.sh` | gerçek `xi2.dats`/`xi2_pure.dats`/`xi2_axis.dats`/`input.dats` + sahte libX11/libXi (`tests/x11/xi2_harness.c`): cihaz taraması, basınç normalizasyonu, maske sayımı, retler, beklenmeyen Xlib dönüşleri, `RAW_LIVE` tam bir kez serbest (72 iddia); `--san` ASan+UBSan | davranış testi |
| `tests/proofs/run.sh` | **yalnız `VERIFY_PROOFS=1`** (bellek ağır; `PROOF_JOBS`, `PROOF_MEM_KB`): CBMC ile üretilen C üzerinde 291 ispat (aşağıda "Makinece kanıtlanan"); önce öz-sınama (yanlış özellik, boş varsayım, tanımsız float→int BAŞARISIZ raporlanmalı; `PROOF_MODEL=LLP64` ortak ispatları Windows'un veri modeliyle, `long` 32 bit iken koşar), her ispat `--unwinding-assertions` ve bir kez `-DMP_VACUITY` ile; `cbmc` yoksa ATLANDI (`VERIFY_STRICT=1` ile hata) | K2 |
| kapı öz-sınamaları | `check_rules.py`, `check_modules.py`, `check_ast.py`, `check_tailcall.py`, `check_c_bindings.py`, `check_counters.py`, `check_paranoid.py` `--selftest`; `check_paranoid.py --kabul-ozet` (bayat kabul satırı hatadır) | G27, G28 |
| `scripts/check_paranoid.py --tek-satir` | engelleyici **değildir** (`MINEPAINT_PARANOID_STRICT=1` ile engelleyici): kanıtın kapsamadığı her satırı listeler, tek özet satırı | G29 |
| `scripts/musl_check.sh` | **yalnız `VERIFY_MUSL=1`** (`nix-shell` gerekir): musl'e statik CPU ikilisi (X11 ve Wayland); INTERP/DYNAMIC bölümü ve `GLIBC_` etiketi yok; `app_smoke` aynı ikiliyle | davranış testi |
| CMake derlemesi (Debug) | `cmake/ATSCompile.cmake`: her birim önce `patsopt -tc`, sonra C üretimi; clang `-Wall -Wextra -Wshadow -pedantic` + `cmake/c_sysflags.txt` (`-mfma`, `-ffp-contract=off`, `-fno-math-errno`, `-DATS_MEMALLOC_LIBC`) | G25, G30 |
| CMake derlemesi (ASan) | ikinci ikili `-DMINEPAINT_SANITIZERS=ON` (ASan + LeakSanitizer + UBSan), ayrı dizinde ve birinciden sonra; iki derleme de her arka uç (gl, cpu) için, CPU ikilisi libGL bağlamaz | G25 |
| `scripts/app_smoke.sh` | gerçek ikili başsız X altında (Xvfb + xdotool yoksa atlanır): (a) yazma, (b) yükleme bayt bayt, (c) bozuk oturum retleri ve 4096 satır tavanı, (c3) kalan satır retleri, (c4) boş HOME, (d) yazılamayan dizin, (e) ASan/LSan ikilisiyle sızıntısız çıkış, (f) ekransız açılış ve (f2) onun sızıntısızlığı, (g) kabuğun olay yolları ASan/LSan ile, (h) xwd ile geri al / yinele piksel denetimi (`xorg.xwd` yoksa yalnız (h) atlanır) | davranış testi |
| `tests/x11/gl_resize.py` | gerçek OpenGL + X11 ikilisi, Xvfb'de (yoksa atlanır): pencere açılışta ve yüzlerce kare boyunca boyut değiştirir (`gl_resize_shim.c`); her dock kopyası sürücünün o anki arka tamponunun içinde olmalı, sonda kenar çubuğu çizilmiş olmalı | davranış testi |
| `tests/wayland/e2e.py` (+ `--gpu DÜĞÜM`) | gerçek Wayland ikilisi, resmî XML'i bağımsız çözen sahte bileşimciye (`fake_compositor.py`) karşı: çizim, tekerlek, klavye, tablet, boyutlandırma, geç bırakılan tampon, bozuk ve yarım mesaj, kopan bağlantı, rastgele mesajlar; `--gpu` ile EGL/GBM yolu ve `gpu_shim.c` hata enjeksiyonu; ASan + UBSan + LSan (NVIDIA kartında sızıntı taraması kapalı: sürücünün kendi sızıntıları) | davranış testi |
| `tests/wayland/compare_x11.py`, `scripts/weston_smoke.sh`, `tests/wayland/weston_gpu.py` | X11 ve Wayland CPU ikililerinin ekranı bit bit aynı; gerçek weston'da çizim, geri al ve oturum; gerçek ekran kartında döşemeli düzenlerle kare aktarımı (araç ya da kart yoksa açık iletiyle atlanır) | davranış testi |
| `tests/wayland/run.sh` | tuş haritası bütün düzenlerde libxkbcommon ile aynı; basınç tam sayımı | davranış testi (tam sayım) |
| `scripts/fault_tests.sh` | gerçek ikili + `LD_PRELOAD` hata enjeksiyonu (GL ikilisinde 60, CPU ikilisinde 61 iddia): `tests/fault/fault_shim.c` oturum G/Ç'si (`fputs`/`fflush`/`fsync`/`fclose`/`rename`/`mkdir`/`unlink`/`fgets`; eski dosya bayt bayt korunur), `tests/fault/x_shim.c` Xlib/GLX/XI2 beklenmeyen dönüşleri, `clock_gettime`/`nanosleep` hataları, `XNextEvent` olay alanlarını aralık dışına çekme (e0–e7) ve dev hareketle `dab_limit` (d1) | davranış testi |
| `scripts/repro_check.sh` | iki temiz Release dizini; strip edilmiş ikililer bayt bayt aynı (aynı makinede; `-march=native`) | araç zinciri |

`verify.sh` dışında: `scripts/gate_mutation.py` (~5 dk) her kapının (`check_rules`, `check_modules`, `check_ast`,
`check_c_bindings`, `check_tailcall`, `check_paranoid`, `check_counters`) HER kural kimliği için kaynağın geçici
kopyasına tek satırlık ihlal enjekte eder ve kapının o kuralı o konumda raporladığını doğrular; kimlikler kapı
kaynağından çıkarılır, vakasız kimlik tarama hatasıdır (G27, G28).

Yeni bir kural ihlalliyken eklenecekse `RULE_MODE`'da `"report"` ile başlar (`[rapor]` önekiyle yazılır) ve ihlal
0'a inince `"block"` yapılır. Biçimlendirme: `tests/ast_fixtures` ve `tests/rule_fixtures` bilerek
biçimlendirilmez (kapıların girdisidir).

### Hedef işlemci tabanı (kullanıcı kararı, 2026-12-12)

- Taban **x86-64-v3** (yaklaşık 2013 ve sonrası: Intel Haswell, AMD Excavator/Zen): AVX2, FMA, BMI2 var sayılır.
  Daha eski işlemciler (2010 öncesi kesinlikle, 2010–2012 FMA'sız kuşak da) desteklenmez; geriye uyum için yedek
  yol, çalışma zamanı işlemci sorgusu ya da ikinci kod yolu yazılmaz.
- `-mfma` zorunlu derleme bayrağıdır (taban). Bugün açık `fma` çağrısı yoktur: tek kullanıcısı olan CORE-MATH `powf`
  portu 2026-12-14'te `powf_unit` ile değişti (Faz 14); `-ffp-contract=off` örtük kaynaştırmayı kapalı tutar.
- Plan ve yeni kod bu tabanı varsayar; tabanı genişletmek (eski işlemci desteği) kullanıcı kararıdır.


### Onaylı istisnalar (kullanıcı kararı; genişletmek tasarım kararı ister)

- **Aksiyom yok (G02):** `praxi`, genel kanıt üreticisi (`cap_mint`/`cap_burn`) ve yetki önermesi
  (`CAP_AUTH_*`, `CAP_OWNER`) yoktur; `sys/capability.dats` silindi. Etki kanıtları iki soyut
  view'dur (`sys/capability.sats`): `WIN_IO(k)` (sahibi `window/window.dats`; `X_IO = WIN_IO(0)`,
  `GFX_IO = WIN_IO(1)`) ve `ENV_IO(k)` (sahibi `sys/effect_root.dats`; `LOG_IO = ENV_IO(0)`,
  `CLOCK_IO = ENV_IO(1)`, `FS_IO = ENV_IO(2)`, `MEM_IO = ENV_IO(3)`). Temsil yalnız sahipte yerel bir dataview'dur
  (`EFF_X`/`EFF_GL`, `EFF_LOG`/`EFF_CLOCK`/`EFF_FS`/`EFF_MEM`); kanıtı yalnız açılış işlevleri
  (`display_open`, `gfx_start`, `env_open`) üretir, kapanışlar tüketir. Sahip dışında uydurmak,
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
  | `ENV_IO(k)` | `sys/effect_root.dats` | LOG/CLOCK/FS/MEM kanıtları süreç başına bir kez `env_open`'da üretilir, `env_close`'da tüketilir | Ortamı "açan" bir C çağrısı yok; kanıtı döndüren bağlama uydurulmuş olurdu. Gizli temsil yalnız abstype + assume ile | `effect_forge_fs`, `effect_kind_mix`, `effect_owner_wrong_view`, `effect_drop_outside_owner`, R18, G32 (yeniden bildirimle kanıt uydurma), T005 |
  | `WIN_IO(k)` | `window/window.dats` | X_IO var ⇔ ekran açık; GFX_IO var ⇔ çizim yüzeyi açık | Kaldırılabilirdi (XOpenDisplay/glXCreateContext kanıt döndürür), ama güven tipten bağlama satırlarına taşınırdı: kullanıcı kararıyla kalır (2026-12-12) | `effect_forge_gl`, `gl_without_cap`, `x_io_with_fs_io`, `effect_drop_outside_owner`, R18, G32, T005 |
  | `CanvasId(c) = int(c)` | `canvas/canvas.dats` | değer c'dir; yalnız `canvas_create` üretir | Geçerlilik indekste; korunan şey köken. Saydam tip (int, kayıt sarmalayıcı, fantom indeks) tamsayıdan uydurmayı, tür karıştırmayı ve tutamaç aritmetiğini kabul eder (denendi) | `handle_int_forge`, `handle_canvas_as_brush`, `handle_canvas_beyond_count`, `handle_layer_forge`, `handle_layer_as_brush`, T005 |
  | `BrushId(b) = int(b)` | `draw_engine/brush.dats` | değer b'dir; yalnız `minepaint_brush_new` ve `brush_first` üretir | aynı (köken) | `handle_brush_as_canvas`, `handle_brush_beyond_count`, `handle_int_forge`, T005 |
  | `CanvasArena(n, nb)` | `canvas/canvas.dats` | c < n ⇒ kayıt `canvas_create` ile kurulmuş; katman yuvası c bu canvas'ın; `g_brushes` kayıtlardaki tutamaçların arenası | Alanların hepsi dışarıda üretilebilir; saydam kurucu keyfi n ile kutu uydurmaya izin verirdi | `arena_count_forge`, `arena_leak`, `arena_use_after_free`, T005 |
  | `BrushArena(n)` | `draw_engine/brush.dats` | b < n ⇒ yuva `brush_create` ile kurulmuş; eğri/rng arenaları bu fırçaların | aynı (sayaç ve diziler uydurulabilir) | `arena_count_forge`, `arena_leak`, `arena_use_after_free`, T005 |
  | `LayerArena` | `canvas/layer.dats` | tile karması `g_tx/g_ty` ile tutarlı; doku/FBO adları geçerli GL bağlamında | Yalnız "CanvasArena içinde mühürlü" savı + lint ile kalkardı (tip garantisinden lint'e düşüş): kullanıcı kararıyla kalır | T005; dolaylı: `CanvasArena` negatif testleri |
  | `Xi2State` | `win_x11/xi2.dats` | opcode/devs/rejs X sunucusu sorgularının sonucu; yalnız xi2.dats yazar | Kabı `MpApp` saydam; kutuyu saydam yapmak sahte Xi2Box'ı mümkün kılar, `MpApp`'i soyut yapmak bir assume ekleyip birini kaldırır (net sıfır) | T005; G25 (süreç ömürlü global yok) |

  Hedef: eski plan "≤ 5" diyordu; Faz 5 incelemesi (2026-12-12) sahtecilik koruması tipte kaldıkça tabanın 9 olduğunu
  gösterdi. Hedef "her `assume` değişmez + makine denetimiyle bu tabloda" olarak düzeltildi (kullanıcı kararı). Tek
  sahiplik: Python kapıları (G03, R2, `check_ast.py` G03) + araç zinciri (`ATSassume` çift tanımı derleme/bağlama hatası;
  T005 simge ↔ sahip eşlemesi). `MpApp`, `InputState`, `UiState` ve modül içi arenalar (`MapArena`, `RngArena`)
  saydamdır (`assume` yok).
- **Sonsuz döngü ve yakıt yok (G11):** ATS'te sonlanmayan tek fonksiyon `window/events.dats` `app_drive`'dır
  (`NONTERM_ALLOWED` tek satır): başlığı `!ntm` taşır, metriksizdir, özyineleme kuyruk konumundadır ve üretilen C bir
  `goto` döngüsüdür (T001 çevrim görmez); dünya kutusunu (`World(n, nb)`) yalnız ödünç alır. Kareyi tekrarlayan başka
  döngü yoktur. Bir kare `app_step` toplamdır: olay boşaltma kare başındaki `XPending` ile sınırlıdır ve en çok
  `MAX_EVENTS_PER_FRAME` = 4096 olay işlenir (kalan X kuyruğunda kalır). Fırça kabuğu `canvas/dab_driver.dats`
  `dab_loop` toplamdır: ölçü kalan dab bütçesidir, `MAX_DABS_PER_MOTION` = 65536 (`canvas/dab_driver.sats`) bir
  **spesifikasyondur**: bütçe biterken hâlâ dab bekleniyorsa hareket kesilir (`motion_finish` + fırça yeniden
  başlatmaya işaretlenir), `LimitHit` veri olarak döner, canvas arenada biriktirir, kabuk kare sonunda okuyup kare
  başına en çok bir satır loglar:
  `{"level":"warn","event":"dab_limit","status":"rejected","reason":"max_dabs_per_motion","fallback":"truncate_motion"}`
  (metin `window/step_pure.dats`'ta).
- **Saf çekirdek / ince kabuk (Bölüm 0 madde 4):**
  - saf modüller (M007): `src/draw_engine`, `src/brushes`, `src/effect`: kabuk/etki yüzü içe
    almaz, `*_IO` adı geçmez;
  - kabuk modüllerinde saf dosyalar (M008): `canvas/*_pure.{sats,dats}` (`view_pure`,
    `tile_pure`, `dab_pure`, `stroke_pure`, `history_pure`), `ui`'nin `render.dats` ve `ui.sats` dışındaki
    tüm dosyaları (`layout`, `scene`, `text_art`, `widgets`, `sidebar_state`, `state`, `palette`,
    `session`, `slider_id`), `window/step_pure.*`, `win_x11/xi2_pure.*`: etki yüzü, başka kabuk
    dosyası ve `*_IO` adı yok;
  - kabuk dosyaları: canvas kabuğu (`canvas.dats`, `layer.dats`, `dab_surface.dats`,
    `stroke_queue.dats`, `dab_driver.dats`), `ui/render.dats` (saf sahnenin `DrawCmd` imlecini çeker,
    her komutu `gfx_ui_cmd`'ye verir), çizim arka uçları (`src/gfx_gl`, `src/gfx_cpu`; saf dosyaları `*_pure.*`),
    `window/events.dats` (olay döngüsü yorumlayıcısı), `window/effects.dats`, `window/window.dats`,
    `win_x11/xi2.dats`, `win_x11/xi2_axis.dats`. Bunlarda bir etki kanıtı (`*_IO`; canvas/ui'de `GFX_IO`)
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
- **Ayırıcı: G25'ten onaylı sapma (`ATS_MEMALLOC_LIBC`, `ATS_MEMALLOC_USER` değil):** katalogdaki G25 kullanıcı
  ayırıcısı (`ATS_MEMALLOC_USER` + kendi arena) MinePaint'te yoktur. Tüm derlemeler (uygulama, testler, kapılar,
  CBMC) `cmake/c_sysflags.txt`'teki tek listeden `-DATS_MEMALLOC_LIBC` alır: `ATS_MALLOC`/`ATS_MFREE` ATS çalışma
  zamanının libc ayırıcısıdır (`pats_ccomp_memalloc_libc.h`), dolayısıyla tutarlılık tek bayrakla sağlanır. Elle
  yazılmış sayan ayırıcı (`sys/memalloc.c`) ve `MINEPAINT_MEMCHECK` kaldırıldı. `src/` altında ham tahsis çağrısı
  yoktur (R10; `heap_new`/`heap_free` de silindi): tek tahsis yolu prelude'dur (`array_ptr_alloc`, doğrusal kutu
  kurucuları) ve adlı başlangıç kurucularında toplanır (T009 `ALLOC_SITES`). Oturum G/Ç'si tahsis
  etmez; kare adımında yalnız üç adlı işlev `MEM_IO` ile bellek ister (T006, statik). Bu istek
  başarısız olursa süreç durmaz: kamera son kabul edilen yerde kalır, geri al halkası başa sarar ya da eski görüntü boyutu sürer
  (`src/sys/EFFECTS.md` "Kosarken bellek", `tests/gfx_cpu/memory_run.sh`). Sızıntı denetimi LeakSanitizer'dır (`tests/alloc`, duman (e), (f2), (g)). Başlangıç tahsisinin hatasında
  araç zinciri stderr'e tek satır yazıp `exit(1)` çağırır (bizim log biçimimiz değildir; güvenilen araç zinciri).
- **Süreç ömürlü global tablo yok:** her durum `World(n, nb)` kutusuna ya da kabuktaki doğrusal sahiplere bağlıdır ve
  normal kapanışta serbest bırakılır; ASan/LSan ikilisi temiz çıkışta ve ekransız erken çıkışta sızıntı bulmaz.
  Katalog yüklemesi ve sabit veri tabloları (id ters tabloları, ayar metaverisi, yazı resimleri, fırça adları) yığın dizisidir.
  Oturum G/Ç'si satır satırdır ve çağıranın sabit tamponlarını kullanır (`window/effects.sats` `SessionBufs`: tek
  256 baytlık satır tamponu, iki 512 baytlık yol tamponu, 4096 girişlik satır retleri tamponu `RejectBuf`; `run_app`
  başında bir kez ayrılır).
- **Derleme bayrakları (G30):** üretilen C `-Wall -Wextra -Wshadow -pedantic` ile derlenir, `-Werror` **almaz**
  (patsopt çıktısı `-Wunused-label`, `-Wunused-parameter` … uyarıları verir); `-Werror`'lu elle yazılmış C kalmadı.
  `cmake/c_sysflags.txt` tek bayrak listesidir (CMake, `verify.sh`, kapılar, test betikleri okur). Sanitizer'lar:
  `MINEPAINT_SANITIZERS=ON` (ASan + LSan + UBSan; `verify.sh` ikinci ikiliyi böyle derler ve Xvfb'de pencere açar),
  `MINEPAINT_UBSAN=ON` (yalnız UBSan); ikisinde de `-fno-sanitize=function` (ATS2 kapanış çağrıları).

### Sınır tipleri ve hava kilidi

- **Sahipli doğrusal tipler:** `FileP(l)` (`File`), `DisplayAt(l)` (`Display`), `GlCtxAt(l)` (`GlCtx`), `VisAt(l)`
  (`Vis`), `DevListAt(l)` (`DevList`) C'nin döndürdüğü adresle indeksli `absvtype`'tır ve **`assume` taşımaz**:
  yalnız C bağlamaları üretir/tüketir (`[l:agez]` kurucu, prelude `p != 0` testi `l > null`'u kanıtlar, NULL tutamaç
  `*_drop_null` ile düşer). `Text(n)`/`TextRaw(n)` saydam `vtypedef`'tir (`sys/buf.sats`: `text_v` görünümü +
  `mfree_gc_v`). Hata yollarında kaynak sızdırmak derleme hatasıdır (`*_leak` negatif testleri).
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
- **C yapıları:** `XEvent`, `XIRawEvent`, `XIDeviceInfo`, `XSetWindowAttributes`, `timespec` … `$extype_struct`
  kayıtlarıdır; her alanın adı, sınıfı ve genişliği C başlığıyla derleme zamanında denetlenir (B008). Xlib'in sahip
  olduğu dizilerin okunması tek yerdedir: `win_x11/xlib_copy.dats` (`memcpy` uzunluğu hedef tipe statik bağlı; G31,
  B010). Ödünç "görünüm" tipleri (`MpText`, `MpXEvent`, `MpDisplay` …) yoktur (R13).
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
    `xi2_card16_try`, `xi2_mask_len_try` (`win_x11/xi2_pure`) saf ATS'tir, tahsis yapmaz; ret görünür
    `@(false, 0)`'dır ve çağıran `bool`'u denetleyip reti veri olarak kabuğa döndürür.
  - Çalışma zamanı daraltması (`airlock_nat`), ölümcül çıkış (`anth_die_*`, `DieEvent`) ve `airlock_below`/
    `airlock_span`/`airlock_word`/`airlock_cstr_at` ATS tarafında yoktur (G13 geri gelişlerini reddeder).
- **Tamsayılar (G20, statik):** `src/` altındaki her birimin işaretli `int` aritmetiği `sys/bounded_int.{sats,hats}`
  üzerinden yapılır: `+ - * ~` sonucunun `[INT_MIN, INT_MAX]` içinde olduğunu, `/` ve `mod` bölünenin doğal, bölenin
  pozitif olduğunu çözücü her çağrı yerinde kanıtlar; gövdeler prelude'un `atspre_g0int_{add,sub,mul,neg,div,nmod}_int32`
  işlevlerine doğrudan bağlanır (`int32_t` = `int`, B007 denetler). Bağlama düzeyinde kapı yoktur (eski
  `checked_int.cats` silindi): kanıtsız işlem T003'te kaynak yeriyle ihlaldir (fikstür `tests/tailcall_fixtures/
  intop_unproved_*.dats`). Çalışma zamanı taşma denetimi yoktur.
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
  `RangeNaN` kolu, bölen NaN, sonuç eskisiyle aynı bitler). Başka birimde kayan bölme T004
  ihlalidir (bağlama kapısı yoktur; fikstür `tests/tailcall_fixtures/intop_unproved_float_div.dats`), G03d metin
  ikizidir. Literal tablosu `FLit(n, d)` statik indeksi literalin tam değeridir; metin ↔ değer ve binary32 sırası
  G03f'tedir. Float → int yalnız `float_trunc_try`/`float_floor_try` (aralık reti) ve `float_trunc_sat`/
  `float_floor_sat` (doyurmalı) içindedir.
- **Matematik işlevleri (`src/sys/fmath.{sats,dats}`):** uygulamanın kullandığı libm işlevleri (`expf`, `logf`,
  `hypotf`, `fmodf`, `floorf`, `fabsf`, sin/cos tabloları) ATS'e taşındı, `-lm` bağlanmaz; `powf` yerine dar alanlı
  `powf_unit` (taban ve üs `UnitF`, sonuç `UnitF`; tek çağıran `opaque_linearized`) vardır. `sqrt`/`sqrtf` derleyici
  yerleşiğidir (`C_BUILTINS`, tek komut; `-fno-math-errno` zorunlu). Hedef doğru yuvarlamadır; tek istisna
  `powf_unit`: sadık (< 1 ulp, kullanıcı kararı 2026-12-14) (MPFR testi; ARM MIT lisans notu kaynakta).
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
  retleri loglanmaz.
- **C sınırı:** `src/` altında elle yazılmış C yoktur (G17: her `.c`/`.cats`/`.h` ihlal; satır içi C `%{` R1). C
  kütüphanesi çağrıları `BIND_BOUNDARY` dosyalarındaki `mac#` bağlamalarıdır (G16); bilgi taşımayan sabit Xlib
  dönüşleri karşılaştırılır, başka değer tipli `XlibRet` sonucu ve tek satır logdur (B010). `gl*` yalnız
  `gfx_gl/gl_io.sats`, `glX*` yalnız `surf_gl_x11/glx.sats`, `egl*`/`gbm_*` yalnız `surf_gl_wl/{egl,gbm}.sats`, Wayland'in POSIX
  soketi yalnız `win_wl/posix.sats`, saat, dosya ve günlük yalnız `os_posix/posix.sats` ve `os_win/win.sats`, Win32 penceresi yalnız
  `win_win32/win32.sats`, GDI yalnız `surf_cpu_win32/gdi.sats`, Direct3D/DXGI yalnız `gfx_dx/d3d.sats` ve `surf_dx_win32/dxgi.sats`, X11 bildirimleri tek yerde (R9, R11, G16, P005); `malloc`/`free`/
  `memset` çağrısı yoktur (R10); ekran yaşam döngüsü yalnız `win_x11/x11_window.dats`, GLX bağlamınınki yalnız
  `surf_gl_x11/surf_gl_x11.dats`, EGL/GBM'inki yalnız `surf_gl_wl/surf_gl_wl.dats` (R14, `LIFECYCLE`).
- **Çizim ara katmanı:** `canvas`, `ui` ve `window` yalnız `gfx/gfx.sats`, `gfx/gfx_win.sats` ve
  `gfx/draw_cmd.sats` yüzlerini bilir. Arka uç derleme zamanında seçilir (`MINEPAINT_BACKEND=gl|cpu|dx`, `dx` yalnız Windows: CMake
  seçeneği, betiklerde ortam değişkeni); çalışma zamanında dal ya da dolaylı çağrı yoktur. Arka uç dizinleri
  (`src/gfx_<ad>`) kapalıdır: içindeki hiçbir dosya `gfx` modülü dışından içe alınamaz (M005). `verify.sh` iki arka ucu
  da derler ve sınar; golden GL izleri GL arka ucundadır.
- **CPU arka ucu:** `src/gfx_cpu/*_pure.*` saf ATS piksel çekirdekleridir (blend, dab, yama, kare, sahne). Tile pikseli
  tipte ön-çarpılmıştır (r, g, b <= a), ekran pikseli ayrı tiptir, dab yalnız kendisine verilen `BlockRange`'e yazar. Bu
  dosyalar Debug'da da `-O2` ile derlenir. `win_x11/image` pencereye 24 bit TrueColor görselle `XPutImage` gönderir; boyut
  tipte diziye bağlıdır. MIT-SHM POSIX kuralı yüzünden kullanılmaz.
- **Pencere ara katmanı:** `canvas`, `ui` ve `window` pencereyi yalnız `win/win.sats` yüzünden bilir; X ya da Wayland adı geçmez.
  Arka uç derleme zamanında seçilir (`MINEPAINT_WINDOW=x11|wayland|win32`, varsayılan `x11`), `MINEPAINT_BACKEND`'den bağımsızdır (`gl` yalnız X11/Wayland, `dx` yalnız win32). `win_<ad>/`
  bağlantı ve girdidir; `surf_<çizim>_<ad>/` çizimin pencereye bağlandığı yerdir (altı birleşim: `scripts/cflags.sh` `MP_COMBOS`). Yeni
  pencere sistemi = `win_<ad>/` + `surf_*_<ad>/` + bayrak satırı.
- **İşletim sistemi ara katmanı:** saat, uyku, ayar dosyaları ve günlük `sys/{clock_io,fs_io,log_io}.sats` yüzlerindedir; gerçeklemesi
  `src/os_<ad>/` kapalı dizinidir (`os_posix`, `os_win`; seçimi pencere arka ucu belirler: win32 → win). İki sistemin ISO C ortak yarısı `sys/stdio`'dadır. Onu `src/sys` yüzleri bile içe alamaz (M005). Çağıran
  yol vermez, dosyayı adıyla verir (`ConfigFile(k)`); hangi dosya ve hangi kip olduğu tutamacın tipindedir (`FileP(l, k, m)`): okunan
  dosyaya yazmak, oturum dosyasını silmek derlenmez. Yerine koyma `COMMITTED(k)` kanıtını tüketir; kanıtı yalnız `fflush` → `fsync` →
  `fclose` zincirinin başarısı verir (`FILE_SYNCED`, `FILE_CLOSED` soyut önermedir). Yeni işletim sistemi = `os_<ad>/` +
  `cmake/c_sysflags_<ad>.txt` + bayrak satırı; `tests/os/contract.dats` onunla da geçmelidir. Negatif testler `tests/negative/file_*.dats`.
- **Wayland arka ucu (`src/win_wl`):** protokol libwayland'siz, saf ATS'tedir. Baytlar `wire_pure`, istekler `req_pure`, nesne tablosu
  `obj_pure`, olaylar `handler_pure`, tuş haritası `keymap_pure`; kabuk (`sock`, `shm`, `pump`, `wl_link`) yalnız okur, yazar ve planı uygular.
  Yanlış nesneye istek (`ObjId(k)`), denetlenmemiş ya da iki kez bırakılan tanıtıcı (`FdAt(i)`), kaldırılmış eşlemeye yazma derlenmez. Bir dosya ancak boyunun kanıtıyla
  (`FILE_SIZE`: `fstat` ile ölçülmüş ya da `posix_fallocate` ile ayrılmış) eşlenir; dosyanın ötesini eşlemek derlenmez.
  Protokol numaraları, boyları ve yerleri `scripts/check_wayland.py` ile resmî XML'e karşı denetlenir (W001–W006). Basılıyken kaybolan
  fare, kalem ya da klavye asılı tuş bırakmaz: `down` defteri kuyruğa yazılan son olayla aynıdır (`wl.on_*` ispatları).
- **EGL/GBM yüzeyi (`src/surf_gl_wl`):** görünümler bağlı kaynak sayısını taşır (`dev_v`, `gsurf_v`, `dpy_v`); bağlısı duran kaynak bırakılamaz.
  `dpy_v`'nin son indeksi yürürlükteki yüzeydir: o yüzey yıkılamaz (EGL yıkımı erteler, sürücü bırakılmış belleğe yazar). Kare sırası
  `swap_v` + `drawn_v` → `front_v` → `ready_v` → `bo_v`'dir: `glFinish` takastan önce gelmezse NVIDIA karenin son komutlarını yazmaz.
  Negatif testler `tests/negative/gl_*.dats`.
- **Boyutu değişen yüzey ve dock kopyası:** OpenGL sürücüsü pencerenin arka tamponunu en geç bir sonraki sunmada yeni boya geçirir; o
  kareye dek kopya eksik kalabilir. `AppModel.surface` (`SurfaceAge`) bunu taşır: `SURFACE_RESIZED` karesinde yalnız `DockDirect`
  kurulabilir (tipte, `tests/negative/dock_reuse_after_resize.dats`); sunulunca `app_presented` eski kopyayı atar (`app.dock_surface`,
  `app.dock_plan`; varsayım GLX-SIZE).
- **Windows arka uçları:** ortam `windows.nix` (clang + MinGW başlıkları; sınama wine64). `long` 32 bittir: ATS çalışma zamanının `size_t`'si
  düzeltilmiş bir kopyadan gelir (`MINEPAINT_ATS_LLP64`, kapı B007). Bağlanan her Win32 işlevi `scripts/check_win32.py` tablosundadır.
  - `os_win`: genişletilmiş yol ancak tam kurulmuş ve NUL'lu iken verilir (`wide_v`), kurulmamış zamanlayıcı beklenmez (`TIMER_DUE`).
  - `win_win32`: programın tek işlev göstericisi pencere işlevinin adresidir; işlev **durumsuzdur**, iletiyi kuyruğa geri koyar. İleti çözme
    her bit deseni için ispatlıdır (`w32.*`); boyut ve odak ayrıca her karede okunur: kaybolan ileti asılı tuş bırakmaz.
    Oturum kapanabilir sorusunda (`WM_QUERYENDSESSION`) kuyruğa bakmak durur (`pump_left`) ve ayarlar aynı karede yazılır (`app_take_save`).
  - `surf_cpu_win32`: `GetDC` kanıtı yalnız aynı pencereyle `ReleaseDC`'de tükenir; görüntü başlığının anlattığı piksel sayısı tiptedir.
  - `gfx_dx` + `surf_dx_win32`: COM nesneleri doğrusaldır; aygıtın bağlı nesne sayısı (`dev_v(d, n)`), eşlenmiş halka ve bağlı hedef
    (`ctx_v`), zincirin boyu ve dışarıdaki tamponları (`chain_v`) tiptedir. Sızıntı, çift bırakma, başka aygıtın nesnesi, eşliyken çizme,
    dokuyu aşan kopya derlenmez (`tests/negative/dx_*.dats`). COM çağrısı yalnız başlığın satır içi sarmalayıcısıyla yapılır; çağrı
    çizgesinde dış işlevdir (`check_tailcall.py` `com_method`).
  - **Aygıt kaybı:** arka uç `SurfaceLost` döner, karar saf adımdadır (`app_surface`, ispat `app.surface`): program ayarları kaydedip
    kullanıcının kapattığı yoldan çıkar; resim kaybolur.
- **musl:** `MINEPAINT_MUSL=ON` (yalnız CPU; X11 ya da Wayland) musl'e statik tek ikili üretir (`musl.nix --argstr window`,
  `cmake/musl-static.cmake`).
- **Modüller (G24):** modül = `src/` altındaki dizin; açık yüz = o dizindeki `.sats`. Herkese açık
  `.hats`: `sys/airlock.hats`, `sys/arena.hats`, `sys/bounded_int.hats`, `sys/bounded_uint.hats`, `sys/narrow.hats`,
  `draw_engine/minepaint_types.hats`. Ham dış dünya yüzlerini (`sys/fs_io`, `sys/clock_io`,
  `win_x11/x_io`, `win_x11/event`, `win_x11/raw_box`) yalnız sahibi ve kabuk (`main.dats`, `app`,
  `window`) içe alır (M005, tablo boş); `sys/effect_root.sats` yalnız kabuktan içe alınır ve
  `env_open` tam bir kez çağrılır (M006); testler sınadıkları modülü `// modul: <ad>` ile bildirir
  (M004).
- **Bellek ve tablolar:** kutulu `Option`/`Some`/`None` (R7) ve yüklü `datatype` (G08) yasaktır
  (GC yok); düz demet `@(bool, x)`, düz kayıt, `Option_vt` ya da `datavtype` kullanılır. Tablo
  erişimi `Ix(n)` iledir; `*_ix(T): Ix(n)` varyant başına bir kol olan kapsamlı `case+`'tir. Joker
  kol hiçbir yerde yoktur (R15, G05b).

### Garanti eşlemesi

| # | Garanti | MinePaint'te |
|---|---|---|
| G01 | `$UN`/`$UNSAFE` yok | Var: R1 + G01. |
| G02 | Aksiyom yok | Var: R1 `castfn`, R3 `praxi` ve `extern prfun` her yerde yasak (`check_ast.py` `DCKpraxi`), G02 `castvwtp`/`$solver_assert`/`primplement`siz `prfun`. Etki kanıtları sahipte yerel dataview'dur; aksiyom ve genel üretici yoktur. |
| G03 | `assume` sınırı | Var: G03 ad → sahip dosya (9 ad: 2 etki kanıtı, 2 tutamaç, 4 durum sahibi, 1 kayan ön koşul; temsil `assume`'u yok), R2 dosya başına sayı; araç zinciri: ikinci `assume` derlenmez/bağlanmaz (`ATSassume` çift tanımı; `tests/link_fixtures`, T005). G03f `FLit` literal tablosu, G03d/T004 kayan bölme yalnız `sys/nzfloat.dats`. |
| G04 | `g1ofg0`/`g0ofg1` yok | Var: G04, tek izin `sys/airlock.hats` (`airlock_int`); yükseltme `airlock_int` + `if`. |
| G05 | Kapsamlı eşleşme | Var: G05 (düz `case`, `val-`, `$showtype`), R6 `case-`, R15 + G05b joker kollar. |
| G06 | Kaçış yapıları yok | Var: G06; `$extval`/`$extype` yalnız `EXT_BOUNDARY` (G06b). |
| G07 | Doğrusal sahiplik | Var (tip sistemi) + negatif testler (`*_leak`, `arena_use_after_free`, `text_after_free` …). |
| G08 | Kutulu nonlinear datatype yok | Var: G08 yüklü `datatype`, R7 kutulu `Option`. |
| G09 | Sınır kanıtlı indeksleme | Var: `Ix(n)` + `arrayptr`, `Text(n)`, statik sayılı arenalar; negatif testler (`ix_out_of_range`, `text_capacity`, `*_out_of_range`, `handle_*_beyond_count`). |
| G10 | Ham C bellek yalnız sahipte | Var ve sıkılaştırıldı: R10, `src/`'de ham tahsis çağrısı hiç yok; `memcpy` yalnız `win_x11/xlib_copy.dats` (G31, B010). |
| G11 | Sonlanma metriği | Var: R5 (öz çağrı), G11 (`and` grubu), `check_ast.py` G11/G11x (tüm ağaç çağrı grafı), E01; tek istisna `app_drive` (`NONTERM_ALLOWED`, `!ntm` zorunlu). |
| G12 | Kuyruk özyineleme | Var: G12 kuyruk konumu kuralı (kaynak) + T001/T002 (üretilen C'nin çağrı grafiğinde çevrim yok; clang JSON AST, SCC). `BOUNDED_RECURSION` boş. Yığın üst sınırı T008 (Debug 76160, Release birim başına 48264 bayt; en ağır yol fırça kataloğu yüklemesi). Sınır: işlev işaretçisi/kapanış çağrısı grafikte kenar değildir (`main`'den erişilen dolaylı çağrı 0; T008 sıfır olmayanı ihlal sayar); dış işlevlerin yığını sayılmaz. |
| G13 | Airlock durma semantiği | Uyarlandı: ATS'te durma yok; `airlock_int` + `*_try` tipli ret; kaldırılan C kapılarının çağrısı yasak (G13); çalışma zamanı testi `airlock_try_reject`. |
| G14 | Bir kez ayrıştır + görünür ret | Var: `nat_try`/`ix_try`/`screen_*_try`/`xi2_*_try`/`*_try` daraltmaları/`float_*_try`; G14b (gerekçesiz kırpma), G14c (`rejected` logunda `reason`/`fallback`); her log şablonu adlı testte üretilir (`check_log_inventory.py`). Gerekçenin doğruluğu denetlenmez. |
| G15 | Aralık tipli dönüş | Var: G15 açık `.sats` yüzünde çıplak `: int` dönüş 0. Diğer parametrelerdeki çıplak `int` zorlanmaz (PX21 listeler). |
| G16 | C bağlamaları yalnız sınırda | Var: R1 (`%{` yok), G16 `BIND_BOUNDARY`, R9/R11/R14/R4. |
| G17 | C dosya listesi | Sıkılaştırıldı: `src/` altında C dosyası yok (muafiyet listesi yok); R16 yalnız tarihsel (liste boş). |
| G18 | C bağlama imzaları | Var: B001–B010 (B008 yapı alanları, B009 etki iddiaları, B010 bilinen tekil güvenler), G18f `snprintf` biçim ↔ argüman. Aynı genişlikte işaret farkı yalnız nottur; anlam (sahiplik, dizi uzunluğu, NULL) denetlenmez; `sscanf` biçimleri G18f dışındadır. |
| G19 | AST ikinci görüşü | Var: `check_ast.py` (G01–G06, G06b, G11, G11x, G19, E01 ve regex kurallarının AST ikizleri). Statik yapılar (`castvwtp`, `$solver_assert`, `$extype`) AST'ye ulaşmaz; etki kümeleri AST'de yoktur (E01 başlık metnini okur, asıl zorlayıcı tip denetleyicidir). |
| G20 | Taşma | Var (statik): işaretli `sys/bounded_int` (T003), işaretsiz `sys/bounded_uint` (T003u; sarma yok), daraltma yalnız `sys/narrow`/`nzfloat`/`fmath` (T007), kayan bölme yalnız `sys/nzfloat` (T004); negatif testler `bounded_add_unbounded`, `bounded_div_nonpositive`. Kayan toplama/çıkarma/çarpma serbesttir. |
| G21 | Etki yetkisi | Var: iki soyut view (`WIN_IO`, `ENV_IO`) ve altı adı; R9/R11/R14/R18; M005–M009. |
| G22 | `Need(k)`/`Answer(k)` | Uyarlandı (düz, tahsissiz): oturum satır satır `Reply(nk_session_line/read/write, …)`, olay döngüsü `Reply(k, a)` (`window/step_pure.sats` ↔ `window/events.dats`); kutulu `Need`/`Answer` yok. Negatif testler `wrong_answer_kind`, `wrong_line_reply_kind`, `wrong_reply_kind_*`, `reject_buf_overrun`. |
| G23 | Tip-durum makinesi | Var: `Text`↔`TextRaw` (R19), `RAW_LIVE`, `WIN_IO(k)`/`ENV_IO(k)` tür indeksi, `BrushArena(n) >> BrushArena(n+1)`, adres indeksli C tutamaçları. |
| G24 | Modül sınırları | Var: M001–M009. Modül durumu sahip modülün soyut doğrusal tipidir (`CanvasArena`, `BrushArena`, `LayerArena`, `Xi2State`); `UiState`, `InputState`, `MpApp` ve modül içi arenalar saydamdır. |
| G25 | Ayırıcı tutarlılığı | **Onaylı sapma:** `ATS_MEMALLOC_LIBC` (yukarıda). Tahsis siteleri T009, oturum G/Ç'sinde tahsis yok, kare adımında yalnız dört adlı istek T006, sızıntı LeakSanitizer. |
| G26 | Atılan sonuç gerekçesi | Sıkılaştırıldı: `val _ =` / `val _ad =` hiç yoktur ve gerekçeyle de reddedilir. Sonuçlar kapsamlı eşleşmeyle tüketilir; sabit dönüşlü Xlib işlevleri karşılaştırılır (`XlibRet`, B010), `gettimeofday`/`nanosleep` hatası tipli ret ve log. |
| G27 | Negatif tip testleri | Var: 102 derleme-reddi (`tests/negative`), 4 çalışma zamanı testi (`tests/runtime`), 2 `assume` derleme/bağlama-reddi (`tests/link_fixtures`), 5 bellek testi (`tests/alloc`), kapı fikstürleri (`--selftest`), kapı mutasyon taraması (`gate_mutation.py`). |
| G28 | Muafiyetler yalnız küçülür | Var: bayat liste satırı (G28s), ratchet aşımı (G28r), tablo/sayaç büyümesi (G28, C003) `verify.sh`'te varsayılan `--strict` ile engeller. |
| G29 | Paranoyak denetçi | Var: `check_paranoid.py` (PX00–PX49), engelleyici değil; `ACCEPTED` tablosu boş. `{acik}` satırlar vardır (çoğu PX38 sessiz varsayılan: üretilen fırça sanatındaki `else 0` korumaları; PX46 `if` derinliği; PX21 çıplak `int`); PX38 ve PX46 sayıları `check_counters.py` ile yalnız iner. Ayrıntı: `check_paranoid.py --ozet`. |
| G30 | Çift aşamalı derleme | Var: CMake her birimi C üretiminden önce `-tc` ile denetler; üretilen C `-Werror` almaz; `.hats` yalnız `verify.sh`'te tek başına denetlenir. |
| G31 | Xlib belleğinin tek okuma bağlaması | Var: `c_memcpy`/`mac#memcpy` yalnız `win_x11/xlib_copy.dats`, imza uzunluğu hedef tipe bağlar. |
| G32 | ATS-gerçekli C adı tek bildirimli | Var: ikinci `ext#`/`mac#` bildirimi engellenir (yeniden bildirim etki kanıtını yoktan üretirdi); fikstür `tests/rule_fixtures/g32_redecl.dats`. |
| G35 | Anlam tipleri: birim, renk kodlaması, karışım, çerçeve | Var: `sys/units.sats` (`Deg`, `WorldPx`, `StraightRgb`, `PremulRgba`, `BlendEq(src, dst)`, `WorldPt`/`FboPt`/`TexCoord`); dab açısı derece, yarıçap dünya pikseli, renk düz girer ve yelpazeye yalnız `premul_of` ile önceden çarpılmış geçer; karo kodlaması `TILE_ENC`, düz rengi karoya karıştıran denklem tip hatası; tuval karışımı tek `gl_blend` (`gfx_gl/gl_store.dats`), ham `glBlendFunc` sahip listesi dışında yasak (fikstür `tests/rule_fixtures/g35_blend.dats`); dünya → FBO tek `world_to_fbo` (`tile_ortho_of` ve `dab_blocks` ortak). Negatif: `unit_deg_as_rad`, `dab_angle_rad`, `dab_fan_straight`, `blend_straight_on_premul_tile`, `dab_blocks_world_y`, `input_frame_missing`. |

### Makinece kanıtlanan

K1 (tip denetleyici, `patsopt -tc`) ve K2 (CBMC, üretilen C üzerinde, bit-kesin IEEE-754 ve C anlamı) ile kapıların
üretilen C üzerindeki tam taramaları. Her CBMC ispatının sınırı (`[SINIR: …]`) `tests/proofs/proofs.list` satırında,
dayandığı dış varsayımlar `tests/proofs/ASSUMPTIONS.md`'dedir.

| Özellik | Koşum / kapı |
|---|---|
| Bellek güvenliği, sınır, doğrusallık (tam bir kez bırakma), tamsayı aralığı, etki (saf çekirdek G/Ç yapmaz), istisna yok | `patsopt -tc` + 102 negatif test |
| Sonlanma: `app_drive` dışında her fonksiyon toplam | `patsopt -tc` (metrik), R5, G11/G11x, E01 |
| Kanıtsız işaretli/işaretsiz tamsayı işlemi yok; daraltma tek sahipte | T003, T003u, T007; sayaç `kanitsiz_aritmetik` = 0 |
| Kanıtlı int ilkelleri ön koşul altında taşmaz, sonuç doğru | CBMC `int.*` (6) |
| Kayan bölme tek sahipte; hiçbir bölen ±0 değil; `NzF`/`PosF`/`UnitF`/`NnF` kurucularının son koşulları; `FLit` tablosu değer ve sıra; float→int dönüşümleri tanımlı | T004; CBMC `cls.*` (23, imzadan üretilmiş sınıf ispatları) ve `nzf.*` (18, ek özellikler); `check_proof_coverage.py` (23 kurucu, K004 tazelik); G03f |
| `fm_floorf`, `fm_fabsf` her girdide kesin; `powf_unit` kolları ve `UnitF` sonucu; `fm_hypotf` özel kolları; `fm_fmodf` adım lemmaları (Sterbenz çıkarması ve yarılama tam, değişmez korunur; zincir el tümevarımı) | CBMC `fmath.*` (8) |
| `fm_expf`, `fm_logf` (alanında), `fm_sqrtf`, `fm_floorf`, `fm_fabsf` doğru yuvarlanmış / kesin; sin/cos tablolarının 76 girişi gerçek değerin RN'si | tam sayım (TÜM 2^32 girdi, MPFR'a karşı bit bit): `tests/fmath/run.sh --full`; sonuç `tests/fmath/exhaustive.txt` kaynak sha256'larına bağlı (bayat kayıt verify'da FAIL); tablolar her kipte |
| `dab_angle_deg` (glRotatef açısı) 360 moduna kesin indirgeme: sonlu açıda işaretli `fmodf(\|a\|, 360)` ile bit bit, NaN / ±inf → +0 | tam sayım (TÜM 2^32 girdi, libm `fmodf` kâhin): `tests/dab_angle/run.sh` (her koşuda); aralık ayrıca CBMC `k.dab_angle_deg` |
| Sınır ayrıştırıcıları toplam ve UB'siz; kabul ↔ aralık, değer = girdi (`ix_try`, `nat_try`, `screen_*_try`, `wheel_step_try`, `xi2_*_try`, oturum satırı çözümü) | CBMC `p3.*` (27) |
| X olay çözümü (`decode_xevent`/`decode_peek`), pencere kurulumu, XI2 eksen örneği (`mask_len` 0, 1 ve aralık dışı uçtan uca; genel `mask_len` adım lemmaları ve el tümevarımı) ve kurulumu UB'siz, aralık dışı → tipli ret; XI2 etiket tamponu (strncpy + NUL mühür, ad tek kez bırakılır) | CBMC `x11.*` (12) |
| Saf çekirdeğin float çekirdekleri (renk, eğri, fırça yarıçapı/adım, tile/dab sınırı, zoom değişmezi, spline, basınç, yerleşim isabeti, dab opaklık/sertlik/GL planı, arka plan rengi) | CBMC `k.*` (44) |
| CPU arka ucu: karışım 0'ı ve en yakın tamsayıyı verir, ön-çarpım korunur; dab kapsaması [0, 1] ve 16 kenarlı katlama; `disk_blocks` hiçbir pikseli dışarıda bırakmaz; yama takası iki kez = özdeşlik; örnekleme, kenar pikselleri ve kirli dikdörtgen | CBMC `k.cpu_*` (15) + `tests/gfx_cpu` tam sayımları |
| Her `assume` tek sahipte, sayı 9 | G03, R2, T005, `tests/link_fixtures` |
| Çağrı grafiği çevrimsiz; yığın üst sınırı | T001, T008 |
| Oturum G/Ç'si tahsis etmez; kare adımında yalnız dört adlı, hatası tipte istek; tahsis siteleri tabloda | T006, T009 |
| Tek iş parçacığı, sinyal yok, kayan nokta ortamı sabit | T010, T011, T012 |
| C bağlama imzaları, yapı alanları, sabitler, etki iddiaları tabloda | B001–B010 |
| Her ret/log şablonu bir testte üretilir | `check_log_inventory.py` (66/68, 2 gerekçeli ulaşılamaz) |
| Her kapı kuralı mutasyonda ateşler | `gate_mutation.py` (`verify.sh` dışı) |

### Hâlâ güvenilen

Yukarıdaki garantiler aşağıdakilerin doğru olduğu varsayımıyla geçerlidir. Bu liste **dondurulmuştur** (2026-12-14,
Faz 13): yalnız küçülebilir, yeni madde kullanıcı kararı ister. Makinece korunan kısımları: `assume` sayısı T005 ile
`ASSUME_OWNERS` boyuna (9) eşit ve tablonun büyümesi G28 ile engelli; C tarafı güvenleri `KNOWN_TRUST` (B010),
`EFFECT_CLAIMS` (B009) ve `C_BUILTINS` (B001) tablolarındadır, tablo dışı bağlama ihlaldir (bu tabloların kendisinin
büyümesi yalnız PX42 ile görünür, engellemez); `src/` altında C olmaması G17 ile, tahsis siteleri T009 ile sabittir.

- **Araç zinciri (ilkesel: denetleyicinin kendisi):** ATS2 tip denetleyicisi ve kısıt çözücüsü, `patsopt`'un C
  üretimi (kuyruk çağrısı → `goto`, `assume` → `ATSassume`), ATS prelude'u ve çalışma zamanı başlıkları (libc
  ayırıcısı `pats_ccomp_memalloc_libc.h`: NULL döndürmez, hatada `exit(1)`), clang/gcc, bağlayıcı, CBMC ve MPFR.
- **IEEE-754 anlamı ve kayan nokta ortamı (ilkesel: ATS statikleri float değeri bilmez):** binary32/binary64, en
  yakına yuvarlama, alt normaller açık, FTZ/DAZ yok. Ortamı değiştiren çağrı ve bayrak T012 ile statik olarak yoktur;
  süreç başlangıcındaki FPU kipi çalışma zamanında **denetlenmez** (yeni log satırı gerekirdi; statik kapı yeterli
  sayıldı).
- **Dış dünya (ilkesel: tipin dışında):** işletim sistemi, X sunucusu, Xlib/XInput2, Wayland bileşimcisi, GL/EGL/GBM sürücüsü (Mesa'nın kendi iş
  parçacıkları ve tahsisleri iddia dışı), libc.
- **9 `assume` (ilkesel: soyut tipin ATS'teki tek gerçeklemesi `assume`'dur; değişmez yazarın sorumluluğunda):**
  `NzF(s)`, `ENV_IO(k)`, `WIN_IO(k)`, `CanvasId(c)`, `BrushId(b)`, `CanvasArena(n, nb)`, `BrushArena(n)`,
  `LayerArena`, `Xi2State`; değişmezleri, neden indirgenemedikleri ve koruyan denetimler yukarıdaki "Dokuz `assume`"
  tablosundadır. Tek sahiplik araç zincirince yalnız aynı ikiliye bağlanan birimler için zorlanır; bağlanmayan
  birimdeki ikinci `assume` yalnız Python kapılarına (G03, R2, `check_ast.py`) takılır.
- **C bağlama anlamı (ilkesel: C imzası sahiplik/uzunluk taşımaz):** B001–B008 yalnız sayı, sınıf, genişlik ve yapı
  alanlarını denetler. Tekil güvenler ve sözleşmeleri `KNOWN_TRUST`'tadır: `memcpy` (`win_x11/xlib_copy.dats`; Xlib dizisi
  sayım alanı kadar geçerli), `XGetEventData` (True dönüşünde `cookie.data` `XFreeEventData`'ya dek geçerli,
  `RAW_LIVE`), `atspre_add_ptr_bsz` (`vis_addr`/`devlist_addr`: adres + 0), `atspre_ptr_is_null`/`isnot_null`
  (`*_drop_null`, `*_isnot_null`), sabit dönüşlü Xlib işlevleri (`XCloseDisplay`, `XNextEvent` → 0; `XFree`,
  `XStoreName`, `XFreeCursor`, `XPeekEvent`, `XMapWindow`, `XDefineCursor`, `XDestroyWindow` → 1; başka değer `XlibRet`),
  `calloc` (ATS ayırıcısı: sıfırlı blok), `XGetVisualInfo` (NULL ya da `XFree`'ye dek geçerli dizi; yalnız ilk öğe),
  `XCreateGC`/`XFreeGC`/`XInitImage`/`XPutImage` (`win_x11/image.dats`; `XPutImage` yalnız verilen dikdörtgeni okur),
  `XDefaultScreen`/`XRootWindow` (libX11 `Macros.c`: geçerli ekran no ve kök penceresi) ve `XResourceManagerString`
  (libX11 `Xrm.c`: `Display`'e ait, `XCloseDisplay`'e dek geçerli bellek ya da NULL; yalnız `resource_copy` (`read_ui_scale`, pencereden önce) NULL
  testinden sonra `xcopy_cstr` ile en çok n bayt kopyalar; HiDPI ölçeği `Xft.dpi` okuması, `ui/ui_scale.dats`).
  Etki iddialarının C tarafı (`sscanf`/`snprintf` yalnız verilen yere yazar …)
  `EFFECT_CLAIMS` notlarındadır. XI2 dizi uzunlukları X sunucusunun bildirdiğine güvenir (`*_try` ile aralığa alınır).
  `sscanf` biçim dizeleri G18f dışındadır.
- **Float sonuçlarının libmypaint'e denkliği (ilkesel: float değerleri ATS statiğinde yok):** kanıtlı değildir;
  altın izlerle (`tests/engine`, `tests/canvas`, `tests/ui`) sabitlenir ve `tests/refdiff` ile gerçek libmypaint
  1.6.1'e karşı ölçülür. Sapmalar `tests/refdiff/expected.txt`'te sebep koduyla belgelidir; kalanlar kesinlik,
  üreteç, geçersiz girdi ya da uygulanmamış ayar farkıdır (kodların tanımı dosyanın başında). Bulunan tek gerçek davranış farkı
  (`opaque_clamped`, `opaque_multiply <= 0` iken çarpanı 1 alıyordu) libmypaint ile eşitlendi (2026-12-14). Fırça tablolarındaki float
  değerler veridir.
- **Kapanmayan matematik ispatları (Faz 14, 2026-12-14):** MPFR'ın kendisi (tam sayım ispatlarının referansı).
  `fm_hypotf` doğru yuvarlaması ve `powf_unit`'in genel kolu (sadık, < 1 ulp; CORE-MATH hızlı yol sınırlarına dayanan el
  argümanı) yalnız MPFR testiyle sınanır: CBMC'de double çarpımı + tam denetim 1200–3000 sn'de bitmedi. `fm_fmodf`
  kesinliği adım lemmalarıyla kanıtlı, lemmaları zincirleyen tümevarım el argümanıdır (`tests/proofs/fmath_fmod.c`). `tests/proofs/ASSUMPTIONS.md` "Kanıtlanmayanlar" bölümündekiler de açıktır (
  `catmull(1)` ulp sınırı, CPU arka ucunda `right_of`un tekdüzeliği (yazılı ispat; CBMC 1500 sn'de bitmedi), XI2 aygıt taraması (testle sınanan: `xi2_harness` 72 iddia; CBMC adım lemmaları da bellek aşımı / zaman aşımı), `xi2_raw` genel `mask_len`'de lemmaları zincirleyen tümevarım el argümanı). Float → tamsayı / GL zincirlerinin envanteri ve koruyan ispat/tip tablosu `ASSUMPTIONS.md` sonundadır.
- **Çalışma zamanı özellikleri (ilkesel: canlılık ATS2 tipinde ifade edilemez):** `app_drive`'ın canlılığı ve
  kullanıcı çıkınca sonlanması yalnız duman testleriyle sınanır. Yığın sınırı (T008) araç çıktısıdır: dış kütüphane
  yığını, ThinLTO birimler arası satır içi açma ve süreç başlangıcı sayılmaz. T006/T009/T010/T011 ada dayalı çağrı
  grafiği kanıtıdır: dolaylı çağrı kenar değildir (`main`'den erişilen dolaylı çağrı 0 olduğu T008'de denetlenir).
  Okuma hatasında satırların geri alınması yüklemenin taze `ui_state_new` durumunda yapıldığı varsayımına dayanır
  (`run_app` sırası; tipte değil).
- **Test kapsamının sınırı (ilkesel):** testler sınanan girdiler için sonuç verir. Satır kapsamı ölçülmedi (Faz 11.3:
  kabukta `llvm-profdata`/`llvm-cov` yok). İki log şablonu gerekçeli ulaşılamazdır (`check_log_inventory.py`).
- **Kapılar sezgiseldir:** `check_rules.py` regex + sözcük çözümleyici, `check_ast.py` patsopt AST'si,
  `check_c_bindings.py`/`check_tailcall.py` clang JSON AST'si ve üretilen C metni; kaçırdıkları olabilir (mutasyon
  taraması yalnız her kuralın en az bir vakada ateşlediğini gösterir). Paranoyak denetçi engelleyici değildir; üretilen
  C `-Werror` ile derlenmez.

### Nihai iddia

> `src/` tam ATS2'dir. Her fonksiyon bir etki kümesi taşır ve tip denetleyici saf çekirdeğin G/Ç
> yapmadığını, sonlandığını, istisna atmadığını, tamsayı işlemlerinin taşmadığını, dizinlerin sınırda
> kaldığını ve kaynakların tam bir kez bırakıldığını kanıtlar. Float bölenlerin sıfır olmadığı, float→int
> dönüşümlerinin tanımlı olduğu ve adlandırılmış çekirdek sözleşmeleri CBMC ile üretilen C üzerinde
> kanıtlıdır. Güvenilen taban yukarıdaki "Hâlâ güvenilen" listesidir.

"Float sonuçları doğrudur" ya da "program hatasızdır" bu iddianın parçası **değildir**; "matematiksel olarak mükemmel"
de denemez.
