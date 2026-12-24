# Etki politikasi (ATS etki annotasyonlari)

Saflik ATS tip denetleyicisince zorlanir: etki kumesi bildirilmis bir fonksiyon, kumesi daha genis bir fonksiyonu
cagiramaz (`error(3): some disallowed effects may be incurred: [..]`). Annotasyonsuz fonksiyon = tum etkiler
(`exn`, `ntm`, `ref`, `wrt`); onu cagiran annotasyonlu fonksiyon da reddedilir. `$effmask*` yasaktir (G06): ihlal
maskelenemez.

## Kumeler

| Kume | Ne icin | Ornek |
|---|---|---|
| `:<>` | saf deger fonksiyonu: yalniz okur ve hesaplar (yigin dizisi kurup okumak, `&`/`!` uzerinden okumak dahil) | `nzf_div`, `hsv_to_rgb`, `minepaint_mapping_calculate`, `text_at` |
| `:<!wrt>` | yalniz cagiranin verdigi durumu gunceller: dogrusal arena (`!BrushArena`, `&MapArena`, `&RngArena`), `&` kayit, yerel `var`/dizi yazimi, `fold@`, tahsis/serbest birakma (`arrayptr_make_elt`/`arrayptr_free`) | `minepaint_brush_motion_step`, `rng_double_next`, `text_seal` |
| `:<!exn,!ref,!wrt>` | G/C: etki kaniti (`!ENV_IO(k)`, `!WIN_IO(k)`) tutan dis dunya islemleri ve kokleri | `log_error`, `fputs`, `get_time_seconds`, `env_open` |

- Saf dosyalarda (asagida) yalniz `:<>` ve `:<!wrt>` vardir; `ntm`, `exn`, `ref` ve annotasyonsuz fonksiyon yoktur.
  G/C kumesi `wrt` disinda `exn` ve `ref` tasir: saf cekirdek kaniti elinde tutsa bile G/C islevini cagiramaz.
- G/C kumesinde de `ntm` yoktur: ozyineleme metrikli kalir. Tek istisna `NTM_CHAIN`'dir (asagida): sonlanmayan
  `app_drive` ve tip denetleyicisinin `ntm`'yi zorladigi cagiran zinciri.
- `prfun`/`prfn` calisma zamani etkisi tasimaz, annotasyon istemez; `implement` bildirimin kumesine gore denetlenir.

## Zorlama

- `patsopt -tc`: cagri uyumu (yukaridaki hata), `implement` govdeleri, yerel `fn`/`fun` ve sablon bildirimleri.
- `scripts/check_ast.py` E01 (engelleyici, `--selftest` fiksturleri `tests/ast_fixtures/e01_{effect,shell,ntm}.dats`):
  `src/` altindaki HER dosyada her `fun`/`fn`/`fnx` bildirimi ve tanimi (extern, sablon, yerel dahil) dosyanin
  sinifinin (`check_modules.effect_class`: saf / kabuk, asagidaki tablolar) izin verdigi acik bir kumeyi tasir;
  `ntm` yalniz `NTM_CHAIN` girdilerinde. Saf `src/sys` dosyalari `PURE_SYS_FILES` (`sys/airlock.{sats,hats}`,
  `sys/arena.hats`, `sys/bounded_int.{sats,hats}`, `sys/buf.sats`, `sys/fmath.{sats,dats}`, `sys/libc.sats`, `sys/nzfloat.{sats,dats}`,
  `sys/ret.{sats,dats}`, `sys/screen_px.sats`, `sys/text_io.{sats,dats}`); kalan `src/sys` kabuktur.
- Negatif testler: `tests/negative/effect_*.dats` (saf cekirdek, sahne, ui, `step_pure`, `ntm` sizmasi).

## C baglamalarinin etkisi (GUVENILEN iddia)

Bir `mac#`/`ext#` C baglamasinin annotasyonu denetlenmez; C govdesi hakkinda bir iddiadir.

`:<>` (yan etkisiz, yalniz argumanlarini okur):
- `sys/fmath.dats` `mp_sqrtf` (`__builtin_sqrtf`), `mp_sqrt` (`__builtin_sqrt`): `-fno-math-errno` ile tek vsqrtss /
  vsqrtsd komutu; libm'e dusmez, errno yok.
  libm baglamasi YOKTUR (uygulama -lm ile baglanmaz): `expf`, `floorf`, `fabsf`, `logf`, `fmodf`, `hypotf`, `powf`
  `sys/fmath.sats` `fm_*` / `powf_unit` islevleridir, hedef matematiksel dogruluk (dogru yuvarlanmis ya da kesin; powf_unit
  sadik, < 1 ulp; MPFR'a karsi denetli; `fm_logf`, `fm_fmodf`, `powf_unit` alani tipte kisitli); `sinf`/`cosf` yerine cagri yerinde gercek degerin
  dogru yuvarlanmis tipli tablolari vardir (`canvas/dab_pure.dats` `fan_cos`/`fan_sin`, `ui/layout.dats`
  `circle_cos`/`circle_sin`).
- `sys/nzfloat.dats` `mp_nzf_div_float`, `mp_nzf_div_double` (`atspre_g0float_div_*`): kayan bolme, durum yok.
- `sys/bounded_int.hats` `mp_proved_{add,sub,mul,neg,div,nmod}_int` (`atspre_g0int_*_int32`): tamsayi islemi.
- `sys/airlock.sats` `c_strnlen`: `strnlen(3)`, en cok `cap` bayt okur.
- `sys/stdio.sats` `file_is_open` (`atspre_ptr_isnot_null`), `c_file_drop_null`
  (`atspre_ptr_is_null`): isaretci karsilastirmasi.

`:<!wrt>` (yalniz cagiranin verdigi bellege yazar ya da ayiricidan alir/birakir):
- `sys/libc.sats` `sscanf_i`, `sscanf_f`, `sscanf_fff`, `sscanf_ifff`: `!Text(n)` okur, `&` hedeflere yazar.
- `gfx_cpu/mem.sats` `tile_px_calloc`, `image_px_calloc`, `cells_calloc` (ATS libc ayiricisinin `calloc`'u): sifirli yeni
  blok ya da hata satiri + `exit(1)`; yalniz baslangic kuruculari cagirir (T009). `win_x11/x_io.sats` `XInitImage`: istemci tarafi, yalniz
  verilen `XImage`'i yazar.
- `sys/text_io.dats` `c_snprintf_d`, `c_snprintf_i`, `c_snprintf_ddd`, `c_snprintf_iddd`, `c_snprintf_ss`
  (`snprintf`): `!TextRawAt(l, n)` tamponuna en cok n bayt yazar.

`:<!exn,!ref,!wrt>` (G/C; kanit tutar ya da kanitli bir G/C govdesinin icindedir): `os_posix/posix.sats`: `c_clock_gettime`,
`c_nanosleep` (CLOCK_IO); `c_fopen`, `c_fileno`, `c_fsync`, `c_rename`, `c_unlink`, `c_mkdir` (FS_IO); `c_fprint_string`, `c_fprint_newline` (LOG_IO; `atspre_fprint_*`, eski
`fprintln!(stderr_ref, ..)`'in actigi C). `sys/stdio.sats` (iki isletim sisteminin ortak yarisi): `c_fgets_raw`, `c_fputs`, `c_ferror`,
`c_fflush`, `c_fclose` (FS_IO). Windows'un karsiliklari `os_win/win.sats`,
`win_win32/win32.sats`, `surf_cpu_win32/gdi.sats`, `gfx_dx/d3d.sats` ve `surf_dx_win32/dxgi.sats`'tadir (COM yontemleri: gfx_dx GFX_IO, acilista CONN_IO). `sys/libc.dats` `c_getenv`. `sys/{clock_io,fs_io,log_io}.sats` yuzleri C'ye baglanmaz:
gerceklemeleri secili isletim sistemi arka ucundadir (`src/os_<ad>`).

## Kosarken bellek: MEM_IO

`sys/mem_io.sats` `MEM_IO` = `ENV_IO(3)`: LOG, CLOCK ve FS ile ayni soyut gorunum, ayni sahip (`sys/effect_root.dats`); yeni
`assume` yoktur. Kosarken `calloc` cagiran uc baglama (`gfx_cpu/mem.sats` `tile_px_try`, `image_px_try`; `sys/libc.dats` `uint_try`) onu odunc alir ve
sonucu TIPTE iki halli dondurur (`MemGot`: NULL ise dizi sifir ogelidir): denetlenmemis sonuc okunamaz
(`tests/negative/mem_unchecked.dats`), birakilmadan dusurulemez (dogrusal). Hata surecten degil, cagirandan gecer:

| Isteyen (T006 `NOALLOC_ALLOWED`) | Ne icin | Gelmezse |
|---|---|---|
| `cpu_store.dats` `tiles_fill` (`gfx_tile_reserve`, `gfx_tile_create`) | gorunumun ortasindaki kare ve sekiz komsusunun henuz kurulmamis tile'lari (4 MB) | kamera son kabul edilen yerde kalir (`cv_settle_camera`), `canvas_memory/tile_reserve`; cizim surer |
| `libc.dats` `uint_try` (tek cagiran `dab_surface.dats` `undo_page`) | geri al parcasinin isaret sayfasi (16 KB; iki arka uc) | halka o anda basa sarar: yeni degisiklik en eskinin yerine yazilir |
| `cpu_store.dats` `tiles_fill` (`gfx_undo_fit`) | ayni parcanin pikselleri (256 yama, 4 MB; en cok `UNDO_LIMIT` = 64) | sayfa birakilir, ayni sonuc |
| `cpu_store.dats` `surf_fit` | pencere boyutunda goruntu ve dock yedegi | eski boyutla cizilir, her kare yeniden denenir, `surface_memory/image_alloc` |
| `win_wl/shm.dats` `sized` (yalniz Wayland + CPU) | ekran tamponu: `posix_fallocate` + `mmap` (yer yoksa yazarken cokme yerine tipli ret) | eski goruntu kalir, `wl_buffer/shared_memory` |
| `gfx_dx/gpu.dats` `tex_make`, `dock_make`, `back_make` (yalniz Direct3D) | tile dokusu, pencere boyunda dock yedegi ve arka tampon: ekran karti bellegi, C yigininda tahsis yoktur. Geri al havuzu (256 MB) acilista | tile kurulmaz (`canvas_memory`), ya da eski boyutla cizilir (`surface_memory`); aygit gittiyse `dx_device/device_lost` ve duzenli kapanis |

Cizim ve arayuz yolu (`cv_render_at`, `ui_render`, `gfx_present`, geri al / yinele) MEM_IO ALMAZ: bellek isteyemez. T006 bu
islevlerin yalniz tahsise dogrudan kenarina izin verir; `*_exn` ayiricilar (basarisizlikta sureci durdurur) kare adiminda yine
yasaktir. GL arka ucunda pikseller surucudedir: yalniz isaret sayfasi istenir. Geri al halkasinin ilk parcasi iki arka ucta da acilista
kurulur, yani saracak yer her zaman vardir (`Hist(k)`: k >= 1 tipte); defterin parca sayisi piksellerinkini tipte asamaz (`canvas/past.sats` `Past`: k <= j).

## canvas, ui ve cizim ara katmani (saf/kabuk siniflari)

`check_modules.effect_class` src/ altindaki HER ATS dosyasini siniflar (None yok); E01 sinifa gore izinli kumeyi denetler
(annotasyonsuz fonksiyon hicbir sinifta yoktur; `ntm` yalniz `NTM_CHAIN` girdilerinde, asagida):

| Sinif | Dosyalar | Izinli |
|---|---|---|
| saf | canvas/gfx*/surf_*/window/win*/app `*_pure.*` (`window/step_pure.*`, `win_x11/xi2_pure.*`), `window/input.{sats,dats}`, `layer_box.sats`, `surface_target.sats`, `canvas_id.sats`; ui'nin kabuk disindaki tum dosyalari (sahne `ui/scene.{sats,dats}` dahil) | `:<>`, `:<!wrt>` |
| kabuk | window/win*/app'in kalani (`window/{events,window,effects}.dats`, `window/{app_box,effects,window}.sats`, `win_x11/x_io.sats`, `win_x11/xi2*.dats`, `app/*`), `surf_*`'in kalani (`surf_gl_x11/glx.sats`, `surf_gl_wl/{egl,gbm}.sats` ...), `src/main.dats`, `src/sys`'in saf listesi disindakiler; canvas'in kalani (`canvas`, `layer`, `past`, `dab_surface`, `stroke_queue`, `dab_driver` ve yuzleri, `canvas_view.sats`, `layer_view.sats`), `ui/render.dats`, `ui/ui.sats`, `gfx_gl/gl_io.sats`, `gfx_gl/gl.dats`, `gfx_cpu/cpu_store.dats`, `gfx_cpu/mem.sats` | `:<>`, `:<!wrt>`, `:<!exn,!ref,!wrt>` |

Kabukta etki kaniti (`!GFX_IO`, `!X_IO`, `!LOG_IO`, ...) tutan fonksiyon G/C kumesini tasir; ayni kural window/win*/app icin de gecerlidir. Kabukta `!GFX_IO` tutan fonksiyon G/C kumesini, kanit tutmayan fonksiyon (`cput`, `commit_tile`, `after_motion`, ...)
saf kumeleri tasir. `surf_gl_x11/glx.sats` (pencere/baglam yasam dongusu) kabuk sinifindadir: `glX*` baglamalari G/C kumesi, `glctx_isnot_null`/`glctx_drop_null` `:<>`.

## Kabuk yorumlayicidir (M009)

Kural (`scripts/check_modules.py` M009, engelleyici): etki kaniti tutan kabuk fonksiyonu (basliginda `!X_IO`, `!LOG_IO`,
`!FS_IO`, `!CLOCK_IO`, `!GFX_IO`, ... ya da `:<!exn,!ref,!wrt>` G/C kumesi) YALNIZ YORUMLAR. Govdesinde su ogeler vardir:
saf plan/yanit uzerinde `case+`, baglama cagrilari, saf islev cagrilari, kanit tasima (kanit parametreleri cagrilara
gecirilir) ve metrik bekcili kendi ozyinelemesi. `if`/`case+` yalniz bir islev cagrisinin sonucu, bir kayit alani ya da
bir degisken uzerinde olur (`if ret_zero(XFlush(..)) then ..`, `if file_is_open(f) then ..`, `not(..)` serbest).
Karsilastirma (`= != <> < <= > >=`) ve mantik (`&& || andalso orelse`) islecleri YASAKTIR: karar saf bir siniflayiciya
(`:<>`/`:<!wrt>`, saf dosyada ya da `:<>` yerel `fn` olarak) tasinir. Kisa devre gerekiyorsa `andalso` yerine
`if a then b else false` yazilir (cagri sirasi ve kisa devre ayni kalir).

- Istisna (metrik bekcisi): kosulu yalniz tanimlayici/tamsayi (`ad +/- n`) karsilastirmalarindan olusan ve bir dali
  fonksiyonun KENDI adini cagiran `if i < n then ... self(i + 1)`; sayac ilerletmek karar degil siralamadir.
- M008s: `src/sys` ve `src/os_*` kabuk dosyalarinda (saf olmayan: `libc.dats`, `os_files.dats`, ...) kanit tutan fonksiyonlar M008'in hesap yasagina da
  tabidir (aritmetik, `g0int_*`/`g0uint_*`/`g0float_*` yardimcilari); zaman/boyut donusumu saf yuze tasinir
  (`os_posix/os_pure`: `timespec_seconds`, `usec_to_sec`, `usec_to_nsec`).
- `sys/ret.{sats,dats}` (PURE_SYS_FILES, saf): C donus degeri siniflayicilari. `ret_zero`, `ret_nonneg`, `ret_pos`,
  `ret_nonzero`, `ret_eq`, `ret_ne`, `ret_eq_either` (X sabitleri ikinci arguman olarak kabuktan gelir),
  `ret_fits(r, cap)`, `ret_both(a, b)` (iki taraf onceden degerlendirilmistir; kisa devre YOKTUR), `ulint_is_zero`,
  `ptr_same`. Modullerin saf dosyalari ham X yuzu ice alamadigi icin sabit kabukta kalir ve deger olarak gecirilir.
- Sinirlar: tarayici yalniz 0. sutundaki tanimlari (`fn/fun/implement ...`) gorur; ic ice/girintili yerel tanimlar
  taranmaz. Bir `bool` degiskeni ya da baglama sonucu uzerinde cipla `if` (`if ok then`, `if file_is_open(f) then`)
  tasarim geregi serbesttir: karar baglamanin dondurdugu tipli degerdedir, kabuk onu yeniden hesaplamaz.

## window, win_x11, win_wl, app, main ve NTM_CHAIN

- Saf: `window/step_pure.*` (olay dongusunun karari; yalniz `:<>`/`:<!wrt>`), `win_x11/xi2_pure.*`, `window/input.*` (kanitsiz girdi durumu).
  `step_pure` saf adimi bir G/C islevi cagiramaz (`tests/negative/effect_step_pure_calls_xio.dats`: `[exn, ref, wrt]`).
- Kabuk: kalan window/win*/surf_*/app dosyalari, `main.dats`. Etki kaniti (`!X_IO`, `!GFX_IO`, `!LOG_IO`, `!CLOCK_IO`, `!FS_IO`, `!WIN_IO`)
  tutan ya da dis kaynaga dokunan baglamalar `:<!exn,!ref,!wrt>`; kanitsizlar `:<>`/`:<!wrt>`.
- `NTM_CHAIN` (`check_modules.py`): ATS `ntm` etkisini her cagirana tasir (cagiranin kumesi `ntm` icermiyorsa
  `disallowed effects may be incurred: [ntm]`; `$effmask*` yasak). Uygulamanin TEK sonlanmayan fonksiyonu `app_drive`'dir
  (`window/events.dats`; `check_rules.NONTERM_ALLOWED` hala tek girdidir: sonlanmama izni yalniz ona verilir). Tip denetleyicisi
  `ntm`'yi ondan `main`'e kadar zincirdeki her cagirana zorlar; E01 bu zinciri acik bir listeyle sinirlar:
  `events.dats:app_drive` -> `events.dats:run_app` -> `window.sats:window_create_and_run` -> `app.sats:ui_init` ->
  `app/ui.dats:run_window` -> `main` (`implement main`: fun/fn basligi degil, taranmaz). Bu girdilere E01 tam olarak
  `:<!ntm,!exn,!ref,!wrt>` izni verir; baska her yerde `ntm` ihlaldir. Kare adimi `app_step` ntm tasimaz
  (`tests/negative/effect_app_step_calls_drive.dats`: `[ntm]`). Fiksturu: `tests/ast_fixtures/e01_ntm.dats`.

### Sahne: kabugun cektigi saf imlec

Kenar cubugu sahnesi (`ui/scene.{sats,dats}`) etki TIPIYLE saftir: her basligi `:<>` ya da `:<!wrt>`'dir (`wrt` yalniz
kabugun odunc verdigi yuk `SceneData`, arayuz durumunun dinamik metin tamponlari `u.txt`/`u.vtxt` (hex alani,
kaydirici degeri) ve `UiRejects.text_clip` icin; sabit etiketler `ui/text_art` uretilmis vektor tablolarindandir). Sahne komut VERMEZ; kabuk komutlari
bir imlecle CEKER (firca motorunun `motion_begin`/`motion_pending`/`motion_step` deseni):

- `scene_sidebar_begin` / `scene_toggle_begin` / `scene_label_begin` (`:<!wrt>`) imleci (`SceneCur(m)`, kucuk duz
  kayit) kurar ve kabugun yiginda tuttugu yuku (`SceneData`: kare parametreleri, acik blogun yerlesimi, metin durumu;
  `var d: SceneData = scene_data_none()`) yazar; `scene_pending` (`:<>`) `bool(m > 0)` doner; `scene_next{m:pos}`
  (`:<!wrt>`) siradaki `DrawCmd`'u ve `m2 < m` olculu imleci doner (yuk yerinde guncellenir: komut basina buyuk kayit
  kopyalanmaz). Yuk `&SceneData? >> SceneData` ile kurulamaz: patsopt `SceneData?` icin ayri bir C kayit tipi uretir ve
  kayit atamasi C'de derlenmez; bu yuzden kabuk yuku `scene_data_none()` ile ilkler.
- Imlec = blok g (kenar cubugunda sabit program: baslik, ornekler, ton, SV, kaydiricilar, panel, sekmeler; sonra firca
  listesinin satir basina iki blogu), blok ici konum p, blok uzunlugu l; blok acilirken yerlesim bir kez hesaplanir
  (komut basina O(1)), metin blogunda dize tampona kopyalanir ve glif konumu (karakter, sutun, satir) p'den bolmeyle
  cikar. Olcu `m = (SCENE_NB - g) * (SCENE_LMAX + 1) + l - p` her komutta kesin azalir; imlec hep bir komutta ya da
  sonda durur (`m > 0` = bekleyen komut). `SCENE_LEFT(m)` (`text_cap` gibi yalniz etiket olan dataprop) m'yi imlec
  acildiktan sonra da tipte tutar: ATS2 bir varolussal tipi baglarken acar ve `m == ..` esitliginden `S2EVar` cozmez.
- ui'nin tek cizim kodu `ui/render.dats`'tir: `scene_pump{m:nat} .<m>.` (`!GFX_IO`, G/C kumesi) `scene_pending`/`scene_next`'i
  cagirir ve her komutu cizim ara katmanina verir (`gfx_ui_cmd`) (M008: aritmetik yok, imlec ilerlemesi saf sahnededir). Testler
  (`tests/ui/layout_test.dats`) ayni imleci GL'siz ceker.
- Negatif testler: `tests/negative/effect_scene_calls_io.dats` (sahnenin `implement` govdesi G/C kumeli bir islevi
  cagiramaz: `[exn, ref, wrt]`), `effect_ui_layout_calls_scene_gl.dats` (saf `:<!wrt>` dosyada cekme dongusu +
  `gfx_ui_cmd`: `[exn, ref]`).

Neden sablon alicisi degil: onceki tasarimda sahne `scene$emit<v>(pf: !v | DrawCmd)` sablonuna komut veriyordu; ATS bir
`implement` govdesini bildirimin etkisine gore denetledigi icin `scene$emit` (ve onu cagiran her sahne sablonu) G/C kumesini
tasimak zorundaydi ve sahnenin saflik iddiasi etki tipine degil kanit yokluguna dayaniyordu. Sablon-duzeyi etki degiskeni
ise yaramaz (ATS2 0.4.2): `fun{v:view}{e:eff} emit(..):<e> void` bildirimi cagri yerinde cozulmeyen `S2EVar` etkisi verir;
`{fe:eff}` yalniz islev-duzeyinde ve bir islev argumaninin etkisinden (prelude `list_foreach_funenv`) cozulur.
