# Anthracite kural tabloları (koddan doğrulanmış)

Bu tablolar Anthracite'in `tools/lint/` araçlarının **kodundan** çıkarılmıştır (belgeden
değil). "Neyi tarar" sütunu kuralın gerçekte aradığı metin kalıbıdır. Garanti açıklamaları
için [../SKILL.md](../SKILL.md).

## `ats_purity.py` (engelleyici kapı; pre-commit `--staged`, CTest `ats_purity` `--all`)

Taradığı dosyalar: git'te izlenen `.dats .sats .hats .dats.in` ve `.cats .h .c`. Yorumlar
(`(* *)` iç içe, `//`, `////`, `/* */`), dize ve karakter sabitleri ile `%{ %}` blokları
taramadan önce boşlukla maskelenir.

| Kural | Neyi tarar | İstisna kaynağı (`ats_purity.toml`) | Garanti |
|---|---|---|---|
| ATS001 | `$UNSAFE`, `$UN`; `unsafe.sats/.dats` yükleyen dize | yok | G01 |
| ATS002 | `castfn`, `praxi`, `castvwtp*`, `$solver_assert`; gövdesiz `prfun`/`prfn` (ağaçta `primplement` yoksa) | yok | G02 |
| ATS003 | `assume X`: X `[assume]`'da olmalı, belirtilen dosyada, tam bir kez; tablodaki her ad bir kez `assume` edilmeli | `[assume]` (10 ad) | G03 |
| ATS004 | `g1ofg0*`, `g0ofg1*` | `[airlock] files` | G04 |
| ATS005 | düz `case`, `case-`, `val-`, `val Ctor(`/`val ~Ctor(`, `$showtype` | yok | G05 |
| ATS006 | `\| _ =>`, `\| x =>`, `\| (_, x) =>` dalı; tüm diğer dallar int/char sabitiyse izinli; demet jokeri yalnız başka dal varsa | yok | G05 |
| ATS007 | `%{ %}` bloğu | `[boundary] files`; `root_inline_c` dosyalarında yalnız `#include "…"`, `#define X 1`, `ANTH_*()` | G16 |
| ATS008 | `mac#…`/`ext#…`/`sta#…` dizesi; `anth_die*` bağlaması | `[boundary] files`; ATS'te `implement` edilen ad; `die_owner` | G16 |
| ATS009 | `$extfcall $extmcall $effmask* $vcopyenv* $tempenver $raise try exception while for ptr0_get/set ptr_get0/set0` (her yerde); `$extval $extype $extype_struct $extkind extern val/var` (sınır dışı) | ikinci grup için `[boundary]` | G06, G16 |
| ATS010 | aynı `fun/fnx/and/implement` grubunda çağrı çevrimi olan ve başlığında `.<` olmayan tanım | `[[nonterminating]]` (5) | G11 |
| ATS011 | listesiz C dosyası; `loop_free` dosyada `for/while/goto/do`; `[legacy_c_loops]` sayısı aşımı | `[c_sources]`, `[legacy_c_loops]` | G17 |
| ATS012 | `of ()` dışında yüklü kurucusu olan `datatype` | `[payload_datatypes]` (boş) | G08 |
| ATS013 | `mem_byte mem_set_byte mem_i32 mem_set_i32 mem_set_f32 mem_ptr_at ptr_string` | `[boundary]`, `[raw_memory] files` | G10 |
| ATS014 | çevrimdeki kuyruk olmayan çağrı | `[[bounded_recursion]]` (6 giriş) | G12 |
| ATS015 | dosya başına `buf_(get\|set\|get32\|set32\|get_or_zero\|set_f32)(`, `bv_*(`, `field_*(` sayısı | `[dynamic_buf_offsets]` (boş); `src/mem.*` muaf | G09 |
| ATS016 | dosya başına `airlock_below/word/span`, `bufn_index`, `slot_check` çağrı sayısı | `[runtime_index_checks]` (boş); `src/airlock.*`, `src/mem.*` muaf | G09 |
| ATS017 | `airlock_nat(imax(0,` sayısı | `[silent_clamps]` (boş); `src/airlock.*` muaf | G13, G14 |
| ATS018 | `airlock_nat(` sayısı | `[airlock_nats]` (boş) | G13, G14 |
| ATS019 | aynı/önceki satırda `(*` olmayan `seen_int/uint/buf(` sayısı | `[unjustified_seen]` (boş) | G26 |
| ATS020 | açık `.sats`'ta belgesi `~1`/`-1` diyen, `: int` dönen fonksiyon | `[untyped_sentinels]` (boş) | G15 |
| ATS021 | aynı/önceki satırda `(* clamp:` olmayan `imax(0,` sayısı | `[unjustified_clamps]` (boş) | G14 |
| ATS022 | açık `.sats`'ta `: int` ile biten (`=` içermeyen) `fun` bildirimi | `[bare_int_returns]` (boş) | G15 |
| ATS023 | `ingress_open(` `src/main.dats` dışında ya da birden çok; `ingress_worker_open(` işçi girişi dışında ya da birden çok | yalnız `src/` taranır | G21 |

"Açık `.sats`": yolunda `/private/` ve adında `_internal.` olmayan `.sats`.

## `ats_modules.py` (engelleyici; pre-commit, CTest `ats_modules`)

| Kural | Yasak | Garanti |
|---|---|---|
| M001 | kendisini içermeyen modülün özel dosyasını (`private/`, `*_internal.*`, `.dats`/`.hats`) içe almak | G24 |
| M002 | kendisini içermeyen modülün `.sats`'ındaki fonksiyonu `implement` etmek | G24 |
| M003 | başka modülde gerçeklenen fonksiyonu `extern fun` ile bildirmek | G24 |
| M004 | `tests/<alan>/` testinin sınadığı modül dışında özel dosya içe alması | G24 |
| M005 | ham dış dünya yüzünü (`os/fs.sats`, `os/fs_buf.sats`, `os/file_stamp.sats`, `os/vault_path.sats`, `core_platform/x11.sats`, `core_platform/x11_events.sats`) `src/ingress`, `src/os`, `src/core_platform` dışından içe almak; `ingress.toml`'da artık kullanılmayan satır da hata | G21, G28 |
| M006 | `src/ingress/*.sats`'ı kabuk modülleri (`src`, `src/core_runtime`, `src/ui_workspace/application`, `src/ui_workspace/workers`) dışından içe almak | G21 |

`src/foundation/` ve `src/` kökündeki `.hats` herkese açıktır.

## Diğer araçlar

| Araç | Çalıştığı yer | Engeller mi | Garanti |
|---|---|---|---|
| `c_bindings.py` | CTest `c_bindings` | evet | G18 |
| `ats_ast_check.py` | CTest `ats_ast_check` | evet | G19 |
| `ats_paranoid.py` | pre-commit `--staged` | hayır (`ANTHRACITE_PARANOID_STRICT=1` ile evet) | G29 |
| `tests/contracts/expect_*.cmake` | CTest (`negative` etiketi bir kısmında) | evet | G27 |

## `ats_paranoid.py` kuralları (uyarı)

PX00 kapı kuralları istisnasız · PX01 `$UN` · PX02 aksiyom/denetimsiz dönüşüm · PX03 `assume` ·
PX04 `g1ofg0/g0ofg1` · PX05 işaret/genişlik dönüşümü · PX06 kapsamsız eşleşme · PX07 joker dal ·
PX08 satır içi C · PX09 C bağlaması · PX10 tipli akıştan kaçış · PX11 metriksiz özyineleme ·
PX12 kuyruk olmayan özyineleme · PX13 çalışma zamanı çöküşü/daraltma (`airlock_nat`, `nat_ix`,
`abort`, `*_die`) · PX14 kırpma (`imax`, `imin`, `checked_*`, `if x<0 then 0`) · PX15 çalışma
zamanı indeks denetimi · PX16 dinamik `Buf` ofseti · PX17 atılan sonuç (`seen_*`, `val _ =`) ·
PX18 hata kurucusu sabite eşleniyor · PX19 açık yüzde çıplak int / adlı tür · PX20 `~1` nöbetçisi ·
PX21 açık yüzde düz int parametre/alan · PX22 indeks kaybeden `iadd/isub/...` · PX23 taşma
ispatlanmıyor · PX24 sıfıra bölme ispatlanmıyor · PX25 yüklü nonlinear datatype · PX26 ham C
bellek · PX27 kapanış/lambda · PX28 değişebilir global durum · PX29 `int` türlü indeks
niceleyicisi · PX30 `.dats` içinde `extern` · PX31 testi zayıflatan kalıp · PX32 C kaynağı ·
PX33 C içinde riskli yapı · PX34 `ats_purity.toml` istisna satırı · PX35 `$showtype`/`prval = $UN` ·
PX36 elle doğrusal tüketim · PX37 ham işaretçi tipi · PX38 sessiz varsayılan dalı · PX39 dosya
başına alarm artışı (HEAD'e göre) · PX40 derleyici davranışını değiştiren işaret · PX41 atlanan /
ters çevrilmiş test · PX42 denetim aracı/hook/CMake değişikliği · PX43 TODO/FIXME · PX44 ingress
dışından ham yüz içe alma · PX45 sıcak modülde büyük kaydın değerle geçmesi.
