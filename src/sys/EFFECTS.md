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
| `:<!exn,!ref,!wrt>` | G/C: etki kaniti (`!ENV_IO(k)`, ileride `!WIN_IO(k)`) tutan dis dunya islemleri ve kokleri | `log_error`, `fputs`, `get_time_seconds`, `env_open` |

- Saf dosyalarda (asagida) yalniz `:<>` ve `:<!wrt>` vardir; `ntm`, `exn`, `ref` ve annotasyonsuz fonksiyon yoktur.
  G/C kumesi `wrt` disinda `exn` ve `ref` tasir: saf cekirdek kaniti elinde tutsa bile G/C islevini cagiramaz.
- G/C kumesinde de `ntm` yoktur: ozyineleme metrikli kalir; kabuk annotasyonlandiginda ayni kume kullanilir.
- `prfun`/`prfn` calisma zamani etkisi tasimaz, annotasyon istemez; `implement` bildirimin kumesine gore denetlenir.

## Zorlama

- `patsopt -tc`: cagri uyumu (yukaridaki hata), `implement` govdeleri, yerel `fn`/`fun` ve sablon bildirimleri.
- `scripts/check_ast.py` E01 (engelleyici, `--selftest` fiksturu `tests/ast_fixtures/e01_effect.dats`): saf
  dosyalarda her `fun`/`fn`/`fnx` bildirimi ve tanimi (extern, sablon, yerel dahil) `:<>` ya da `:<!wrt>` tasir.
  Saf dosyalar: `check_modules.effect_annotated` = `PURE_MODULES` (`src/draw_engine`, `src/brushes`,
  `src/effect`) + `PURE_SYS_FILES` (`sys/airlock.{sats,hats}`, `sys/arena.hats`, `sys/bounded_int.{sats,hats}`,
  `sys/buf.sats`, `sys/libc.sats`, `sys/nzfloat.{sats,dats}`, `sys/screen_px.sats`, `sys/text_io.{sats,dats}`).
- Negatif testler: `tests/negative/effect_pure_*.dats`, `effect_wrt_reads_ref.dats`.

## C baglamalarinin etkisi (GUVENILEN iddia)

Bir `mac#`/`ext#` C baglamasinin annotasyonu denetlenmez; C govdesi hakkinda bir iddiadir.

`:<>` (yan etkisiz, yalniz argumanlarini okur):
- `sys/libc.sats` `expf`, `logf`, `fabsf`, `fmodf`, `powf`, `hypotf`, `cosf`, `sinf`, `sqrtf`, `floorf`: libm saf
  matematik; `errno` yazabilir ama ATS onu okumaz (`math_errhandling` etkisi gozlenmez), FPU kipi sabit (G30).
- `sys/nzfloat.dats` `mp_nzf_div_float`, `mp_nzf_div_double` (`atspre_g0float_div_*`): kayan bolme, durum yok.
- `sys/bounded_int.hats` `mp_proved_{add,sub,mul,neg,div,nmod}_int` (`atspre_g0int_*_int32`): tamsayi islemi.
- `sys/airlock.sats` `c_strnlen`: `strnlen(3)`, en cok `cap` bayt okur.
- `sys/fs_io.sats` `file_is_open` (`atspre_ptr_isnot_null`), `sys/libc.dats` `c_file_drop_null`
  (`atspre_ptr_is_null`): isaretci karsilastirmasi.

`:<!wrt>` (yalniz cagiranin verdigi bellege yazar ya da ayiricidan alir/birakir):
- `sys/libc.sats` `sscanf_i`, `sscanf_f`, `sscanf_fff`, `sscanf_ifff`: `!Text(n)` okur, `&` hedeflere yazar.
- `sys/text_io.dats` `c_snprintf_d`, `c_snprintf_i`, `c_snprintf_ddd`, `c_snprintf_iddd`, `c_snprintf_ss`
  (`snprintf`): `!TextRawAt(l, n)` tamponuna en cok n bayt yazar.
- `sys/libc.dats` `c_mem_calloc` (`atsruntime_calloc_libc_exn`), `c_mem_free` (`atsruntime_mfree_libc`):
  prelude `array_ptr_alloc`/`free` ile ayni sinif (prelude onlari `:<!wrt>` bildirir); tahsis hatasinda arac
  zincirinin `exit(1)`'i ATS etkisi degildir.

`:<!exn,!ref,!wrt>` (G/C; kanit tutar ya da kanitli bir G/C govdesinin icindedir): `sys/fs_io.sats` `file_open`
(`fopen`), `c_fgets_raw`, `fputs`, `fflush`, `fileno`, `fsync`, `rename`, `mkdir`; `sys/libc.dats` `c_gettimeofday`,
`c_nanosleep`, `c_getenv`, `c_fclose`, `c_ferror`, `c_unlink`, `c_fprint_string`, `c_fprint_newline`
(`atspre_fprint_*`, eski `fprintln!(stderr_ref, ..)`'in actigi C).

## canvas, ui ve GL baglamalari (saf/kabuk siniflari)

`check_modules.effect_class` her dosyayi siniflar; E01 sinifa gore izinli kumeyi denetler (`ntm` ve annotasyonsuz
fonksiyon hicbir sinifta yoktur):

| Sinif | Dosyalar | Izinli |
|---|---|---|
| saf | canvas `*_pure.*`, `layer_box.sats`, `surface_target.sats`, `canvas_id.sats`; ui'nin kabuk ve sahne disindaki tum dosyalari | `:<>`, `:<!wrt>` |
| kabuk | canvas'in kalani (`canvas`, `layer`, `gl_surface`, `stroke_queue`, `dab_driver` ve yuzleri, `canvas_view.sats`, `layer_view.sats`), `ui/render_gl.dats`, `ui/ui.sats`, `gl/gl_io.sats`, `gl/gl.dats` | `:<>`, `:<!wrt>`, `:<!exn,!ref,!wrt>` |
| sahne | `ui/scene.sats`, `ui/scene.dats` | saf kume; G/C kumesi yalniz alici gorunumu `v` tasiyan basliklarda (`{v:view}` sablonu, `pf: !v |` yerel dongusu) |

Kabukta `!GL_IO` tutan fonksiyon G/C kumesini, kanit tutmayan fonksiyon (`cput`, `commit_tile`, `after_motion`, ...)
saf kumeleri tasir. `gl/glx.sats` (pencere/baglam yasam dongusu) bu adimda annotasyonsuzdur (window modulu ile birlikte).

### Sahne ve `scene$emit` (etkiye duyarli sablon degil, etkisi G/C olan sablon)

`scene$emit<v>` GL yorumlayicisinda (`ui/render_gl.dats`, `scene$emit<GL_IO>`) GL baglamalarini cagirir; bir
`implement` govdesi `.sats` bildirimindeki etkiye gore denetlendiginden sablonun bildirilen etkisi G/C kumesi
(`:<!exn,!ref,!wrt>`) olmak ZORUNDADIR (`:<>` ve `:<!wrt>` ile `render_gl.dats` reddedilir). Sablon denetimi cagri
yerindeki `<v>` ornegine gore degil bildirime gore yapildigindan, `scene$emit`'i cagiran her sahne sablonu da (`scene_sidebar`,
`scene_toggle`, `scene_string` ve yardimcilari, alici gorunumu `v` tasiyan yerel donguler) G/C kumesini tasir; komut
kuruculari (`cmd_*`), `layout`/`font`/`state` yardimcilari ve emit'e dokunmayan sahne islevleri `:<>`/`:<!wrt>` kalir.
Sablon-duzeyi etki degiskeni ise yaramaz: `fun{v:view}{e:eff} emit(..):<e> void` bildirimi cagri yerinde cozulmeyen
`S2EVar` etkisi verir; `{fe:eff}` yalniz islev-duzeyinde ve bir islev argumaninin etkisinden (prelude `list_foreach_funenv`)
cozulur. Sonuc: sahnenin saflik iddiasi etki tipine degil KANIT yoklugundadir (sahne `v` soyut oldugundan GL/LOG/FS kaniti
adlandiramaz, bu yuzden hicbir G/C baglamasini dogrudan cagiramaz); etki tipi yalniz `wrt`/`exn`/`ref` disindaki `ntm`i ve
annotasyonsuz islevi sahneden dislar. Tam etki saflig icin olasi yol (DENENMEDI): sahneyi `fun scene(.. emit: (!v | DrawCmd) -<fun,fe> void)
:<fe+wrt>` biciminde islev argumanli yapmak (komut izi degismez).
