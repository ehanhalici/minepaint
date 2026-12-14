---
name: davranis-koruyan-sadelestirme
description: Calisan ama okunamaz hale gelmis kodu (AI'in tekrar tekrar yazdigi kopyalar, eklenip cikarilan ozelliklerden kalan artiklar, derin if merdivenleri, gereksiz soyutlamalar) davranisi degistirmeden kademeli sadelestirme yontemi. Kullanici "sadelestir", "temizle", "refactor", "kopya kodu birlestir", "olu kodu sil", "okunur hale getir", "simplify", "cleanup" dediginde ya da bir ozellik turu bittikten sonra sadelestirme oturumu acildiginda kullan. Yeniden yazma degil; once davranisi kilitle, sonra kucuk adimlarla sil.
---

# Davranışı koruyan sadeleştirme

Temel fikir: **önce davranışı kilitle, sonra kodu serbestçe sadeleştir, en sonda kilidin hâlâ tuttuğunu göster.**
Testleri ve emeği oturmuş kodu sıfırdan yazmak pahalıdır ve yeni hatalar getirir. Sadeleştirme, yeniden yazma değil,
kademeli budamadır.

Değişmez kurallar (bu skill etkinken):

- **Yeni özellik yok.** Davranış değişikliği gerekiyorsa sadeleştirmeyi durdur, kullanıcıya ayrı iş olarak öner.
- **Kilit testleri ve altın izler değişmez.** Bir altın iz değişiyorsa ya adım yanlıştır ya da gizli bir davranış
  değişikliği vardır: adımı geri al ya da farkı açıklayıp kullanıcıya sor. Altın dosyayı "geçsin diye" yeniden
  üretme.
- **Ekleme değil silme.** Bir sadeleştirme commit'inde eklenen satır sayısı silinenden az olmalı (diff bütçesi).
  Yeni soyutlama katmanı yalnız birden çok kopyayı gerçekten tek yere indiriyorsa eklenir.
- **Kanıt rapor değil, yeşil test ve okunan diff'tir.** "Sadeleştirdim" demek yetmez; her adımın diff'i tamamen
  okunur, testler koşulur, sonuç çıktısıyla gösterilir.

## 1. Davranışı kilitle (sadeleştirmeden ÖNCE)

Önce mevcut testlerin ne kadarını kilitlediğine bak. Yetmiyorsa ilk iş kilit eklemektir; kilit olmadan
sadeleştirmeye başlama.

- **Karakterizasyon testi / altın iz (approval, snapshot):** kodun bugün ne ürettiğini "doğru mu" diye sormadan
  kaydet. Çıktı ya dosyada tutulur ya da satır sayısı + SHA-256 özeti saklanır (büyük izler için). Her koşuda yeni
  çıktı bayt bayt karşılaştırılır.
  - Araçlar: ApprovalTests (çoğu dil), Jest snapshot, pytest-snapshot / syrupy, insta (Rust).
  - İz deterministik olmalı: rastgele tohum, saat, dosya sırası, adres/ID'ler sabitlenir ya da izden çıkarılır.
  - Sınırı: altın iz "eskisiyle aynı" olduğunu kanıtlar, "doğru" olduğunu değil. Kayıttaki hata da kilitlenir.
- **Fark testi (differential testing):** aynı girdileri hem sadeleştirilmiş sürüme hem önceki commit'e (ya da bir
  referans uygulamaya) ver, çıktıları birebir karşılaştır. Önceki sürüm `git worktree add` ile yan dizinde
  derlenebilir.
- **Özellik tabanlı test (property-based):** tekil örnekler yerine değişmez kurallar yaz ("kaydet sonra yükle =
  aynı", "sıralama uzunluğu korur", "yeni_f(x) == eski_f(x)") ve binlerce rastgele girdide dene. Uç durumları
  altın izden iyi yakalar.
  - Araçlar: Hypothesis (Python), fast-check (JS/TS), proptest / quickcheck (Rust), jqwik (Java).

## 2. Kilidin sağlamlığını doğrula

- **Mutasyon testi:** kodu bilerek bozar (`>` yerine `>=`, satır silme, sabit değiştirme) ve testlerin bunu
  yakalayıp yakalamadığını ölçer. Yakalanmayan mutant = o satırı hiçbir test kilitlemiyor. AI'ın yazdığı "her durumda
  geçen" yüzeysel testleri açığa çıkarır.
  - Araçlar: mutmut / cosmic-ray (Python), Stryker (JS/TS/C#), cargo-mutants (Rust), PIT (Java).
  - Hepsini koşmak pahalıysa yalnız sadeleştirilecek dosyalara uygula.
- Kilitlenmeyen bir bölgeyi sadeleştirmeden önce o bölgeye test ekle.

## 3. Sorunlu yerleri ölç ve bul

Neyi sadeleştireceğine sezgiyle değil ölçümle karar ver.

- **Kopya kod:** jscpd (dilden bağımsız), PMD CPD, `pylint --enable=duplicate-code`. Birebir kopyalar kadar
  "neredeyse aynı" bloklar da aday: tek bir parametre farkıyla iki kez yazılmış fonksiyonlar.
- **Ölü kod ve artıklar** (eklenip çıkarılan özelliklerden kalanlar): kullanılmayan fonksiyon, import, parametre,
  sabit, yapılandırma bayrağı, hiç alınmayan dal.
  - Araçlar: vulture (Python), knip / ts-prune (TS), `deadcode` / `staticcheck` (Go), `cargo udeps` + derleyici
    unused uyarıları, coverage raporunda hiç çalışmayan satırlar.
  - Silmeden önce `grep -rn` ile yansıma, dize ile çağırma, dış API ya da test dışı tüketici olmadığını doğrula.
- **Karmaşıklık:** fonksiyon başına satır/ifade sayısı, parametre sayısı, `if/else` iç içe derinliği (≤ 2 iyi bir
  hedef), bool bayrak parametreleri, okunmayan dönüş değerleri.
  - Araçlar: lizard (çoğu dil), radon (Python), ESLint `complexity`/`max-depth`/`max-params`, gerekirse küçük bir
    AST betiği.
- **Mimari sınırlar:** saf hesap ile G/Ç'nin (dosya, ağ, ekran, saat) karıştığı fonksiyonlar, modül sınırını
  delen importlar. Bunlar ayrıştırılınca kod hem kısalır hem test edilebilir olur.
- **Geçmişte gidip gelme:** `git log -S'sembol_adi' --oneline` bir sembolün eklendiği ve silindiği commit'leri
  listeler; "ekledim, çıkardım, yarısı kaldı" izleri böyle bulunur. `git log -G'regex'` değişen satırları arar.
- **Yapısal diff:** satır kaymalarını ve taşınan fonksiyonları net görmek için Difftastic (`difft`), Mergiraf ya da
  GumTree tabanlı AST diff. Büyük taşıma adımlarında davranışın değişmediğini gözle okumayı kolaylaştırır.

## 4. Kötüleşmeyi durdur: cırcır (ratchet)

Ölçüm tek başına yetmez; bir sonraki oturum yeniden şişirir.

- Sayılabilir metrikleri (kopya satır sayısı, ölü sembol sayısı, eşiği aşan fonksiyon sayısı, derin `if` sayısı,
  bool bayrak sayısı) bir dosyada tut (ör. `ratchet.toml`, modül başına).
- Kontrol kapısı (CI ya da `verify` betiği) her değişiklikte yeniden sayar: **sayı yalnız düşebilir ya da aynı
  kalabilir**; artıran değişiklik reddedilir. Düşünce dosya yeni değere güncellenir (dondurma).
- Hile yok: sayacı düşürmek için kodu aracın göremeyeceği biçime sokmak (ör. kopyayı dizeye gömmek, uyarıyı
  bastırmak) sadeleştirme değildir.
- Böylece eski karmaşayı tek seferde düzeltmek gerekmez; yalnız daha kötüye gitmesi imkânsızlaşır.

## 5. Çalışma düzeni (AI ile)

1. **Ayrı aşamalar:** önce "çalışsın" oturumu (özellik). Sonra ayrı "yalnız sadeleştir" oturumu; bu skill'in
   kuralları geçerli.
2. **Küçük adım, adım başına commit:** her adım tek bir iş yapar:
   - bir kopyayı tek fonksiyonda birleştir;
   - erken dönüşle (`guard clause`) derin `if`'i sığlaştır;
   - iki dalı aynı olan koşulu kaldır;
   - ölü dal / kullanılmayan parametre / okunmayan dönüş değeri sil;
   - bool bayrak parametresini iki adlı fonksiyona ya da bir enum'a çevir;
   - tek kullanımlık, hiçbir şeyi sadeleştirmeyen soyutlamayı içeri göm (inline).

   Her adımdan sonra testler ve altın izler koşulur; kırmızıysa yalnız o adım geri alınır.
3. **Diff bütçesi:** sadeleştirme commit'inde `git diff --stat` eklenen < silinen olmalı. Değilse adımın gerekçesi
   commit mesajında yazılır.
4. **Diff'i tamamen oku:** her adımın diff'i baştan sona okunur; yapısal diff taşımaları kolaylaştırır.
5. **Performansa dikkat:** sıcak yolda (sık çağrılan döngüler) "daha okunur" bir değişiklik yeni ayırma, kopya ya da
   dal getiriyorsa önce ölç; yavaşlama açıklanamıyorsa adımı geri al.
6. **Sonda rapor:** yapılan adımlar, ratchet sayılarının önce/sonra değerleri, kilitlenemediği için dokunulmayan
   yerler ve kullanıcı kararı gereken davranış farkları.

## Pratik başlangıç sırası (yeni bir projede)

1. Altın iz / karakterizasyon testlerini kur ve sabitle.
2. Kopya ve ölü kod ölçümlerini kur; ardından ratchet dosyasını devreye al.
3. Her özellik turundan sonra küçük adımlı, diff bütçeli "yalnız sadeleştirme" oturumu yap.
4. Mutasyon ve özellik tabanlı testleri kritik modüllere kademeli ekle.

## MinePaint'te karşılıkları

Bu projede yöntemlerin çoğu zaten kurulu; yeni araç eklemeden önce bunları kullan. Kurallar
`.agents/skills/ats2-safety-guarantees/SKILL.md` ile birlikte geçerlidir (o skill'in kuralları önceliklidir).

| Yöntem | MinePaint'teki karşılığı |
|---|---|
| Altın iz | `tests/engine`, `tests/canvas`, `tests/ui`, `tests/app` (`golden.txt`: satır sayısı + SHA-256) |
| Fark testi | `tests/refdiff` (gerçek libmypaint 1.6.1'e karşı; sapmalar `expected.txt`'te sebep koduyla), `tests/history` (C referans modeli), motor izinin gcc/clang çapraz derlemesi |
| Özellik / kesin kanıt | `patsopt -tc` (tip denetleyici) ve `tests/proofs` (CBMC; `proofs.list`) |
| Mutasyon testi | `scripts/gate_mutation.py` (kapıların her kuralı; `verify.sh` dışında, ~5 dk) |
| Ölü kod | çağıranı olmayan sembol için `grep -rn` (src, tests, scripts); `check_tailcall` çağrı grafiği |
| Karmaşıklık | `scripts/check_paranoid.py` (PX46 `if` derinliği, PX47 bool bayrak, PX38 sessiz varsayılan) |
| Cırcır | `scripts/check_counters.py` + `scripts/counters.toml` (sekiz sayaç, `kopya_pencere` dahil; yalnız iner, düşünce `--freeze`) |
| Kapı | `scripts/verify.sh` (varsayılan `--strict`) ve commit öncesi tüm ispatlar |

Ek kurallar: günlük (log) metni değişmez; sıcak yola ölçülmeden ayırma, kopya ya da dal eklenmez; `$UN`, castfn,
praxi, yeni `assume` ve yeni C mantığı yoktur; altın iz değişiyorsa adım geri alınır ya da fark kullanıcıya sorulur.
