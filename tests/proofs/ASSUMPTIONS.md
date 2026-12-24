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
| X-FOCUS | Pencere maskesinde `FocusChangeMask` varken X sunucusu odak kaybinda `FocusOut` (yalniz `type` okunur) gonderir; odak kaybindan sonra gelmeyen ButtonRelease/KeyRelease yerine o olay bosluk ve basili tuslari birakir (Xlib/X11 protokolu; ozel C mantigi yok) | `x11.event_readers` (`XK_FOCUSOUT` turu), `window/step_pure.dats` `on_focus_out` (tests/app) |
| X-KEYSYM | `XLookupKeysym` yalniz sonuc dondurur, olayi degistirmez | `x11.event_readers` |
| X-VALUATOR | `mask` `mask_len` bayt; `values`/`raw_values` NULL ya da popcount(maske) double | `x11.xi2_raw` |
| X-WINDOW | Xlib/GLX pencere kurulum islevleri belgelenmis sozlesmeleriyle (`x11_window.c` modelleri) | `x11.event_adapters` |
| W32-ENDSESSION | Windows oturumu kapatmadan once WM_QUERYENDSESSION sorar ve WM_ENDSESSION'i ancak pencerenin is parcacigi kuyruga bakarken dagitir. Haber okununca kuyruga bakilmaz ve ayarlar yazilir (`w32.msg_kind`, `app.save_request`); WM_ENDSESSION haberden ONCE, ayni PeekMessageW icinde gelirse kayit Windows'un sureci bitirmesiyle yarisir (dosya yine bozulmaz: yerine koyma atomiktir) | `win_win32/win32_events.dats` `msg_pump`; `tests/windows/e2e.py` `oturum_sorusu` |
| GLX-SIZE | OpenGL surucusu pencerenin arka tamponunu en gec, boyut degistikten sonraki ilk `glXSwapBuffers`'ta yeni boya gecirir; o ana dek tampon eski boyda kalabilir (Mesa yazilim cizimi ve AMD'de olculdu: ilk karede kalir). Pencere yoneticisi boyutu kare ortasinda degistirirse kopya en cok bir karelik bozuk olabilir: program degisikligi sonraki karede ogrenir | `app.dock_surface`, `app.dock_plan` (karar); surucunun kendisi `tests/x11/gl_resize.py` ile sinanir |
| X-SCREEN | `XDefaultScreen` gecerli ekran no, `XRootWindow` onun kok penceresi (libX11 Macros.c; B010 `KNOWN_TRUST`) | `win_x11/x11_window.dats` (CBMC kapsami yok) |
| X-XRM | `XResourceManagerString` Display'e ait NUL'lu dizge ya da NULL dondurur (XCloseDisplay'e dek gecerli, cagiran birakmaz); `xcopy_cstr` en cok n bayt kopyalar (libX11 Xrm.c; B010 `KNOWN_TRUST`) | `win_x11/x11_window.dats` `resource_copy` (`read_ui_scale`); ayristirici `p3.ui_scale_*` Text(n) tamponu uzerinde (CBMC dizgeyi kendisi uretir) |
| XI2-SETUP | Uzanti ve surum sorgusu basarili, `XIQueryDevice` NULL (`x11.c` modelleri) | `x11.xi2_setup` |
| OS-POSIX | `clock_gettime`, `nanosleep`, `fopen`, `fflush`, `fsync`, `fclose`, `rename`, `mkdir`, `unlink` POSIX sozlesmesiyle davranir: 0 donen `fsync` veriyi diske indirmistir, `rename` atomiktir ve var olanin uzerine yazar | `src/os_posix/posix.sats` (`FILE_SYNCED`, `FILE_CLOSED`); saf hesaplar `os.*` |
| WL-WIRE | Wayland bilesimcisi protokole uyar; uymayan mesaj (boy, dizge, dizi, bilinmeyen nesne) sinirda tipli hatayla baglantiyi bitirir, uyan her mesaj ispatta keyfidir | `wl.on_*`, `wl.step` (varsayim gerekmez: baytlar keyfi) |
| WL-FILE | `wl_keyboard.keymap` ve `zwp_linux_dmabuf_feedback_v1.format_table` ile gelen dosya, boyu `fstat` ile olculdukten sonra okunurken kisaltilmaz (kisaltilirsa okuma SIGBUS verir). Bildirilenden kisa gelen dosya bu varsayima girmez: tipli rettir (`FILE_SIZE`) | `src/win_wl/pump.dats` `file_map` (CBMC kapsami yok) |
| WL-POSIX | `socket`, `sendmsg`, `recvmsg`, `mmap`, `posix_fallocate`, `fstat`, `open` POSIX sozlesmesiyle davranir; donus degerleri tipli siniflanir | `src/win_wl/{sock,shm}.dats`, `src/surf_gl_wl/surf_gl_wl.dats` |
| EGL-GBM | EGL 1.5 ve GBM islevleri belgelenmis sozlesmeleriyle: kurucu NULL ya da gecerli tutamac dondurur, `eglMakeCurrent` basarisizsa onceki yuzey yururlukte kalir, kilitli kare birakilana dek yeniden yazilmaz | `src/surf_gl_wl/{egl,gbm}.sats` gorunumleri |
| W32-PROC | Pencere işlevi yalnız kendi iş parçacığımızda, bir Win32 çağrısının içinden çağrılır; `LPARAM` `WM_GETMINMAXINFO`'da yazılabilir bir `MINMAXINFO`'nun, `WM_DPICHANGED`'de bir `RECT`'in adresidir. x64 çağrı kuralında işaretçi ve 64 bit tamsayı aynı yazmaçtadır (`WNDPROC`'un `LPARAM`'ı ATS'te işaretçidir) | `src/win_win32/{win32.sats,proc.dats}`; `w32.proc` hangi iletinin hangi kola gittiğini ispatlar |
| W32-API | `src/win_win32/win32.sats`'taki user32/kernel32 işlevleri belgelenmiş sözleşmeleriyle davranır (`scripts/check_win32.py` satırları); `GetPointerPenInfoHistory` diziye en çok `*count` öge yazar, en yenisi baştadır. wine64 11'de `GetPointerPenInfo` boştur: kalem gerçek aygıtla denenmemiştir | `src/win_win32/win32_events.dats`; verdikleri her değer `w32.*` ispatlarında keyfidir |
| OS-WIN | `src/os_win/win.sats`'taki kernel32/ucrt işlevleri belgelenmiş sözleşmeleriyle davranır: başarılı `_commit` veriyi diske indirmiştir, `MoveFileExW(REPLACE_EXISTING)` var olanın yerine geçer ya da eskisini bırakır, `MultiByteToWideChar` sınırdan çok yazmaz. Saatin aynı saniye içinde azalmaması, kesir bölmesinin IEEE 754 doğru yuvarlamasına dayanır; ispatlı değildir, 10 MHz'te taranır (`tests/os/ticks.dats`) | `src/os_win/*.dats`; `os_win.*` (`os_win.clock_mono`'nun sınırı) |
| GDI | `GetDC` NULL ya da o pencerenin bağlamını döndürür; `SetDIBitsToDevice` başlıkta yazandan çok piksel okumaz | `src/surf_cpu_win32/gdi.sats`; saf hesaplar `gdi.*` |
| DX | Direct3D 11 / DXGI yöntemleri belgelenmiş sözleşmeleriyle davranır: `SUCCEEDED` <-> çıkış yerinde nesne; başarılı `Map` istenen boyda yazılabilir bellek verir ve `Unmap`'e dek geçerlidir; `D3D11_MAP_WRITE_NO_OVERWRITE` ile yazılmamış yere yazmak ekran kartıyla yarışmaz; `Release` tek başvuruyu düşürür. HLSL metnini `d3dcompiler_47.dll` derler; metnin anlamı ispatın dışındadır, kareler sınanır (`tests/windows/gfx_run.sh`) | `src/gfx_dx/d3d.sats`, `src/surf_dx_win32/dxgi.sats` görünümleri; saf hesaplar `dx.*` |

`session.c`'deki `n < k` / `n == k` varsayimlari dis sozlesme degil alan bolmesidir (bes parca birlikte butun alani orter).
`x11.event_readers` `--conversion-check` olmadan kosar.

## Kanitlanmayanlar (BEKLIYOR)
- `catmull(1)` K ulp siniri: kanitli olan yalniz "sonlu, fark <= 64 M" (catmull madde 2 kullanici karariyla yapilmiyor).
  `eval_segment` aralik siniri artik BEKLIYOR degildir (2026-12-14, kullanici karari: libmypaint denkligi kisit degil):
  t-bicimine cevrildi (t = (x - x0) / (x1 - x0) [0, 1]'e kirpilir; t < 1/2 iken y0 + t (y1 - y0), degilse
  y1 - (1 - t) (y1 - y0)) ve `k.eval_segment_between` (sonuc NaN degil, TAM [min y, max y]; alan x NaN degil,
  |x0|,|x1|,|y| <= 2^126) tek kosuda 41 s'de gecti; `k.eval_segment_ends` (uclar tam) da gecti. Davranis farki: egri uclarinin disinda dogrusal uzatma yerine uc deger. refdiff libmypaint'e esit deger
  414314 -> 359846, ncr exact bolum 134 -> 89 (bilgi; sebep kodu C, tests/refdiff/expected.txt).
- `x11.xi2_devices`: XI2 aygit taramasi ve listenin tek kez birakilmasi (CBMC bellek asimi; adim lemmalari da bitmedi); testle
  sinanan (scripts/xi2_tests.sh, 72 iddia). Etiket tamponu (strncpy + NUL) kanitli: `x11.xi2_label`, `x11.xi2_label_long`.
- `x11.xi2_raw` uctan uca yalniz `mask_len` 0 ve 1 (maske NULL dahil); genel `mask_len` (2 .. 262140) adim lemmalariyla
  (`x11.xi2_mask_*`), lemmalari zincirleyen tumevarim el argumanidir (tests/proofs/x11_axis_step.c).
- `app_drive`'in canliligi ve kullanici cikinca durmasi: ilkesel olarak tipte ifade edilemez (SKILL.md "Hala guvenilen",
  Calisma zamani maddesi; duman testleri). `app_step`'in kendisi BEKLIYOR degildir: toplam (etkisi `!ntm` icermez,
  `patsopt -tc` sonlanmayi ister), cagri cizgesinde ozyinelemesiz (T001) ve tahsissiz (T006 koku); davranisi tests/app
  altin iziyle sabit.
- `fm_hypotf` sonlu kolun dogru yuvarlamasi ve `powf_unit` genel kolu (NaN'sizlik, sadiklik < 1 ulp): CBMC'de bitmedi
  (double carpimi + tam tamsayi denetimi 1200-3000 sn); MPFR testiyle sinanan (tests/fmath). `fm_fmodf`: adim lemmalari
  kanitli (fmath.fmod_*), lemmalari zincirleyen tumevarim el argumanidir.
- CPU cizim arka ucu, dab cokgeni: G1 (cokgen formulu) ve G2 (atlanan piksel) geometrik yazili ispatlardir
  (tests/proofs/kern_gfx_cpu.c); sayisal adimlari makine ispatlidir. Cokgen, bagimsiz cift duyarlikli referansla da sinanir
  (tests/gfx_cpu). Ucgen kenari (eski G3) artik burada degildir: carpim 64 bit tamsayidir ve bulunan sutunun sinir oldugu
  TIPTEDIR (src/gfx_cpu/edge_pure.sats COL, col_before, col_after).
- Kosarken bellek (CPU arka ucu): "odagin halkasindaki tile bellek istemeden kurulur" degismezi (yedek >= halkadaki eksik
  tile) `src/canvas/layer.dats` uzerinden tumevarimdir ve tumevarim adimlarini zincirleyen yazili argumandir. Adimlari:
  basta odak yok, eksik 0; `layer_focus` odagi yalniz `tiles_fill` true dondurunce degistirir ve true TIPTE yedek >= istenen
  demektir (`bool(j >= n)`), false kolunda yedek azalmaz (`k <= j`); halka icindeki eksik tile icin `ring_need` = eksik sayisi
  >= 1 (TAM SAYIM, tests/gfx_cpu/cam_main.c), yani `tiles_fill` hic istek yapmadan true doner ve yedek ile eksik birlikte bir
  azalir; halka disi tile icin `ring_need` = eksik + 1. Rastgele calloc hatasiyla uctan uca da sinanir (ayni dosya).
- Geri al isaretleri (`canvas/history_pure.sats` HIST degismezi): "blok bu vurusta alindi" yaniti dogrudur. Adimlar ispatli
  (`k.stroke_holds`, `k.mark_row`; sayfa ve yuva sinirlari tipte), birlestiren tumevarim yazili arguman: tile'in vurustaki ilk
  yamasi `home`'u yazar ve o yuvanin satirlarini siler; vurus tile'dan bir sey almadiysa araliktaki hicbir yama onun degildir;
  bir yuva bir vurusta en cok bir kez alinir (halka vurusun kendi yamasini ezmez, tasar). `tests/history/run.sh` tam damga
  dizili modele karsi, `tests/gfx_cpu/memory_run.sh` gercek tuvalde bit bit sinar.
- Kurulmus tile'in pikselleri: katman defterindeki her tile'in `gfx_tile_create`'ten gectigi `src/canvas/layer.dats` LayerArena
  degismezidir (`create_tile`: once pikseller, sonra `commit_tile`), tipte degildir. CPU arka ucu yerin dolu oldugunu tipte sorar
  (`px_here`); bos yer okunamaz, islem atlanir. Geri al parcalarinda boyle bir kol yoktur: defterin her yuvasinin pikselleri
  oldugu tiptedir (canvas/past.sats).
- `calloc(3)`: NULL ya da sifirli n ogeli blok (C standardi); sifir baytli isaretci NULL'dur (POSIX). Isletim sistemi verdigi
  sayfayi yazilirken geri alabilir (Linux asiri tahsisi, OOM killer): o durumda surec isletim sistemince sonlandirilir, program
  bunu goremez. Garanti yalniz calloc'un NULL dondurdugu durum icindir.
- IEEE 754 yuvarlamasinin tekduzeligi (x <= y ve c >= 0 iken x * c <= y * c, yuvarlanmis degerlerde de): `dirty` tam sayimi
  (tests/gfx_cpu/exact_main.c) sinirdaki tek ornegin daha uzaktakileri kapsadigini bundan alir.

## Tamsayiya ya da GL'ye giden float zincirleri (Faz 15 madde 8b, 2026-12-14)
Float sonucu tamsayiya (`float_trunc_*`/`float_floor_*` tek sahip, sys/nzfloat) ya da bir `gl*` cagrisina giden her zincir ve
araligi garanti eden ispat ya da tip. GL float argumani NaN/sonsuz olsa da C tanimsiz davranisi yoktur (yalniz cizim yanlis
olur); asagidaki "testle sinanan" satirlar aralik iddiasi icindir.

| Zincir | Koruyan ispat / tip |
|---|---|
| `ui/state` `byte_of`: renk * 255 + 0.5 -> `float_trunc_sat(., 255)` | `nzf.float_trunc_sat` (her float, sonuc [0, 255]); tip `natLte(255)` |
| `canvas/stroke_pure` `step_candidate` -> `float_trunc_sat(., 101)` | `nzf.float_trunc_sat`; `k.step_count` (adim [1, 100]) |
| `canvas/history_pure` dab blok sinirlari -> `float_floor_sat(., BLOCK_PX_LIM)` | `nzf.float_floor_sat` (NaN -> ret, doyma) |
| `canvas/view_pure` `view_focus`: gorunumun ortasi / 1024 -> `float_floor_sat(., TILE_COORD_MAX)` | `nzf.float_floor_sat`; `k.view_focus` |
| `canvas/dab_pure` `tile_of` -> `float_floor_try(., TILE_PX_LIM)` | `k.tile_coord_of`, `k.calc_tile_bounds`; tip `TileCoord` |
| `sys/fmath` `exp_fast` / `log_fast` tablo indeksi -> `float_trunc_try` | `nzf.float_trunc_try`; `fm_expf`/`fm_logf` tam sayim (tests/fmath/exhaustive.txt) |
| dab rengi `glColor4f` (`dab_rgba` = `premul_of(StraightRgb, opaklik)`: tek on-carpma; yelpaze yalniz `PremulRgba` alir, karisim `BlendEq(ENC_PREMUL, TILE_ENC)`) | renk: `k.hsv_to_rgb` ([0, 1], NaN yok); opaklik (`d.opaque`, tek kaynak `compute_opaque_final`): `k.dab_opaque` (her BrushRec -> UnitF; D'de dogrusallastirma kapali kol NaN yok), `k.dab_opaque_lin` (D'de dogrusallastirma kolu [0, 1], NaN yok; powf_unit genel kolu bu baglamda uctan uca); sertlik (`dab_shape`): `k.dab_hardness` (her durum UnitF; D'de NaN yok); dort yelpaze rengi: `k.dab_plan_gl` (r, g, b, opaklik [0, 1] -> [0, 1]). [SINIR D: ureticinin okudugu ayar/durum floatlari sonlu (motor tanim kumesi; hesaplanmis ayar = mapping ciktisi, aralik siniri BEKLIYOR)] |
| dab yelpazesi `glVertex2f` (yaricap * aci tablosu) | `k.clamp_radius` ([0.2, 1000] ya da NaN girdi); tablolar tam sayim (MPFR, 76 giris) |
| dab donusumu `glTranslatef`/`glRotatef`/`glScalef` (`dab_xform`) | sx, sy: `posf_gt_test` (PosF) ve `nzf_div` tipte; konum: `k.dab_plan_gl` (GL yalniz DabDraw'da; her Dab icin DabDraw -> sonlu, \|.\| <= 2^32); `angle_deg` (`dab_angle_deg`: Dab.angle derece; \|angle\|'in 360 moduna kesin indirgemesi, isaretli): `k.dab_angle_deg` (her float aci, sinirsiz: sonlu ve (-360, 360); NaN / +-inf -> 0) + tam sayim (2^32, tests/dab_angle: isaretli fmodf(\|a\|, 360) ile bit bit, NaN / +-inf -> +0); `rotate` <-> angle_deg != 0: `k.dab_plan_gl` (her Dab) |
| karo `glOrtho` (`tile_ortho_of`) ve karo dortgeni `glTexCoord2f`/`glVertex2f` (`tile_draw_plan`) | tip `TileCoord` (tamsayi, `int2float_exact`); uc cerceve (dunya `WorldPt`, tile FBO `FboPt`, doku `TexCoord`; sys/units.sats) tek `tile_frame` / `world_to_fbo` / `fbo_to_tex`'ten: `k.tile_partition` (cerceve kesin, komsular tam 1024, her dunya noktasi floor(v/1024) tile'inda: tile'lar duzlemi bolusturur) ve `k.tile_fbo_frame` (ortografi = world_to_fbo, dortgen = cerceve, doku koseleri tam (0,1)/(1,0), komsu kenarlar bit bit; tile icindeki nokta FBO'da [0,1024]^2); ikisi de gecti; dab_blocks ayni world_to_fbo'yu kullanir (tip: `disk_blocks(FboPt, r)`, tests/negative/dab_blocks_world_y.dats) |
| tuval `glTranslatef(cam)`/`glScalef(zoom)` | `k.wheel_zoom`, `k.view_finite` (kamera sonlu; [SINIR: 1e30]) |
| `glViewport` (tuval ve pencere) | `p3.screen_extent_try_*`, `p3.screen_pos_try_*` (tamsayi araligi) |
| pencere `glOrtho(ortho_w, ortho_h)` | tip: pencere boyutu tamsayi (`i2d`, kesin) |
| tuval arka plani `glClearColor` | alti bg_* alani [0, 1] tumevarimi, yazicilar: ilk deger literal; `hsv_to_rgb` (`k.hsv_to_rgb`; girdiler unit_range denetimli, `k.bg_hsv_drag` ya da mevcut alan); `rgb_of_hex` (`k.bg_rgb_of_hex`); `rgb_to_hsv` (`k.rgb_to_hsv`). Yazici listesi kod okumasi (tests/proofs/ui_bg.c basligi) |
| UI `glColor*`/`glVertex2f` (`gfx_gl/gl_ui`, sahne komutlari; yazi parcalari `ui/text_art` uretilmis tablolarindan) | konumlar mantiksal `LogLocal`/`LogPos`/`LogExtent` kayitlari (fiziksel konum arayuze tipce verilemez; pencere boyutu tavanla `k.scale_cover_extent`) ve `LocalPx`/`ScreenPos` tamsayi (kesin donusum); renkler tema literalleri ve `k.hsv_to_rgb` (`Rgb`/`Hsv` etiketli kayitlar); SV kutusu iki katman (beyaz -> ton yatay, ustune alfa 0 -> 1 siyah): her pikselde HSV degeri 1/255 icinde (tests/ui layout_test sv_colour yazilim rasterlayicisi); `k.track_sv`; geri kalan testle sinanan (tests/ui altin izi) |

## Kabul edilmis eksikler (anlam denetimi, 2026-12-15)
Motorun bilerek uygulamadigi ve kendi fazini bekleyen davranislar. Ayar ve girdi duzeyindekiler `scripts/check_settings.py`
tablolarindadir (SUPPORT "eksik", INPUT_GAPS); kapi, katalogun kurdugu ama motorun okumadigi her ayarin ve hesaplanmayan her
girdinin bu listede gerekceyle durmasini zorlar.
- E2 silgi ayari (`eraser`): okunmuyor; silme yalniz 3. dugmeyle (`DrawErase`). Silgi fircalari sol dugmede renk boyar.
  Gereken: `Dab.erase: UnitF`, kismi silme icin sabit alfali karisim.
- E3 leke (`smudge*`, `paint_mode`): tuvalden geri okuma yolu yok; leke fircalari opak kullanici rengi boyar. PİGMENT
  kaydiricisi `paint_mode`'a bagli; motor okumadigi icin kenar cubugunda gizli (E7, kullanici karari 2026-12-15;
  ui/slider_id.sats SLIDER_ROWS; ayrinti ve pigment fazi plani doc/yapilacaklar/pigment-spektral-karisim.md).
- E4 yon (`direction`, `direction_angle`, `attack_angle` girdileri; `direction_filter`, `offset_angle*`,
  `offset_multiplier`): vurus yonu hesaplanmiyor (bit-kesin atan2f portu gerekir); girdiler 0 (notr), aci egrileri sabit.
- E6 elips araligi: dab sayimi duz uzaklikla (`count_dabs_to` hypot); elips oran/aciyla daralmaz, elips fircalar boncuklanir
  (sinf/cosf gerekir).
- E8 digerleri: `radius_by_random`, `tracking_noise`, `offset_x/y`, `offset_by_speed*`, `change_color_*`, `restore_color`,
  `lock_alpha`, `colorize`, `posterize*`, `snap_to_pixel`, `stroke_threshold`.
- C1 dab cokgeni: dab 16 kenarli ic cokgen (FAN_SEGMENTS); en buyuk yaricap hatasi 0.0192 R (R = 100'de 1.9 px). Ozellik
  yok; yaricapa gore kenar sayisi (N >= pi / acos(1 - 0.5/R)) ayri faz.
- C2 tile hassasiyeti: tile dokusu 8 bit/kanal on-carpilmis (GL_RGBA, GL_UNSIGNED_BYTE); kucuk opaklikli ust uste binmede nicemleme. 16 bit
  tile bicimi ayri faz (CPU/GPU/bellek olcumu gerekir).
