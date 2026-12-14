# Kanitlarin dayandigi varsayimlar (tests/proofs)

Tek liste. Bir kanit asagidakiler dogruysa gecerlidir; hicbiri burada kanitlanmaz. Sinirlar (`[SINIR: ...]`) her kanitin
`proofs.list` satirindadir. Tip degismezleri (`MP_ASSUME_TYPE`) ATS imzasindan gelir, bu listede degildir.

| Ad | Varsayim | Kullanan |
|---|---|---|
| ARAC | CBMC'nin C/IEEE-754 modeli, patsopt'un C uretimi; `memcpy`/`strncpy` CBMC modeli | hepsi |
| MALLOC | Harness'in `malloc`'u NULL donmez (`__CPROVER_assume(p != NULL)`) | `x11.*` |
| SSCANF | Donus -1 ya da 0..k (k = bicimdeki donusum); yalniz ilk n cikti yazilir; k <= 4, bicim <= 31 bayt | `p3.session_*` |
| X-BUTTON | `xbutton.button` CARD8 (<= 255) | `x11.event_readers` |
| X-ATOM | ClientMessage `data.l[0]` CARD32 ([0, 2^32-1]) | `x11.event_readers` |
| X-KEYSYM | `XLookupKeysym` yalniz sonuc dondurur, olayi degistirmez | `x11.event_readers` |
| X-VALUATOR | `mask` `mask_len` bayt; `values`/`raw_values` NULL ya da popcount(maske) double | `x11.xi2_raw` |
| X-WINDOW | Xlib/GLX pencere kurulum islevleri belgelenmis sozlesmeleriyle (`x11_window.c` modelleri) | `x11.event_adapters` |
| X-SCREEN | `XDefaultScreen` gecerli ekran no, `XRootWindow` onun kok penceresi (libX11 Macros.c; B010 `KNOWN_TRUST`) | `window/window.dats` (CBMC kapsami yok) |
| XI2-SETUP | Uzanti ve surum sorgusu basarili, `XIQueryDevice` NULL (`x11.c` modelleri) | `x11.xi2_setup` |

`session.c`'deki `n < k` / `n == k` varsayimlari dis sozlesme degil alan bolmesidir (bes parca birlikte butun alani orter).
`x11.event_readers` `--conversion-check` olmadan kosar.

## Kanitlanmayanlar (BEKLIYOR)
- `eval_segment` aralik siniri ve `catmull(1)` K ulp siniri: kanitli olan yalniz "NaN degil" ve "sonlu, fark <= 64 M".
  `eval_segment`'i ispatlanabilir t-bicimine (t = (x - x0) / (x1 - x0) kirpilmis, y0 + t (y1 - y0)) cevirmek denendi
  (2026-12-14): libmypaint'e esit deger 414314 -> 378870, ncr exact-disi bolum 99 -> 131; mevcut formul libmypaint'in
  formuluyle ayni oldugu icin birakildi (catmull madde 2 kullanici karariyla yapilmiyor).
- `x11.xi2_devices`, `x11.xi2_label`: XI2 aygit taramasi, etiket tamponu NUL'u, listenin tek kez birakilmasi (CBMC bellek asimi).
- `x11.xi2_raw` yalniz `mask_len` 0 ve 1 (maske NULL dahil); [2, 262140] kanitsiz.
- `app_drive`'in canliligi ve kullanici cikinca durmasi: ilkesel olarak tipte ifade edilemez (SKILL.md "Hala guvenilen",
  Calisma zamani maddesi; duman testleri). `app_step`'in kendisi BEKLIYOR degildir: toplam (etkisi `!ntm` icermez,
  `patsopt -tc` sonlanmayi ister), cagri cizgesinde ozyinelemesiz (T001) ve tahsissiz (T006 koku); davranisi tests/app
  altin iziyle sabit.
- `fm_hypotf` sonlu kolun dogru yuvarlamasi ve `powf_unit` genel kolu (NaN'sizlik, sadiklik < 1 ulp): CBMC'de bitmedi
  (double carpimi + tam tamsayi denetimi 1200-3000 sn); MPFR testiyle sinanan (tests/fmath). `fm_fmodf`: adim lemmalari
  kanitli (fmath.fmod_*), lemmalari zincirleyen tumevarim el argumanidir.
