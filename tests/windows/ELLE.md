# Gerçek Windows'ta elle deneme

`tests/windows/e2e.py` programı wine'da sınar. Aşağıdakiler wine'da denenemez ya da orada farklı davranır; Windows 10 ve 11'de elle
denenir. Her adım hem CPU hem DirectX sürümüyle yapılır.

Programı komut satırından, hata satırları dosyaya düşecek biçimde başlat: `minepaint.exe 2> hata.txt`. Aksi yazmıyorsa `hata.txt` boş
kalmalı.

| # | Adım | Beklenen |
|---|------|----------|
| 1 | Programı çift tıklayarak aç, çiz, kapatma düğmesiyle kapat, yeniden aç. | Pencere hemen gelir, titreme yok; renk, fırça ve ayarlar aynı. |
| 2 | Kalemle hafiften serte bastırarak tek çizgi çek. | Çizgi basınçla kalınlaşır ya da koyulaşır; ilk değişte leke yok. |
| 3 | Kalemi çok hızlı oynatarak daire çiz. | Köşeli değil, yuvarlak; eksik parça yok. |
| 4 | Kalemi ters çevirip silgi ucuyla çiz; sonra normal ucuyla. | Silgi ucu siler, normal uç yeniden boyar. |
| 5 | Çizerken kalemi tabletin alanından çıkar, geri dön. | Çizgi orada biter; dönüşte kendiliğinden çizmez. |
| 6 | Kalemi basılı tut; uzun basma halkası, sağ tık menüsü ya da kaydırma hareketi çıkıyor mu bak. | Hiçbiri çıkmaz. |
| 7 | Kalemden sonra fareyle, fareden sonra kalemle çiz. | İkisi de çalışır; bir hareket iki kez çizilmez. |
| 8 | Ekran ölçeğini %150, sonra %200 yap; programı her seferinde yeniden aç. | Yazılar net (bulanık değil), arayüz büyür, imleç ile çizginin yeri aynı. |
| 9 | Ölçekleri farklı iki ekran arasında pencereyi taşı, ikisinde de çiz. | Görüntü net, imleç ile çizgi aynı yerde. Arayüzün ölçeği açıldığı ekranınki kalır. |
| 10 | Pencereyi kenarından hızlıca küçült ve büyüt; ekrana sığdır, geri al; Win+Sol, Win+Sağ. | Siyah şerit ya da bozuk görüntü kalmaz, çizim yerinde durur. |
| 11 | Simge durumuna küçült, 10 saniye bekle, geri getir. | Görüntü tam gelir; simge durumundayken işlemci kullanımı sıfıra yakın. |
| 12 | Boşluğu basılı tutup Alt+Tab ile çık, boşluğu öteki programda bırak, dön ve sol tuşla çiz. | Kaydırmaz, çizer. (wine bunu ayırt edemiyor: bırakılan tuşu kendisi bildiriyor.) |
| 13 | Çizerken Alt+Tab yap, sonra dön. | Çizgi orada biter, dönünce fare basılı sayılmaz. |
| 14 | Alt'a, F10'a bas; sonra çiz. | Program donmaz. |
| 15 | Çizim açıkken bilgisayarı uyut, uyandır. | Görüntü ve çizim yerinde, çizmeye devam edilir. |
| 16 | Win+Ctrl+Shift+B (ekran kartı sürücüsünü sıfırlar). | Ekran bir an kararır. CPU sürümü kapanmaz, görüntü geri gelir. DirectX sürümünde ekran kartındaki resim kaybolabilir: o zaman `hata.txt`'ye `device_lost` satırı düşer ve program kendiliğinden düzgün kapanır (ayarlar kaydedilir); donup kalması ya da çökmesi hatadır. |
| 17 | Uzak masaüstüyle bağlan, çiz, bağlantıyı kes, yerelde devam et. | 16 ile aynı. |
| 18 | Adında Türkçe harf olan bir kullanıcıyla (ör. `Çağrı Işık`) aç, ayar değiştir, kapat, aç. | `%APPDATA%\MinePaint\session.conf` oluşur, ayarlar geri gelir. |
| 19 | Türkçe Q klavyeyle Ctrl+Z, Ctrl+Shift+Z ve hex alanına `1a2b3c`. | Geri alır, yineler, alan yazılanı gösterir. |
| 20 | Program açıkken Windows oturumunu kapat. | "Bu uygulama engelliyor" uyarısı çıkmaz. Yeniden açınca son ayar değişiklikleri yerindedir. Kapanıştan başka bir program yüzünden vazgeçilirse program açık kalır ve resim yerinde durur. |

Hata bulursan adım numarası, Windows sürümü (`winver`), ekran kartı ve `hata.txt` yeterli.
