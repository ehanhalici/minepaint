#!/usr/bin/env python3
"""kural kapisi: yasakli yapilari ve metriksiz ozyinelemeyi grep/tarama ile denetler.

Cikis kodu 0: tum ENGELLEYICI kurallar saglandi; 1: engelleyici ihlal var (satir satir yazilir).
Rapor kipindeki kurallar `[rapor]` onekiyle yazilir ve cikis kodunu etkilemez; `--strict` her kurali
engelleyici yapar. `--ozet` kural basina sayi ve en cok ihlal iceren dosyalari yazar. `--sinir-turet`
EXT_BOUNDARY / BIND_BOUNDARY listelerini bos sayip bugunku aday dosyalari yazar (listeyi kucultmek icin).
Taramadan once yorumlar (`(* *)` ic ice, `//`, `////` dosya sonuna kadar, `/* */`), dize ve karakter
sabitleri bosluga cevrilir (satir numaralari korunur). Dize icerigine bakan kurallar (R1 `%{`, R19,
G01 staload dizesi, G16 bagama dizesi) yalniz yorumlari maskelenmis metni tarar.

Kurallar (eski, hepsi engelleyici):
  R1 yasakli simgeler: $UNSAFE, castfn, %{ ... , $extfcall (src altinda hicbir yerde)
  R2 `assume` yalniz izinli sahip modullerde (ASSUME_ALLOWED: dosya -> sayi)
  R3 `praxi` hicbir yerde yok (aksiyom yok; etki kanitlari sahip dosyada yerel dataview'dur, sys/capability.sats);
     `extern prfun` hicbir yerde yok
  R4 `mp_id_ptr` .dats/.hats icinde adlandirilamaz (yalniz .sats)
  R5 kendini cagiran fun/fnx metrik (.<...>.) tasimali. TEK istisna NONTERM_ALLOWED'deki adlandirilmis `dosya:fonksiyon`
     (bugun `src/window/events.dats:app_drive`, kare dongusunun surucusu): metriksiz olabilir ama basligi `!ntm` (ya da
     `!all`) etkisini acikca tasimali ve ozyineleme kuyruk konumunda olmali (uretilen C goto dongusudur; T001 cevrimsiz).
     Listede olmayan ikinci bir metriksiz ozyineleme R5'tir; listede olup artik metriksiz/ozyinelemeli olmayan satir G28s
  R6 fonksiyon govdesi icinde `case-` yok (duz `case` icin G05)
  R8 ptr tabanli sinir hava kilidi ailesi (airlock_*_n, airlock_alloc) yok: tamponlar tipli arrayref + Ix(n)
  R9 `gl*` (GL) bildirimleri yalniz src/gfx_gl/gl_io.sats icinde (GL_IO efekt kaniti); glX* yalniz src/surf_gl_x11/glx.sats
  R10 malloc/free/memset/realloc cagrilari yalniz src/sys/libc.dats (bugun hic yok: tek tahsis prelude array_ptr_alloc; ayirici arac zincirinin
      ATS libc ayiricisidir, src/ altinda elle yazilmis ayirici yoktur: G17)
  R11 etki bildirimleri tek yerde: X11 sunucu cagrilari (X*, mp_x_*, c_xi2_query_*/cookie_get|free_data...; salt veri okuyucular serbest) win_x11/x_io.sats; dosya/ortam (fopen..getenv) sys/fs_io.sats ve src/os_*; zaman (gettimeofday, usleep) src/os_*; stderr/stdout src/os_*/os_log.dats
  R13 odunc "gorunum" tipi yok: MpText/MpXEvent/MpSwa/MpHints/MpDisplay/MpVisual/MpXVisual/MpGlCtx yasak (sahipli Text/XEvent degeri/Display + `!`)
  R15 joker kolu yok: `| _ =>` yasak (kapsamli case+; dis dunya tamsayilari tipli tablolarla ayristirilir)
  R16 .cats/.h/.c icinde algoritma yok: for/while yalniz R16_LOOP_ALLOWED'deki sinir korumalarinda (bugun liste bos:
      airlock_cstr_len ve C surucusu ATS'e tasindi)
  R19 Text(n) NUL kaniti (tip durumu; bildirim duzeyinde): `Text`/`TextAt`/`text_v` alan C baglamalari yalniz
      TEXT_C_ALLOWED salt okurlaridir; hicbir C baglamasi Text uretemez (`>> Text`, donus Text); yazicilar muhursuz
      `!TextRaw(n)`/`!TextRawAt(l, n)` odunc alir ve Text'e donus yalniz ATS text_seal iledir
  R18 etki kaniti kuruculari (EFF_CONN/EFF_GFX/EFF_LOG/EFF_CLOCK/EFF_FS) yalniz kanit ureten kaynak modullerde
      (CAP_SITES: window, effect_root). Ikinci savunma hattidir: asil sinir tiptedir (WIN_IO/ENV_IO yalniz sahip
      dosyada yerel dataview'a assume edilir, G03; baska dosyada kurucu gorunmez). Eski genel uretim adlari
      (cap_mint, cap_burn, CAP_AUTH_*) hicbir yerde gecemez.
  R14 ekran/baglam yasam dongusu cagrilari (LIFECYCLE: XOpenDisplay, XCloseDisplay, glXCreateContext, eglCreateContext, gbm_create_device ...) yalniz window/window.dats ve
     OpenGL arka ucunun pencere yarilari surf_gl_x11/surf_gl_x11.dats, surf_gl_wl/surf_gl_wl.dats (LIFECYCLE_OWNERS)
  R7 duz `Option(`/`Some(`/`None()` yok: kutulu kurucu her cagrida bellek ayirir ve GC yoktur
     (Option_vt / option_v / duz demet @(bool, x) kullanin)

Kurallar (garanti adli; .agents/skills/ats2-safety-guarantees/SKILL.md G01..G30). Kip RULE_MODE tablosundadir:
  G01  tip sistemi atlanamaz: `$UN`, unsafe.sats/unsafe.dats yukleyen dize
  G02  denetimsiz donusum/aksiyom: `castvwtp*`, `$solver_assert`; govdesiz `prfun`/`prfn` ancak src icinde
       ayni adin `primplement`i varsa (praxi: R3, hicbir yerde)
  G03  `assume` AD ile denetlenir: ASSUME_OWNERS (ad -> sahip dosya), her ad tam bir kez
  G18f snprintf bicim dizesi <-> adaptor arguman turleri (sys/text_io.sats mp_snprintf_i/_f/_fff/_ifff): her
       cagrinin bicim argumani bir dize sabiti, sabit donduren bir fonksiyonun (her `=> "..."` kolu) cagrisi ya da
       sarmalayicinin parametresidir (sarmalayicinin her cagri yeri ayni kurala tabidir); donusumler adaptorun
       arguman sirasina ve turune tam uyar (%d int, %f/%.Nf double; baska donusum, `*` genislik ve fazla/eksik
       donusum hatadir). Tutarsizlik C'de tanimsiz davranistir; derleyici bicim dizesi parametre oldugu icin goremez
  G03f kayan literal tablosu (sys/nzfloat.sats FLit(n, d) <-> nzfloat.dats flit_val kollari): her kolun ondalik
       metni tam olarak n/d'dir, d > 0, kurucu kumeleri esittir ve binary32 yuvarlamasi (0 ve 1 dahil) tam degerlerin
       sirasini KESIN korur (pozitiflik ve lo < hi statik kisittan binary32 degerine tasinir)
  G03d kayan bolme yalniz FLOAT_DIV_OWNER (src/sys/nzfloat.dats): `g0float_div*`/`g1float_div*`, kanitli ilkel
       `mp_nzf_div_*`, yerel `f_div`/`d_div` yardimcisi ve bir kayan literalin bolunen ya da bolen oldugu `/`.
       Metin sezgisidir (degisken / degisken ayirt edilemez); kesin ikizi uretilen C'de check_tailcall.py T004'tur
       (baglama kapisi yoktur)
  G04  `g1ofg0*`, `g0ofg1*` G04_ALLOWED disinda hicbir yerde (bugun yalniz `src/sys/airlock.hats`: airlock_int =
       prelude g1ofg0; yukseltme her yerde `airlock_int` + `if`)
  G05  kapsamli eslesme: duz `case` (case+ degil), `val-`, `$showtype`
  G05b joker kolu: `| x =>` (ciplak kucuk harfli degisken) ve demet jokeri `| (_, _) =>`; yalniz o eslesmenin
       diger tum kollari int/char sabiti (ya da sabit demeti) ise izinli (`| _ =>` R15'te)
  G06  kacis yapilari (ATS dosyalari): `$effmask*`, `$extmcall`, `$vcopyenv*`, `$tempenver`, `$raise`, `try`,
       `exception`, `while`/`while*`, `for`/`for*`, `ptr0_get/set`, `ptr_get0/set0`
  G06b `$extval`/`$extype`/`$extype_struct`/`$extkind`/`extern val|var` yalniz EXT_BOUNDARY dosyalarinda
  G08  yuklu kurucusu olan `datatype` (`of ()` haric; datavtype/dataviewtype serbest)
  G11  `fun/fnx ... and ...` grubunda cagri cevrimi varsa her uye `.<...>.` metrigi tasir (R5 oz-cagriyi denetler)
  G13  `airlock_below(`, `airlock_span(`, `airlock_word(`, `airlock_cstr_at(` CAGRILARI src/sys disinda 0 (calisma
       zamani daraltmasi `airlock_nat` ve olumcul `anth_die_*` ATS tarafinda tumden kaldirildi; geri gelirse
       bildirimi yok, tip denetimi reddeder)
  G15  acik .sats yuzunde ciplak `: int` donen `fun` bildirimi (`= "mac#..."` C baglamalari sayilmaz)
  G16  "mac#..."/"ext#..."/"sta#..." baglama dizeleri yalniz BIND_BOUNDARY dosyalarinda; ATS'te `implement`
       edilip C adiyla disa verilen fonksiyon muaf
  G17  src/ altinda elle yazilmis C YOK: herhangi bir .cats/.h/.c dosyasi ihlaldir (muafiyet listesi yok; ayirici
       arac zincirinin libc ayiricisidir, cmake/c_sysflags.txt -DATS_MEMALLOC_LIBC)
  G26  sonuc atilamaz: `val _ = ...` ve `val _ad = ...` yasaktir (gerekce yorumu da kabul edilmez). Sonuc tipli
       tuketilir (kapsamli eslesme, bool kosulu); C islevi sonucu (gettimeofday, nanosleep, snprintf, ...) ATS'te
       bagli dogrudan donus degeri olarak dallanilir; test gozlemi icin ayri yuz bildirilir
  G12  kuyruk konumu: her ozyineleme cevrimindeki (oz cagri ve ayni `and` grubu) cagri kuyruk konumunda olmali
       ya da BOUNDED_RECURSION'da (dosya, adlar, statik sinir, gerekce) listelenmeli. Metin sezgisi: cagridan
       once `then/else/in/andalso/orelse/=>/begin/||/&&` ya da govde basi, sonra `end/)/|/else/and/where` ya da
       govde sonu; ciplak `(f(x))` grubu ve `(a; f(x))` ardisikliginin son elemani grubun konumunu alir;
       `val r = f(x) [prval ...]* in r end` kuyruk sayilir. Sinir: `val y = if c then f(x) else 0` gibi
       kuyruk olmayan bir `if` icindeki dal kuyruk sanilir (eksik rapor); uretilen C'nin atlama yaptigi
       denetlenmez (`fun` grubunda karsilikli kuyruk cagrisini ATS yalniz `fnx` ile donguye cevirir).
       `--list-non-tail` hepsini (muaflar dahil) yazar.
  G14b sessiz kirpma (`imax/max/imin/min(SABIT, ...)`, `if x < K then K`, `if x > m then m` ve <= / >=) ayni ya
       da onceki satirda `(* clamp: neden *)` gerekcesi ister (gerekcenin dogrulugu denetlenmez)
  G14c `status=rejected` (ya da JSON `"status":"rejected"`) iceren her dize ayni dizede `reason=` ve
       `fallback=` alanlarini adlandirir
  G31  Xlib/XI2 belleginin TEK okuma baglamasi: `c_memcpy` adi ve `"mac#memcpy"` dizesi yalniz MEMCPY_OWNER
       (src/win_x11/xlib_copy.dats) icinde gecebilir; orada da baglama tam olarak sahibin imzasidir
       (`{a:t0p}(dst: &a? >> a, src: ptr, n: size_t(sizeof(a)))`, uzunluk hedef tipe statik bagli) ve tek
       bildirimdir. Baska dosyadan memcpy baglamak / c_memcpy cagirmak ihlaldir (sarmalayicilar: xlib_copy.sats).
  G32  ATS'te `implement` edilen her C adinin TEK baglama bildirimi vardir (kendi bildirimi, normalde .sats'ta). Ayni C adini
       ya da ayni ATS adini ikinci kez `ext#`/`mac#` ile bildirmek (bir .dats'taki `extern fun` dahil) ya da ATS'te gerceklenen
       bir C adini baska bir ATS adiyla baglamak ihlaldir: yeniden bildirim imzayi degistirip etki kanitini yoktan uretir
       (`extern fun forge_gl():<> (GL_IO | void) = "ext#env_open"`). Muafiyet tablosu yok. C kutuphanesi baglamalari (iki ATS adi,
       ayni `mac#glXMakeCurrent`, ATS'te gerceklenmeyen) etkilenmez. ext# olmayan ATS islevlerinin uretilen C adlari
       (`_057_..._056_sats__ad__N`) hic baglanamaz. Fikstur: tests/rule_fixtures/g32_redecl.dats
  G33  ekranda dize yok: cizim dosyalari (DRAW_FILES: ui/scene.dats, ui/render.dats, gfx_gl/gl_ui.dats) dize literali tasimaz ve
       `string` tipini anmaz; her ekran yazisi uretilmis vektor resim tablosundan (ui/text_art) gelir. Tek istisna
       dinamik sayi/hex metninin bicim dizesi: ayni satirdaki `mp_snprintf_f(`/`mp_snprintf_i(` cagrisi (bicim dizesi
       G18f ile ayrica denetlenir). Fikstur: tests/rule_fixtures/g33_draw.dats
  G35  karisim denklemi tek yoldan: `glBlendFunc` adi yalniz BLEND_RAW_FILES'ta gecer (bildirimi gfx_gl/gl_io.sats, tipli
       sarmalayici gl_blend'in gerceklemesi gfx_gl/gl_store.dats, arayuz yorumlayicisi gfx_gl/gl_ui.dats). Canvas ve baska her
       yer karisimi gl_blend(BlendEq(s, d)) ile kurar: kaynak/hedef renk kodlamasi tipte (sys/units.sats), on-carpilmis
       tile'a duz alfa denklemi derlenmez. Fikstur: tests/rule_fixtures/g35_blend.dats
  G34  uretilmis yazi resmi tazeligi: src/ui/text_art.sats ve .dats basligindaki `// list_sha256:` degeri
       src/ui/text_art.list'in sha256'sina esit (liste degisip scripts/gen_text_art.py kosulmadiysa bayat: ret).
       Yalniz tam agacta (`--src` yokken) kosar; oz-sinama uydurma girdiyle.
  G28  muafiyet tablolarinin (GROWTH_TABLES) ve rules.toml ratchet sayilarinin git HEAD'e gore BUYUMESI. Yalniz
       `--strict` ya da MINEPAINT_FREEZE_STRICT=1 ile engeller: mesru bir muafiyet eklemek mumkun kalir ama
       gorunur bir adimdir (rapor satiri + inceleme). HEAD'de olmayan tablo bos sayilir.
  G28r ratchet asimi: scripts/rules.toml [ratchet.KURAL] icinde dosyanin gercek sayisi donmus sayiyi asti
  G28s bayat muafiyet: donmus sayi gercekten buyuk / dosyada 0 ihlal; ya da "burada izinli" listesinin
       (EXT_BOUNDARY, BIND_BOUNDARY, CAP_SITES, TEXT_C_ALLOWED, R16_LOOP_ALLOWED,
       NONTERM_ALLOWED, G04_ALLOWED, BOUNDED_RECURSION) bir satiri artik hicbir ihlali muaf tutmuyor. ASSUME_OWNERS / ASSUME_ALLOWED zaten tam
       sayi esitligiyle denetlenir (G03, R2). Bayat denetimi yalniz tam agacta (`--src` yokken) kosar.

Kapsam tablosu (Faz 9 madde 2): bu dosyanin her kurali metin taramasidir; ayni kurali metin disinda goren ikinci
zorlayici varsa yazilidir. "AST" = scripts/check_ast.py ayni kimlikli dedektor (patsopt --jsonize-2 seviye-2 dugumu;
regex kurali yerinde kalir, kapsam yalniz buyur: cok satirli yazim, `| (_) =>`, `val _: T =`, `@(p, q)` joker demeti,
include/makro ile gelen kod); "C" = scripts/check_tailcall.py uretilen C taramasi. "metin kurali" = bilgi AST'de ve
uretilen C'de yok (yorum, dize icerigi, statik tip ifadesi, dosya uzantisi, kapi tablosu); yalniz bu dosya zorlar.
  kural  ikinci zorlayici                                         etiket
  R1     AST R1 (%{: D2Cextcode), G01 ($UNSAFE), G02 (castfn), G06 ($extfcall)       AST
  R2     AST G03 (assume adi/sahibi/tek), C T005 (ATSassume tek birimde)             AST + C
  R3     AST G02 (praxi, primplementsiz prfun), AST R3 (extern prfun)                 AST
  R4     AST R4                                                                       AST
  R5     AST G11/G11x, C T001                                                         AST + C
  R6     AST G05 (CK_case_neg)                                                        AST
  R7     AST R7 (Some/None kurucusu); `Option(` tip adi statik                        AST + metin kurali (tip adi)
  R8     AST R8                                                                       AST
  R9     AST R9 (bildirim adi)                                                        AST
  R10    AST R10                                                                      AST
  R11    AST R11 (bildirim adlari; stderr/fprint kullanim adlari)                     AST
  R13    AST R13 (erisici adlari); MpText/... tip adlari statik                       AST + metin kurali (tip adi)
  R14    AST R14                                                                      AST
  R15    AST R15 (kol deseni P2Tany)                                                  AST
  R16    -- (C dosyasi; zaten G17 her C dosyasini reddeder)                           metin kurali
  R18    AST R18 (EFF_* kurucu kullanimi, kaldirilan adlar); dataprop tanimi metin    AST + metin kurali (tanim)
  R19    -- (Text/TextAt baglama imzasi: statik tip ifadesi)                          metin kurali
  G01    AST G01                                                                      AST
  G02    AST G02; castvwtp* unsafe.sats'siz cozulmez (AST G01), $solver_assert statik  AST + metin kurali
  G03    AST G03, C T005                                                              AST + C
  G03f   -- (D2Efloat jsonize'da ignored; literal metni <-> FLit tablosu)             metin kurali
  G03d   C T004 (her kayan bolme atspre_g0float_div_*; kesin ikiz)                    C
  G04    AST G04                                                                      AST
  G05    AST G05 (CK_case, VK_val_neg, D2Eshowtype)                                   AST
  G05b   AST G05b (kol deseni P2Tvar / degisken demeti, kardes kollar sabit mi)       AST
  G06    AST G06; ptr0_get/set unsafe.sats'siz cozulmez (AST G01)                     AST
  G06b   AST G06b ($extval); $extype/$extype_struct/$extkind/extern val statik        AST + metin kurali
  G08    AST G08 (D2Cdatdecs + kurucu tipi)                                           AST
  G11    AST G11/G11x, C T001                                                         AST + C
  G12    C T001 (BOUNDED_RECURSION bos: uretilen C cagri grafinda hic cevrim yok)     C
  G13    AST G13 (cagri adi)                                                          AST
  G14b   -- (gerekce yorumu; yorumlar AST'de yok)                                     metin kurali
  G14c   -- (log dizesinin icerigi)                                                   metin kurali
  G15    AST G15 (d2cst_type donusu S2Ecst int)                                       AST
  G16    AST G16 (d2cst_extdef mac/ext/sta)                                           AST
  G17    -- (dosya uzantisi)                                                          metin kurali (dosya)
  G18f   -- (bicim dizesi icerigi <-> adaptor; bicim C'de parametre, -Wformat goremez) metin kurali
  G26    AST G26 (D2Cvaldecs deseni P2Tany / `_ad`)                                   AST
  G31    AST G31 (c_memcpy adi, mac#memcpy); sahibin tam imzasi metin                 AST + metin kurali (imza)
  G33    -- (dize literali / `string` tip adi; ekran yazisi resim tablosundan)         metin kurali
  G34    -- (uretilmis dosya basligi <-> liste sha256)                                metin kurali (dosya)
  G35    -- (GL karisim cagrisinin yeri; tip ikizi BlendEq(s, d) sys/units.sats)      metin kurali
  G28    -- (kapi tablolarinin git HEAD'e gore buyumesi)                              metin kurali (tablo)
  G28r   -- (rules.toml ratchet)                                                      metin kurali (tablo)
  G28s   -- (bayat tablo satiri)                                                      metin kurali (tablo)
scripts/gate_mutation.py her kural kimligine (bu tablo dahil) gercek kaynak kopyasinda ihlal enjekte edip ates ettigini
sinar; yeni kural kimligi mutasyon vakasi olmadan eklenirse tarama basarisiz olur.

Ratchet: rules.toml'da `[ratchet.KURAL]` tablosu olan kuralin ihlalleri tek tek engellemez (rapor olarak
yazilir); engelleme G28r/G28s'tedir. `--freeze KURAL` tabloyu bugunku sayilardan yeniden uretir (kod
duzeltildikce kucultmek icin; yeni bir kurali dondurmak da buyume sayilmaz, cunku onceden tavan yoktu).

Diger secenekler: `--list-non-tail` (G12 listesi), `--freeze KURAL`, `--selftest` (tests/rule_fixtures/
fiksturleri `// beklenen: KURAL` isaretleriyle G12/G14b/G14c'yi; ratchet, bayat tablo ve HEAD buyume
denetimlerini uydurma girdilerle sinar). check_ast.py bu modulu ice alir (politika tablolari, gate_hits()).
"""
import os
import re
import sys
from collections import Counter, defaultdict

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "src")
EXT = (".dats", ".sats", ".hats", ".cats", ".h", ".c")
ATS_EXT = (".dats", ".sats", ".hats")
C_EXT = (".cats", ".h", ".c")

# Kural kipleri: "block" (engelleyici) ya da "report" (yalniz yazilir). Eski R* kurallari engelleyicidir.
# Yeni bir kural ihlalliyken eklenecekse "report" ile baslar; ihlal 0'a inince "block" yapilir.
RULE_MODE = {
    "G01": "block",
    "G02": "block",
    "G03": "block",
    "G03f": "block",
    "G18f": "block",
    "G04": "block",
    "G05": "block",
    "G05b": "block",
    "G06": "block",
    "G06b": "block",
    "G08": "block",
    "G11": "block",
    "G13": "block",
    "G03d": "block",
    "G15": "block",
    "G16": "block",
    "G17": "block",
    "G26": "block",
    "G12": "block",
    "G14b": "block",
    "G14c": "block",
    "G31": "block",
    "G32": "block",
    "G33": "block",
    "G34": "block",
    "G35": "block",
    "G28": "report",    # HEAD'e gore tablo buyumesi: yalniz --strict / MINEPAINT_FREEZE_STRICT=1 ile engeller
    "G28r": "block",
    "G28s": "block",
}
STRICT = False
violations = []   # (kural, metin)


def report(rule, path, n, msg, raw=""):
    text = "%s %s:%d %s" % (rule, rel(path), n, msg)
    if raw:
        text += ": " + raw.strip()
    violations.append((rule, path, text))
    hits.append((rule, rel(path), n))


hits = []   # (kural, goreli_yol, satir): check_ast.py gate=MISSED karsilastirmasi ve ratchet sayimi icin
# Muafiyet tablosunun KULLANILDIGI yerler: tablo -> Counter(anahtar). Kullanilmayan tablo satiri bayattir (G28s).
table_use = defaultdict(Counter)


def is_blocking(rule):
    if STRICT:
        return True
    if rule == "G28":
        return os.environ.get("MINEPAINT_FREEZE_STRICT", "0") == "1"
    if rule in RATCHET:
        return False   # donmus kural: tek tek ihlal yazilir, engelleme G28r/G28s'tedir
    return RULE_MODE.get(rule, "block") == "block"


def files():
    for d, _, fs in os.walk(SRC):
        for f in sorted(fs):
            if f.endswith(EXT):
                yield os.path.join(d, f)


def rel(p):
    return os.path.relpath(p, ROOT)


# --- yorum / dize maskesi -------------------------------------------------------------------------

CHAR_RE = re.compile(r"'(\\[^'\n]{1,4}|[^\\'\n])'")


def mask_source(text, ats):
    """(kod, ciplak, yorum_satirlari) dondurur. kod: yorumlar bosluk; ciplak: yorum + dize + karakter
    sabiti bosluk; yorum_satirlari: yorum karakteri iceren 0 tabanli satir indeksleri."""
    n = len(text)
    cmt = []   # (bas, son) yorum araliklari
    lit = []   # (bas, son) dize/karakter araliklari (tirnaklar dahil)
    i = 0
    while i < n:
        c = text[i]
        if ats and text.startswith("////", i):
            cmt.append((i, n))
            break
        if text.startswith("//", i):
            j = text.find("\n", i)
            j = n if j < 0 else j
            cmt.append((i, j))
            i = j
            continue
        if text.startswith("/*", i):
            j = text.find("*/", i + 2)
            j = n if j < 0 else j + 2
            cmt.append((i, j))
            i = j
            continue
        if ats and text.startswith("(*", i) and not text.startswith("(*)", i):
            d = 0
            j = i
            while j < n:
                if text.startswith("(*", j):
                    d += 1
                    j += 2
                elif text.startswith("*)", j):
                    d -= 1
                    j += 2
                    if d == 0:
                        break
                else:
                    j += 1
            cmt.append((i, j))
            i = j
            continue
        if c == '"':
            j = i + 1
            while j < n and text[j] != '"':
                j += 2 if text[j] == "\\" else 1
            j = min(n, j + 1)
            lit.append((i, j))
            i = j
            continue
        if c == "'":
            m = CHAR_RE.match(text, i)
            if m:
                lit.append((i, m.end()))
                i = m.end()
                continue
        i += 1

    def blank(chars, spans):
        for a, b in spans:
            for k in range(a, b):
                if chars[k] != "\n":
                    chars[k] = " "

    code = list(text)
    blank(code, cmt)
    bare = list(code)
    blank(bare, lit)
    cmt_lines = set()
    for a, b in cmt:
        first = text.count("\n", 0, a)
        cmt_lines.update(range(first, first + text.count("\n", a, b) + 1))
    return "".join(code), "".join(bare), cmt_lines


class Src:
    def __init__(self, path, text):
        self.path = path
        self.raw = text.split("\n")
        code, bare, self.cmt_lines = mask_source(text, path.endswith(ATS_EXT))
        self.code = code.split("\n")
        self.bare = bare.split("\n")
        self.bare_text = bare
        self.code_text = code
        self.ats = path.endswith(ATS_EXT)


# --- eski kurallar (R*) ---------------------------------------------------------------------------

def check_tokens(s):
    path = s.path
    for n, raw in enumerate(s.raw, 1):
        l = s.code[n - 1]
        b = s.bare[n - 1]
        if re.search(r"\$UNSAFE|\bcastfn\b|\$extfcall", b) or re.search(r"%\{", l):
            report("R1", path, n, "yasakli simge", raw)
        if re.search(r"\bextern\s+prfun\b", b):
            report("R3", path, n, "extern prfun yasak", raw)
        if re.search(r"\bpraxi\b", b):
            report("R3", path, n, "praxi yasak (aksiyom yok; prfun + primplement kullanin)", raw)
        if re.search(r"\bmp_id_ptr\b", b) and path.endswith((".dats", ".hats")):
            report("R4", path, n, "mp_id_ptr yalniz .sats", raw)
        if re.search(r"\bOption\(|\bSome\(|\bNone\(\)", b):
            report("R7", path, n, "kutulu Option/Some/None yasak (bellek sizintisi)", raw)
        if re.search(r"\bfun\s+gl(?!X)[A-Z]\w*\s*[({]", b) and not path.endswith("gfx_gl/gl_io.sats"):
            report("R9", path, n, "GL bildirimi yalniz gl_io.sats", raw)
        if re.search(r"\bfun\s+glX\w*\s*[({]", b) and not path.endswith("surf_gl_x11/glx.sats"):
            report("R9", path, n, "glX bildirimi yalniz glx.sats", raw)
        if re.search(r'"mac#(?:ID3D1|IDXGI|D3D)', l) and not path.endswith(DX_FACES):
            report("R9", path, n, "Direct3D/DXGI bildirimi yalniz gfx_dx/d3d.sats ve surf_dx_win32/dxgi.sats", raw)
        if re.search(r"\b(malloc|free|memset|realloc)\(", b) and not path.endswith("sys/libc.dats"):
            report("R10", path, n, "ham bellek cagrisi yalniz libc.dats", raw)
        if re.search(r"\bfun\s+(X[A-Z]\w*|mp_x_\w+|mp_XCreateWindow|c_xi2_\w+)\s*[({]", b) and not path.endswith("win_x11/x_io.sats"):
            report("R11", path, n, "X11 bildirimi yalniz x_io.sats", raw)
        if re.search(r"\bfun\s+(fopen|fclose|fgets|fputs|fflush|fileno|fsync|rename|perror|fseek|ftell|rewind|getenv|mkdir)\s*[({]", b) and not path.endswith("sys/fs_io.sats") and not OS_BACKEND_RE.search(path):
            report("R11", path, n, "dosya/ortam bildirimi yalniz fs_io.sats ve src/os_*", raw)
        if re.search(r"\bfun\s+(gettimeofday|clock_gettime|usleep)\s*\(", b) and not OS_BACKEND_RE.search(path):
            report("R11", path, n, "zaman bildirimi yalniz src/os_*", raw)
        if path.endswith((".dats", ".hats")) and re.search(r"\b(stderr_ref|stdout_ref|fprint\w*!?|println!?|prerr\w*)\b", b) and not OS_LOG_RE.search(path):
            report("R11", path, n, "stderr/stdout yazimi yalniz src/os_*/os_log.dats (LOG_IO)", raw)
        if re.search(r"\b(MpText|MpXEvent|MpSwa|MpHints|MpDisplay|MpVisual|MpXVisual|MpGlCtx)\b|\b(text_of|xev_of|swa_of|hints_of|buf_ptr|dpy_of|text_str)\(", b):
            report("R13", path, n, "odunc gorunum tipi yasak (sahipli Text/XEvent degeri/Display kullanin)", raw)
        if re.search(r"\b(%s)\(" % LIFECYCLE, b) and path.endswith((".dats", ".hats")) and not path.endswith(LIFECYCLE_OWNERS):
            report("R14", path, n, "yasam dongusu cagrisi yalniz x11_window.dats (GLX baglami: surf_gl_x11/surf_gl_x11.dats; EGL/GBM: surf_gl_wl/surf_gl_wl.dats; D3D11 aygiti: surf_dx_win32/surf_dx_win32.dats)", raw)
        # Etki kaniti kuruculari yalniz kaynagi acan sahip dosyada (yerel dataview; disarida zaten gorunmez).
        if path.endswith((".dats", ".hats")) and re.search(r"\bEFF_(CONN|GFX|LOG|CLOCK|FS)\b", b):
            if not path.endswith(CAP_SITES):
                report("R18", path, n, "etki kaniti kurucusu (EFF_*) yalniz kaynagi acan sahip modulde (CAP_SITES)", raw)
            else:
                table_use["CAP_SITES"][next(c for c in CAP_SITES if path.endswith(c))] += 1
        # Genel kanit uretme/yakma islevi ve yetki onermesi kaldirildi: adlari geri gelemez.
        for m in re.finditer(r"\b(cap_mint|cap_burn|CAP_AUTH_\w+|CAP_OWNER)\b", b):
            report("R18", path, n, "%s kaldirildi: etki kaniti yalniz sahibin yerel dataview kurucusuyla uretilir" % m.group(0), raw)
        if re.search(r"\bairlock_[a-z0-9]*_n\b|\bairlock_alloc\b", b):
            report("R8", path, n, "ptr tamponu hava kilidi yasak (tipli arrayref kullanin)", raw)
        if s.ats and re.search(r"\bcase-", b):
            report("R6", path, n, "case- yasak", raw)


TEXT_C_ALLOWED = ("sscanf", "fopen", "fputs", "rename", "mkdir", "unlink", "shm_open", "shm_unlink", "open")
# R19 (bildirim duzeyinde, cok satirli): bir C baglamasi (mac#/ext#, ATS'te gerceklenmeyen) muhurlu metni (Text(n) /
# TextAt(l, n) / text_v) yalniz odunc alabilir ve yalniz TEXT_C_ALLOWED'daki salt okurlar alir; hicbir C baglamasi
# Text uretemez (`>> Text`/`>> TextAt` ya da donus tipi Text): muhur yalniz ATS'tedir (sys/libc.dats text_seal).
# Yazicilar muhursuz `!TextRaw(n)` / `!TextRawAt(l, n)` odunc alir.
R19_TEXT_RE = re.compile(r"\b(?:Text|TextAt)\(|\btext_v\(")
R19_MAKE_RE = re.compile(r">>\s*(?:Text|TextAt)\(|\)\s*:\s*(?:<[^>]*>\s*)?(?:\[[^\]]*\]\s*)?(?:Text|TextAt)\(")


# G31: tek memcpy okuma baglamasi (win_x11/xlib_copy.sats sozlesmesi).
MEMCPY_OWNER = "src/win_x11/xlib_copy.dats"
MEMCPY_SIG_RE = re.compile(r"extern\s+fun\s+c_memcpy\s*\{a:t0p\}\s*\(\s*dst:\s*&a\?\s*>>\s*a\s*,\s*src:\s*ptr\s*,"
                           r"\s*n:\s*size_t\(sizeof\(a\)\)\s*\)\s*:<!wrt>\s*ptr\s*=\s*\"mac#memcpy\"")


def check_memcpy_binding(srcs):
    for path, s in srcs.items():
        if not s.ats:
            continue
        r = rel(path)
        for n, raw in enumerate(s.raw, 1):
            b = s.bare[n - 1]
            code = s.code_text.split("\n")[n - 1] if n - 1 < len(s.code_text.split("\n")) else raw
            if re.search(r"\bc_memcpy\b", b) or '"mac#memcpy"' in code:
                if r != MEMCPY_OWNER and not r.startswith("tests/rule_fixtures/g31_owner"):
                    report("G31", path, n, "memcpy okuma baglamasi yalniz %s (win_x11/xlib_copy.sats sarmalayicilari)" % MEMCPY_OWNER, raw)
        if r == MEMCPY_OWNER or r.startswith("tests/rule_fixtures/g31_owner"):
            decls = len(re.findall(r"\bextern\s+fun\s+c_memcpy\b", s.bare_text))
            good = len(MEMCPY_SIG_RE.findall(re.sub(r"\s+", " ", s.code_text)))
            if decls != 1 or good != 1:
                report("G31", path, 1, "c_memcpy tek bildirim ve tam imza olmali (bildirim=%d, imza uyan=%d)" % (decls, good))


# R9: Direct3D 11 / DXGI baglamalarinin iki C yuzu.
DX_FACES = ("gfx_dx/d3d.sats", "surf_dx_win32/dxgi.sats")
# R14: ekran ve cizim baglami yasam dongusunun sahipleri.
LIFECYCLE_OWNERS = ("win_x11/x11_window.dats", "surf_gl_x11/surf_gl_x11.dats", "surf_gl_wl/surf_gl_wl.dats", "surf_dx_win32/surf_dx_win32.dats")
LIFECYCLE = (r"XOpenDisplay|XCloseDisplay|glXCreateContext|glXDestroyContext|eglCreateContext|eglDestroyContext|eglTerminate|"
             r"gbm_create_device|gbm_device_destroy|D3D11CreateDevice|CreateSwapChainForHwnd")

def check_text_bindings(srcs):
    impl = ats_implemented(srcs)
    for path, s in srcs.items():
        if not s.ats:
            continue
        text = s.code_text
        for line, name, kind, cname in binding_decls(s):
            if name in impl or cname in impl:
                continue
            # bildirim metni: en yakin fun/fn/fnx anahtar sozcugunden baglama dizesine
            end = sum(len(x) + 1 for x in text.split("\n")[:line])
            starts = [m.start() for m in re.finditer(r"\b(?:fun|fn|fnx|val)\s", text[:end])]
            decl = text[starts[-1]:end] if starts else ""
            raw = s.raw[line - 1]
            if R19_MAKE_RE.search(decl):
                report("R19", path, line, "C baglamasi Text uretemez (muhur yalniz ATS'te: text_seal): %s" % cname, raw)
            elif R19_TEXT_RE.search(decl):
                if cname in TEXT_C_ALLOWED:
                    table_use["TEXT_C_ALLOWED"][cname] += 1
                else:
                    report("R19", path, line, "Text(n) degismezi (NUL sonlu): yalniz izinli C salt okurlari Text alir (%s)" % cname, raw)
# R18 kurucu yerleri = WIN_IO / ENV_IO assume sahipleri (ASSUME_OWNERS); tip zaten baska yerde uretimi reddeder.
CAP_SITES = ("window/window.dats", "sys/effect_root.dats")


def check_misc(s):
    path = s.path
    for n, raw in enumerate(s.raw, 1):
        b = s.bare[n - 1]
        if path.endswith((".dats", ".hats")) and re.search(r"\|\s*_\s*=>", b):
            report("R15", path, n, "joker kolu yasak", raw)
        if path.endswith(C_EXT) and re.search(r"\b(for|while)\s*\(", b):
            fn_name = c_enclosing_function(s.bare, n - 1)
            allowed = R16_LOOP_ALLOWED.get(rel(path), ())
            if fn_name in allowed:
                table_use["R16_LOOP_ALLOWED"]["%s:%s" % (rel(path), fn_name)] += 1
            else:
                report("R16", path, n, "C tarafinda algoritma yasak (fonksiyon: %s)" % fn_name, raw)


# R16: C'de dongu yalniz bu (dosya -> fonksiyon adlari) sinir korumalarinda. Liste yalniz kuculur; dongusu
# kalmayan ya da artik var olmayan satir G28s (bayat muafiyet) hatasidir.
# Bos: airlock_cstr_len (strnlen + ATS siniri, sys/airlock.hats) ve kare dongusu (events.dats app_drive, NONTERM_ALLOWED)
# ATS'e tasindi; C'de dongu kalmadi.
R16_LOOP_ALLOWED = {
}

C_FUNC_HDR = re.compile(r"^(?:static\s+|inline\s+|extern\s+|const\s+|unsigned\s+|signed\s+|MP_NORETURN\s+)*[A-Za-z_][\w\s\*]*?\b(\w+)\s*\([^;]*$")


def c_enclosing_function(lines, idx):
    """C kaynaginda idx satirini iceren fonksiyonun adi: geriye dogru sutun 0'da baslayan ilk fonksiyon basligi."""
    for j in range(idx, -1, -1):
        l = lines[j]
        if l[:1] and l[:1] not in " \t{}#" and not l.startswith(("return", "}")):
            m = C_FUNC_HDR.match(l)
            if m and m.group(1) not in ("if", "while", "for", "switch", "return", "sizeof"):
                return m.group(1)
    return "?"


ASSUME_RE = re.compile(r"^\s*assume\s+(\w+)")


# Sahipli (dogrusal) tip basina tek `assume`, sahip modulde. dosya -> beklenen sayi.
ASSUME_ALLOWED = {
    "window/window.dats": 1,   # WIN_IO (Display/GlCtx/Vis assume'suz C tutamaclari; MpApp saydam datavtype)
    "win_x11/xi2.dats": 1,         # Xi2State (DevList assume'suz C tutamaci)
    "sys/effect_root.dats": 1, # ENV_IO
    "canvas/layer.dats": 1,    # LayerArena (katman yuvasi = canvas tutamaci; ayri katman tutamaci yok)
    "canvas/canvas.dats": 2,   # CanvasId + CanvasArena(n, nb) (yasiyor <=> c < n statik)
    "draw_engine/brush.dats": 2,    # BrushId + BrushArena(n) (sayi indeksli; yasiyor <=> b < n statik)
    "sys/nzfloat.dats": 1,     # NzF (kayan on kosul tipi; kurucular mevcut korumalarin aynisi)
}

# G03: ad -> sahip dosya. Temsil assume'lari YOKTUR (eski 8: Display, GlCtx, Vis, DevList, FileP adres indeksli
# assume'suz C tutamaclari; Text/TextRaw gercek gorunumlu saydam tipler; Buf kalkti, X yapilari $extype_struct).
#  * etki kaniti assume'lari (2): WIN_IO / ENV_IO sahip dosyada yerel bir dataview'a acilir (calisma zamani temsili ve
#    aksiyomu yoktur). Bu tablonun "tek sahip" kurali, etki kanitinin sahip disinda TIPCE uretilememesinin dayanagidir.
ASSUME_OWNERS = {
    "ENV_IO": "src/sys/effect_root.dats",
    "WIN_IO": "src/window/window.dats",
    # Tutamac assume'lari (2; egri arenasinin yuvalari firca yuvasina sabit, katman yuvasi canvas tutamacinin kendisi:
    # ikisinin de ayri tutamaci yok): soyut duz tutamac tipi (abst@ype X(i) = int) temsilini (int(i)) yalniz arena
    # sahibine acar; baska modulde tutamac turleri karistirilamaz, tamsayidan uydurulamaz ve tamsayi islemi yapilamaz.
    # C ABI'si int. Gecerlilik statik sayidir: BrushId(b) b < n (BrushArena(n)), CanvasId(c) c < n (CanvasArena(n, nb)).
    "CanvasId": "src/canvas/canvas.dats",
    "BrushId": "src/draw_engine/brush.dats",
    # Durum sahibi assume'lari (4; InputState saydam datavtype oldu; G25: surec omurlu global yok; BrushArena(n) firca sayisiyla indeksli): dogrusal kutu (datavtype) icindeki dogrusal kayit;
    # kabuk acar, odunc verir, kapanista birakir. Temsil yalniz sahip dosyada acik; ham ptr/aksiyom yoktur.
    "BrushArena": "src/draw_engine/brush.dats",
    "LayerArena": "src/canvas/layer.dats",
    "CanvasArena": "src/canvas/canvas.dats",
    "Xi2State": "src/win_x11/xi2.dats",
    # Kayan on kosul assume'u (1): NzF(s) = float; degismez (s>=0: != +-0, s>=1: > 0, s>=2: >= 1; her sinifta NaN
    # olabilir) assume satirinda yazili. Kurucular cagri yerlerindeki mevcut karsilastirmanin aynisidir; literal
    # tablosunun metin <-> statik deger baglantisi G03f'tedir.
    "NzF": "src/sys/nzfloat.dats",
}


# --- G03f: kayan literal tablosu ----------------------------------------------------------------------------
FLIT_FACE = "src/sys/nzfloat.sats"
FLIT_OWNER = "src/sys/nzfloat.dats"
# G03d: kayan bolme adlari ve literal islenenli `/` (yorum/dize maskeli metinde).
FLOAT_DIV_NAME_RE = re.compile(r"\b(?:g[01]float_div\w*|mp_nzf_div_\w+|[fd]_div)\b")
_FLT = r"~?\d+\.\d*(?:[eE][-+]?\d+)?[fF]?"
FLOAT_DIV_LIT_RE = re.compile(r"(?:" + _FLT + r"\s*/(?![/*])|(?<![/*(])/\s*\(?\s*" + _FLT + r")")


def f32_nearest(q):
    """Fraction q'ya en yakin binary32 (cift-yuvarlama yok: aday komsular TAM kesirle karsilastirilir)."""
    import struct
    from fractions import Fraction
    def f32(x):
        return struct.unpack("<f", struct.pack("<f", x))[0]
    def step(x, up):
        bits = struct.unpack("<I", struct.pack("<f", x))[0]
        if x == 0.0:
            bits = 1 if up else 0x80000001
        elif (x > 0) == up:
            bits += 1
        else:
            bits -= 1
        return struct.unpack("<f", struct.pack("<I", bits))[0]
    c = f32(float(q))
    cands = [c, step(c, True), step(c, False)]
    best = min(cands, key=lambda v: (abs(Fraction(v) - q), struct.unpack("<I", struct.pack("<f", v))[0] & 1))
    return best


def check_flit_table(srcs):
    from fractions import Fraction
    face = next((s for p, s in srcs.items() if rel(p) == FLIT_FACE), None)
    owner = next((s for p, s in srcs.items() if rel(p) == FLIT_OWNER), None)
    if face is None or owner is None:
        return
    decl = {m.group(1): (int(m.group(2).replace("~", "-")), int(m.group(3)), m.start())
            for m in re.finditer(r"\|\s*(FL_\w+)\(\s*(~?\d+)\s*,\s*(\d+)\s*\)\s*of\s*\(\)", face.code_text)}
    arms = {m.group(1): (m.group(2), m.start())
            for m in re.finditer(r"\|\s*(FL_\w+)\(\)\s*=>\s*(~?\d+\.\d*)f\b", owner.code_text)}
    def line_of(s, off):
        return s.code_text.count("\n", 0, off) + 1
    # flit_dval (double) kollari: her kolun metni flit_val kolunun `f` soneksiz hali (ayni tam deger n/d); kume esit.
    darms = {m.group(1): (m.group(2), m.start())
             for m in re.finditer(r"\|\s*(FL_\w+)\(\)\s*=>\s*(~?\d+\.\d*)[ \t]*$", owner.code_text, re.M)}
    if darms:
        for name in sorted(set(darms) ^ set(arms)):
            where, off = (owner, darms[name][1]) if name in darms else (owner, arms[name][1])
            report("G03f", where.path, line_of(where, off), "FLit kurucusu %s flit_val ve flit_dval kollarinda esit degil" % name)
        for name in sorted(set(darms) & set(arms)):
            if darms[name][0] != arms[name][0]:
                report("G03f", owner.path, line_of(owner, darms[name][1]),
                       "FLit %s: double literal %s float literal %sf ile ayni metin degil" % (name, darms[name][0], arms[name][0]))
    for name in sorted(set(decl) ^ set(arms)):
        where, off = (face, decl[name][2]) if name in decl else (owner, arms[name][1])
        report("G03f", where.path, line_of(where, off), "FLit kurucusu %s yuzde ve flit_val kollarinda esit degil" % name)
    vals = [(Fraction(0), "0"), (Fraction(1), "1")]
    for name in sorted(set(decl) & set(arms)):
        n, d, off = decl[name]
        q = Fraction(arms[name][0].replace("~", "-"))
        if d <= 0 or q != Fraction(n, d):
            report("G03f", owner.path, line_of(owner, arms[name][1]),
                   "FLit %s: literal %s tam olarak %d/%d degil" % (name, arms[name][0], n, d))
        vals.append((q, name))
    vals = sorted(set(vals))
    for (q1, a), (q2, b) in zip(vals, vals[1:]):
        if q1 != q2 and not f32_nearest(q1) < f32_nearest(q2):
            report("G03f", owner.path, 1, "FLit binary32 sirasi korunmuyor: %s (%s) ve %s (%s)" % (a, q1, b, q2))



# --- G18f: snprintf bicim dizesi <-> adaptor arguman turleri --------------------------------------------
FMT_ADAPTORS = {"mp_snprintf_i": "d", "mp_snprintf_f": "f", "mp_snprintf_fff": "fff", "mp_snprintf_ifff": "dfff"}
FMT_ARG = 2   # (tampon, kapasite, bicim, ...)
FMT_OWNER = "src/sys/text_io.dats"   # adaptorlerin kendisi (bicim parametredir)
FMT_CONV_RE = re.compile(r"%%|%([-+ #0]*)(\d*|\*)(?:\.(\d*|\*))?(hh|h|ll|l|L|z|j|t)?([a-zA-Z])")
FMT_STR_RE = re.compile(r'^"((?:[^"\\]|\\.)*)"$')


def fmt_kinds(lit):
    """Bicim dizesinin donusum turleri ("d"/"f") ya da None (desteklenmeyen donusum)."""
    out = ""
    for m in FMT_CONV_RE.finditer(lit):
        if m.group(0) == "%%":
            continue
        if "*" in (m.group(2) or "") or "*" in (m.group(3) or "") or m.group(4):
            return None
        conv = m.group(5)
        if conv in "di":
            out += "d"
        elif conv in "xX":
            out += "d"   # int arguman, isaretsiz onaltilik gosterim: negatif olmayan int icin tanimli (hex alani 0..0xFFFFFF)
        elif conv in "fFeEgG":
            out += "f"
        else:
            return None
    return out


def call_args(text, open_idx):
    """text[open_idx] == '(' icin ust duzey argumanlar ve kapanis indeksi (dize sabitleri atlanir)."""
    depth, i, start, args, n = 0, open_idx, open_idx + 1, [], len(text)
    while i < n:
        c = text[i]
        if c == '"':
            j = i + 1
            while j < n and text[j] != '"':
                j += 2 if text[j] == "\\" else 1
            i = j + 1
            continue
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
            if depth == 0:
                args.append(text[start:i].strip())
                return args, i
        elif c == "," and depth == 1:
            args.append(text[start:i].strip())
            start = i + 1
        i += 1
    return args, n


def check_fmt_strings(srcs):
    ats = {p: s for p, s in srcs.items() if p.endswith((".dats", ".hats")) and rel(p) != FMT_OWNER}
    # fonksiyon adi -> (dosya, govde metni) ve parametre adlari (sutun-0 fn/fun/implement)
    defs = {}
    for p, s in ats.items():
        text = s.code_text
        for m in re.finditer(r"^(?:fn|fun|implement)\s+(?:\{[^}]*\}\s*)*(\w+)\s*(?:\{[^}]*\}\s*)*\(", text, re.M):
            args, close = call_args(text, m.end() - 1)
            nxt = re.search(r"^(?:fn|fun|implement|and|val|typedef|datatype|datavtype|extern|#)\b", text[close:], re.M)
            body = text[close:close + nxt.start()] if nxt else text[close:]
            params = [re.split(r"[:\s]", a.split("|")[-1].strip())[0] for a in args]
            defs.setdefault(m.group(1), (p, body, params, text.count("\n", 0, m.start()) + 1))
    pending = [(a, k) for a, k in FMT_ADAPTORS.items()]
    seen = set()
    while pending:
        fname, kinds = pending.pop()
        if (fname, kinds) in seen:
            continue
        seen.add((fname, kinds))
        for p, s in ats.items():
            text = s.code_text
            for m in re.finditer(r"\b%s\s*\(" % re.escape(fname), text):
                if re.search(r"(?:fn|fun|implement)\s+(?:\{[^}]*\}\s*)*$", text[:m.start()]):
                    continue   # tanim satiri
                args, _ = call_args(text, m.end() - 1)
                ln = text.count("\n", 0, m.start()) + 1
                idx = FMT_ARG if fname in FMT_ADAPTORS else kinds_arg.get(fname, -1)
                if idx < 0 or idx >= len(args):
                    report("G18f", p, ln, "%s: bicim argumani bulunamadi" % fname)
                    continue
                a = args[idx]
                lit = FMT_STR_RE.match(a)
                encl = next(((n, d) for n, d in defs.items() if d[0] == p and d[3] <= ln and n != fname
                             and ln - d[3] < 400 and d[1] and text.find(d[1]) <= m.start() < text.find(d[1]) + len(d[1])),
                            None)
                if lit:
                    lits = [lit.group(1)]
                elif re.match(r"^\w+$", a) and encl and a in encl[1][2]:
                    kinds_arg[encl[0]] = encl[1][2].index(a)
                    pending.append((encl[0], kinds))
                    continue
                elif re.match(r"^(\w+)\s*\(.*\)$", a, re.S) and re.match(r"^(\w+)", a).group(1) in defs:
                    body = defs[re.match(r"^(\w+)", a).group(1)][1]
                    raw_body = srcs[defs[re.match(r"^(\w+)", a).group(1)][0]].code_text
                    lits = re.findall(r'=>\s*"((?:[^"\\]|\\.)*)"', body)
                    if not lits:
                        report("G18f", p, ln, "%s: bicim dizesi kaynagi %s sabit dondurmuyor" % (fname, a))
                        continue
                else:
                    report("G18f", p, ln, "%s: bicim argumani dize sabiti degil, denetlenemedi: %s" % (fname, a))
                    continue
                for l in lits:
                    if fmt_kinds(l) != kinds:
                        report("G18f", p, ln, "%s: bicim \"%s\" donusumleri %s, adaptor %s ister" % (fname, l, fmt_kinds(l), kinds))


kinds_arg = {}


def check_assume(srcs):
    found = {}
    names = defaultdict(list)
    for path, s in srcs.items():
        for n, l in enumerate(s.bare, 1):
            m = ASSUME_RE.match(l)
            if not m:
                continue
            names[m.group(1)].append((path, n))
            key = next((k for k in ASSUME_ALLOWED if path.endswith(k)), None)
            if key is None:
                report("R2", path, n, "izinsiz assume")
            else:
                found[key] = found.get(key, 0) + 1
    for key, want in ASSUME_ALLOWED.items():
        if found.get(key, 0) != want:
            violations.append(("R2", key, "R2 %s icinde tam %d assume beklenir, bulundu: %d" % (key, want, found.get(key, 0))))
    for name, sites in names.items():
        owner = ASSUME_OWNERS.get(name)
        for path, n in sites:
            if owner is None:
                report("G03", path, n, "assume %s tabloda yok (ASSUME_OWNERS)" % name)
            elif rel(path) != owner:
                report("G03", path, n, "assume %s yalniz %s icinde" % (name, owner))
    for name, owner in ASSUME_OWNERS.items():
        cnt = len(names.get(name, []))
        if cnt != 1:
            violations.append(("G03", owner, "G03 %s: assume %s tam bir kez beklenir, bulundu: %d" % (owner, name, cnt)))


# G04: `g1ofg0*`/`g0ofg1*` yalniz bu dosyalarda (airlock_int'in govdesi prelude'un g1ofg0'udur). Liste yalniz kuculur.
G04_ALLOWED = (
    "src/sys/airlock.hats",
)

# --- R5 ozyineleme --------------------------------------------------------------------------------

# R5/G11: metriksiz (sonlanmayan) ozyinelemenin TEK izni: adlandirilmis `dosya:fonksiyon`. Uygulamanin kare dongusu
# surucusudur: `app_step` toplam bir kare adimidir, `app_drive` onu kullanici cikana kadar tekrarlar (basligi `!ntm`/`!all`
# etkisini acikca tasir; ozyineleme kuyruk konumundadir, uretilen C goto'dur: check_tailcall.py T001 cevrimsiz).
# Liste yalniz kuculur; satir eklemek tasarim karari ister (G28 HEAD'e gore buyumeyi raporlar); satir artik metriksiz
# ozyinelemeli degilse G28s (bayat) hatasidir. check_ast.py G11 ayni listeyi ice alir.
NONTERM_ALLOWED = (
    "src/window/events.dats:app_drive",
)

HDR = re.compile(r"^([ \t]*)(fun|fnx)[ \t]+(?:\{[^}]*\}[ \t]*)*(\w+)")
TOP = re.compile(r"^(fun|fn|fnx|implement|extern|val|datatype|dataviewtype|datavtype|typedef|vtypedef|macdef|staload|#|and|local|overload|stadef|sortdef|praxi|prfun|prfn|primplement|absview|absvtype|abst|assume)")


def header_end(text, start):
    d = 0
    i = start
    n = len(text)
    while i < n:
        c = text[i]
        if c in "([{":
            d += 1
        elif c in ")]}":
            d -= 1
        elif c == "=" and d == 0:
            prev = text[i - 1]
            nxt = text[i + 1] if i + 1 < n else " "
            if prev not in "<>=!:" and nxt not in "=>":
                return i
        i += 1
    return n


def merge_split_headers(lines):
    # `fun {..}` + satir sonu + `ad(`: ad bir sonraki satirdadir; satir sayisi korunur.
    out = list(lines)
    for i in range(len(out) - 1):
        if re.match(r"^(fun|fnx|and)[ \t]+(\{[^}]*\}[ \t]*)*$", out[i]):
            out[i] = out[i].rstrip() + " " + out[i + 1].strip()
            out[i + 1] = ""
    return out


def body_of(lines, text, offs, idx, ind):
    """Basligi idx satirinda, girintisi ind olan tanimin (baslik, govde) metni."""
    he = header_end(text, offs[idx])
    hdr = text[offs[idx]: he]
    eq_line = text[:he].count("\n")
    body = []
    j = eq_line + 1
    while j < len(lines):
        s = lines[j]
        if s.strip():
            li = len(s) - len(s.lstrip())
            st = s.strip()
            top_cont = ind == 0 and re.match(r"(in|end|else|then|\))\b", st if st[0] != ")" else ")")
            if li <= ind and not top_cont:
                break
            if ind == 0 and TOP.match(s):
                break
        body.append(s)
        j += 1
    tail_same = text[he + 1: offs[eq_line + 1] - 1] if eq_line + 1 < len(offs) else ""
    return hdr, tail_same + "\n" + "\n".join(body), j


def line_offsets(lines):
    offs = [0]
    for l in lines:
        offs.append(offs[-1] + len(l) + 1)
    return offs


def check_recursion(s):
    lines = merge_split_headers(s.bare)
    text = "\n".join(lines)
    offs = line_offsets(lines)
    for idx, l in enumerate(lines):
        m = HDR.match(l)
        if not m:
            continue
        ind, name = len(m.group(1)), m.group(3)
        hdr, blob, _ = body_of(lines, text, offs, idx, ind)
        if ".<" in hdr:
            continue
        if not re.search(r"\b%s\s*\(" % re.escape(name), blob):
            continue
        key = "%s:%s" % (rel(s.path), name)
        if key in NONTERM_ALLOWED:
            if re.search(r"!ntm|!all", hdr):
                table_use["NONTERM_ALLOWED"][key] += 1
            else:
                report("R5", s.path, idx + 1, "izinli sonlanmayan fonksiyon %s basliginda `!ntm` etkisi yok" % name)
            continue
        report("R5", s.path, idx + 1, "ozyineleme metriksiz: %s" % name)


# --- G11: fun ... and ... gruplari ----------------------------------------------------------------

GRP = re.compile(r"^([ \t]*)(fun|fnx|and)[ \t]+(?:\{[^}]*\}[ \t]*)*(\w+)")


def fun_groups(s):
    """fun/fnx ... and ... bildirim gruplari: her uye (ad, baslik_satir_idx, metrik_var_mi, govde, govde_ilk_satir_idx).
    govde, basligi kapatan `=`'dan sonraki metindir; ilk satiri govde_ilk_satir_idx'tedir (0 tabanli)."""
    lines = merge_split_headers(s.bare)
    text = "\n".join(lines)
    offs = line_offsets(lines)
    groups = []
    open_by_ind = {}
    for idx, l in enumerate(lines):
        m = GRP.match(l)
        if not m:
            # ayni ya da daha dusuk girintide baska bir bildirim grubu kapatir
            if l.strip():
                li = len(l) - len(l.lstrip())
                for k in [k for k in open_by_ind if k > li or (k == li and not re.match(r"\s*(in|end|else|then|\)|\|)", l))]:
                    if k >= li:
                        open_by_ind.pop(k, None)
            continue
        ind, kw, name = len(m.group(1)), m.group(2), m.group(3)
        hdr, blob, _ = body_of(lines, text, offs, idx, ind)
        eq_line = text[:header_end(text, offs[idx])].count("\n")
        member = (name, idx, ".<" in hdr, blob, eq_line)
        if kw == "and" and ind in open_by_ind:
            open_by_ind[ind].append(member)
        else:
            g = [member]
            groups.append(g)
            open_by_ind[ind] = g
    return groups


def reachable(edges, a):
    """a'dan en az bir adimda ulasilan dugumler (a ancak bir cevrimdeyse icindedir)."""
    seen, stack = set(), [a]
    while stack:
        x = stack.pop()
        for y in edges.get(x, ()):
            if y not in seen:
                seen.add(y)
                stack.append(y)
    return seen


def check_mutual(s):
    groups = fun_groups(s)
    for g in groups:
        if len(g) < 2:
            continue
        names = [m[0] for m in g]
        edges = {m[0]: {o for o in names if re.search(r"\b%s\s*\(" % re.escape(o), m[3])} for m in g}
        # cevrim: bir uyeden kendine >= 2 adimda (ya da dogrudan) donus
        cyclic = any(m[0] in reachable(edges, m[0]) and (edges[m[0]] - {m[0]}) for m in g)
        if not cyclic:
            continue
        for name, idx, has_metric, _, _ in g:
            if not has_metric:
                report("G11", s.path, idx + 1, "karsilikli ozyineleme grubunda metrik yok: %s (grup: %s)" % (name, ", ".join(names)))


# --- G12: kuyruk konumu ---------------------------------------------------------------------------

# G12: kuyruk konumunda OLMAYAN ozyinelemeli cagrinin tek izni. Her satir: (dosya, (fonksiyon adlari), statik sinir,
# gerekce). Satir yalniz kuculur; artik kuyruk-disi cagri icermeyen satir G28s (bayat) hatasidir. Satir eklemek
# tasarim karari ister (G28 HEAD'e gore buyumeyi raporlar).
BOUNDED_RECURSION = [
]

TOK_RE = re.compile(r"\s*(=>|>>|->|<=|>=|==|!=|:=|\|\||&&|\.<|>\.|[A-Za-z_$~][\w$']*|\d[\w.]*|\S)")
KEYWORDS = {"if", "then", "else", "let", "in", "end", "case", "case+", "of", "val", "var", "prval", "fun", "fn", "fnx",
            "and", "where", "begin", "andalso", "orelse", "lam", "llam", "fix", "implement", "sif", "scase"}
TAIL_PREV = {"then", "else", "in", "andalso", "orelse", "=>", "begin", "||", "&&"}
TAIL_NEXT = {"end", ")", "|", "else", "and", "where", None}


def tokenize(text):
    out = []   # (metin, bas, son)
    i = 0
    n = len(text)
    while i < n:
        m = TOK_RE.match(text, i)
        if not m or m.end() == i:
            break
        if m.group(1):
            out.append((m.group(1), m.start(1), m.end(1)))
        i = m.end()
    return out


def match_parens(toks):
    pair = {}
    stack = []
    for k, (t, _, _) in enumerate(toks):
        if t in "([{" and len(t) == 1:
            stack.append(k)
        elif t in ")]}" and len(t) == 1 and stack:
            o = stack.pop()
            pair[o] = k
            pair[k] = o
    return pair


def _tok(toks, k):
    return toks[k][0] if 0 <= k < len(toks) else None


def is_tail_call(toks, pair, a, b):
    """toks[a..b] (cagri: ad ... kapanan parantez) kuyruk konumunda mi (metin sezgisi, G12)."""
    p, nx = _tok(toks, a - 1), _tok(toks, b + 1)
    # ciplak parantez grubu: `(f(x))` -> grubun kendisine bak
    pp = _tok(toks, a - 2) or "-"
    if p == "(" and nx == ")" and pair.get(a - 1) == b + 1 and pp not in ("@", "'") \
            and (pp in KEYWORDS or not re.match(r"^[\w$]", pp)):
        return is_tail_call(toks, pair, a - 1, b + 1)
    if (p is None or p in TAIL_PREV) and nx in TAIL_NEXT:
        return True
    # ardisik ifadenin son elemani: `(a; f(x))` -> grubun kendisine bak; `in a; f(x) end` -> `in` gibi
    if p == ";" and nx == ")" and (b + 1) in pair:
        o = pair[b + 1]
        po = _tok(toks, o - 1) or "-"
        if po not in ("@", "'") and (po in KEYWORDS or not re.match(r"^[\w$]", po)):
            return is_tail_call(toks, pair, o, b + 1)
    if p == ";" and nx == "end":
        return True
    # `val r = f(x) [prval ... = ...]* in r end` (sonucu adlayip kanit katlayan kuyruk bicimi)
    if p == "=" and _tok(toks, a - 3) == "val" and re.match(r"^[a-z_]\w*$", _tok(toks, a - 2) or ""):
        r = _tok(toks, a - 2)
        k = b + 1
        while _tok(toks, k) == "prval":
            k += 1
            depth = 0
            while k < len(toks):
                t = toks[k][0]
                if t in ("(", "[", "{"):
                    depth += 1
                elif t in (")", "]", "}"):
                    depth -= 1
                elif depth == 0 and t in ("prval", "in"):
                    break
                k += 1
        if _tok(toks, k) == "in" and _tok(toks, k + 1) == r and _tok(toks, k + 2) in ("end", ")"):
            return True
    return False


def recursive_calls(s):
    """Ozyineleme cevrimindeki (kendine ya da ayni `and` grubunda) her cagri:
    (fonksiyon, satir_no, cagrilan, kuyruk_mu, grup_adlari)."""
    out = []
    for g in fun_groups(s):
        names = [m[0] for m in g]
        call_res = {o: re.compile(r"(?<![\w.>$])%s\s*(?:\{[^{}]*\}\s*)*\(" % re.escape(o)) for o in names}
        edges = {m[0]: {o for o in names if call_res[o].search(m[3])} for m in g}
        reach_of = {n: reachable(edges, n) for n in names}
        for name, idx, _, blob, eq_line in g:
            if name not in reach_of[name]:
                continue
            toks = tokenize(blob)
            pair = match_parens(toks)
            starts = {st: k for k, (_, st, _) in enumerate(toks)}
            for callee in names:
                if callee != name and name not in reach_of[callee]:
                    continue
                for m in call_res[callee].finditer(blob):
                    a = starts.get(m.start())
                    if a is None:
                        continue
                    if _tok(toks, a - 1) in ("fun", "fn", "fnx", "and", "implement", "prfun", "prfn"):
                        continue
                    o = next((k for k in range(a, len(toks)) if toks[k][1] >= m.end() - 1 and toks[k][0] == "("), None)
                    if o is None or o not in pair:
                        continue
                    b = pair[o]
                    line = eq_line + blob.count("\n", 0, m.start()) + 1
                    out.append((name, line, callee, is_tail_call(toks, pair, a, b), names))
    return out


def bounded_entry(r, name):
    for e in BOUNDED_RECURSION:
        if e[0] == r and name in e[1]:
            return e
    return None


non_tail = []   # (goreli_yol, satir, fonksiyon, cagrilan, muaf_mi)


def check_tail(s):
    r = rel(s.path)
    for name, line, callee, tail, names in recursive_calls(s):
        if tail:
            continue
        e = bounded_entry(r, name)
        non_tail.append((r, line, name, callee, e is not None))
        if e is not None:
            table_use["BOUNDED_RECURSION"]["%s:%s" % (r, ",".join(e[1]))] += 1
            continue
        grp = "" if len(names) == 1 else " (grup: %s)" % ", ".join(names)
        report("G12", s.path, line, "kuyruk konumunda olmayan ozyinelemeli cagri: %s -> %s%s" % (name, callee, grp), s.raw[line - 1])


# --- G14: kirpma ve ret kurallari -----------------------------------------------------------------

G14B_MAX_RE = re.compile(r"\b(?:imax|max|g0int_max|g1int_max|imin|min|g0int_min|g1int_min)\s*\(\s*~?\d+\s*,")
# `if x < K then K` / `if x > m then m`: karsilastirilan sinir ayni dalda dondurulur (sessiz kirpma)
G14B_IF_RE = re.compile(r"\bif\s+\(?\s*([\w.\->]+)\s*(<|<=|>|>=)\s*(~?[\w.]+)\s*\)?\s+then\s+\(?\s*(~?[\w.]+)\b(?!\s*[(\[+\-*/])")
STR_LIT_RE = re.compile(r'"(?:\\.|[^"\\\n])*"')


def check_g14(s):
    if not s.ats:
        return
    for n, raw in enumerate(s.raw, 1):
        b = s.bare[n - 1]
        clamp = G14B_MAX_RE.search(b)
        if not clamp:
            mi = G14B_IF_RE.search(b)
            if mi and mi.group(3) == mi.group(4):
                clamp = mi
        if clamp:
            just = any("(* clamp:" in s.raw[k] for k in (n - 1, n - 2) if k >= 0)
            if not just:
                report("G14b", s.path, n, "gerekcesiz sessiz kirpma: ayni ya da onceki satirda `(* clamp: neden *)` gerekir", raw)
        for lit in STR_LIT_RE.findall(s.code[n - 1]):
            plain = "status=rejected" in lit
            js = re.search(r'\\"status\\"\s*:\s*\\"rejected\\"', lit)
            if not (plain or js):
                continue
            need = ("reason=", "fallback=") if plain else ('\\"reason\\"', '\\"fallback\\"')
            miss = [k.strip('\\"=') for k in need if k not in lit]
            if miss:
                report("G14c", s.path, n, "status=rejected logu %s alanini adlandirmali" % "/".join(miss), raw)


# --- yeni satir kurallari -------------------------------------------------------------------------

G06_RE = re.compile(r"\$effmask\w*|\$extmcall\b|\$vcopyenv\w*|\$tempenver\b|\$raise\b|\btry\b|\bexception\b|\bwhile\*?(?![\w])|\bfor\*?(?![\w])|\bptr0_(?:get|set)\b|\bptr_(?:get|set)0\b")
G06B_RE = re.compile(r"\$extval\b|\$extype_struct\b|\$extype\b|\$extkind\b|\bextern\s+va[lr]\b")

# R11: isletim sistemi arka uclari (kapali dizinler, M005) ve gunlugu yazan tek dosyalari.
OS_BACKEND_RE = re.compile(r"(?:^|/)src/os_[a-z0-9]+/")
OS_LOG_RE = re.compile(r"(?:^|/)src/os_[a-z0-9]+/os_log\.dats$")

# G06b: $extval/$extype/extern val yalniz bu sinir dosyalarinda (bugunku yerler; liste yalniz kuculur).
EXT_BOUNDARY = (
    "src/os_posix/posix.sats",    # $extype_struct mp_timespec (clock_gettime, nanosleep), $extval CLOCK_MONOTONIC
    "src/os_win/win.sats",        # $extype_struct ULARGE_INTEGER, LARGE_INTEGER (B008); zamanlayici, MAX_PATH, MoveFileEx sabitleri
    "src/win_x11/x11_window.dats",     # XC_crosshair, CW* maske sabitleri
    "src/win_x11/x11_events.dats",     # X11 olay turu / tus sabitleri
    "src/win_wl/posix.sats",          # $extype_struct sockaddr_un, pollfd, iovec, msghdr, cmsghdr (B008); soket ve mmap sabitleri
    "src/win_win32/win32.sats",       # $extype_struct MSG, WNDCLASSEXW, POINTER_PEN_INFO ... (B008); pencere, tus ve DPI sabitleri
    "src/surf_gl_wl/gbm.sats",        # GBM bicim ve kullanim, open(2) bayrak sabitleri
    "src/surf_gl_wl/egl.sats",        # EGL sabitleri
    "src/surf_cpu_win32/gdi.sats",    # $extype_struct BITMAPINFOHEADER, BITMAPINFO (alanlar B008 ile denetlenir); BI_RGB, DIB_RGB_COLORS
    "src/win_x11/event.sats",         # $extype_struct XEvent, XSetWindowAttributes, XSizeHints (alanlar B008 ile denetlenir)
    "src/gfx_dx/d3d.sats",            # Direct3D 11 sabitleri ve tanim yapilari (alanlar B008 ile denetlenir)
    "src/surf_dx_win32/dxgi.sats",    # DXGI takas zinciri sabitleri ve DXGI_SWAP_CHAIN_DESC1
)

AIRLOCK_CALL_RE = re.compile(r"\b(airlock_below|airlock_span|airlock_word|airlock_cstr_at)\s*\(")
LIT_PAT = re.compile(r"^(~?-?\d+|0x[0-9a-fA-F]+|'.*'|_)$")


def is_literal_pattern(p):
    p = p.strip()
    if p.startswith("(") and p.endswith(")"):
        parts = [x.strip() for x in p[1:-1].split(",")]
        return all(LIT_PAT.match(x) for x in parts) and any(x != "_" for x in parts)
    return bool(LIT_PAT.match(p)) and p != "_"


def is_joker(p):
    p = p.strip()
    if re.match(r"^[a-z_]\w*$", p):
        return p not in ("true", "false")
    if p.startswith("(") and p.endswith(")"):
        parts = [x.strip() for x in p[1:-1].split(",")]
        return len(parts) >= 2 and all(re.match(r"^[a-z_]\w*$", x) and x not in ("true", "false") for x in parts)
    return False


ARM_RE = re.compile(r"^(\s*)\|\s*(.+?)\s*=>")


def check_jokers(s):
    lines = s.bare
    for idx, l in enumerate(lines):
        m = ARM_RE.match(l)
        if not m:
            continue
        pat = m.group(2)
        pat = re.sub(r"\s+when\s+.*$", "", pat)
        if pat.strip() == "_":
            continue   # R15
        if not is_joker(pat):
            continue
        col = len(m.group(1))
        others = []
        # ayni eslesmenin kollari: ayni girintide, `case` satirina kadar geriye, girinti dusene kadar ileriye
        j = idx - 1
        while j >= 0:
            t = lines[j]
            if t.strip():
                tc = len(t) - len(t.lstrip())
                mm = ARM_RE.match(t)
                if mm and tc == col:
                    others.append(mm.group(2))
                elif tc < col or re.search(r"\bcase\+?\b.*\bof\s*$", t) or (tc == col and not mm and re.search(r"\bcase\b", t)):
                    if tc <= col:
                        break
            j -= 1
        j = idx + 1
        while j < len(lines):
            t = lines[j]
            if t.strip():
                tc = len(t) - len(t.lstrip())
                if tc < col:
                    break
                mm = ARM_RE.match(t)
                if mm and tc == col:
                    others.append(mm.group(2))
                elif tc == col:
                    break
            j += 1
        if others and all(is_literal_pattern(re.sub(r"\s+when\s+.*$", "", o)) for o in others):
            continue
        report("G05b", s.path, idx + 1, "joker kolu (degisken/demet) yalniz sabit eslesmesinde", s.raw[idx])


def check_lines(s):
    path = s.path
    r = rel(path)
    for n, raw in enumerate(s.raw, 1):
        b = s.bare[n - 1]
        l = s.code[n - 1]
        if not s.ats:
            continue
        if re.search(r"\$UN\b", b) or re.search(r"\bunsafe\.[sd]ats\b", l):
            report("G01", path, n, "$UN / unsafe.sats yasak", raw)
        if re.search(r"\bcastvwtp\w*|\$solver_assert\b", b):
            report("G02", path, n, "denetimsiz donusum/varsayim yasak", raw)
        if re.search(r"\bg1ofg0\w*|\bg0ofg1\w*", b):
            if rel(path) in G04_ALLOWED:
                table_use["G04_ALLOWED"][rel(path)] += 1
            else:
                report("G04", path, n, "g1ofg0/g0ofg1 yasak (airlock_int + if)", raw)
        if re.search(r"\bcase(?![+\-\w])", b) or re.search(r"\bval-", b) or re.search(r"\$showtype\b", b):
            report("G05", path, n, "duz case / val- / $showtype yasak", raw)
        if G06_RE.search(b):
            report("G06", path, n, "kacis yapisi yasak", raw)
        if G06B_RE.search(b):
            if r not in EXT_BOUNDARY:
                report("G06b", path, n, "$extval/$extype/extern val yalniz EXT_BOUNDARY", raw)
            else:
                table_use["EXT_BOUNDARY"][r] += 1
        if not r.startswith("src/sys/"):
            for m in AIRLOCK_CALL_RE.finditer(b):
                if not re.search(r"\bfun\s+$", b[:m.start()]):
                    report("G13", path, n, "calisma zamani airlock cagrisi (%s) src/sys disinda" % m.group(1), raw)
        if r != FLIT_OWNER and (FLOAT_DIV_NAME_RE.search(b) or FLOAT_DIV_LIT_RE.search(b)):
            report("G03d", path, n, "kayan bolme %s disinda (nzf_div / dlit_div / posf_* kullanin)" % FLIT_OWNER, raw)
        if re.search(r"\bval\s+_\w*\s*=", b):
            report("G26", path, n, "atilan sonuc (val _ =): tipli tuket ya da void C adaptoru kullan", raw)


# --- G02 govdesiz prfun, G08 datatype, G15 ciplak int -------------------------------------------

DECL_START = re.compile(r"^(fun|fn|fnx|prfun|prfn|praxi|implement|primplement|extern|val|var|datatype|datavtype|dataviewtype|dataprop|dataview|typedef|vtypedef|viewtypedef|macdef|staload|dynload|#|and|local|in\b|end\b|overload|stadef|sortdef|absview|absvtype|absviewtype|abstype|abst@ype|absvt@ype|assume|symintr|infix|//)")


def decls(lines, start_re):
    """Satir basinda baslayan bildirimleri (satir_idx, metin) olarak verir; sonraki sutun-0 bildirimine kadar."""
    out = []
    i = 0
    while i < len(lines):
        m = start_re.match(lines[i])
        if not m:
            i += 1
            continue
        j = i + 1
        while j < len(lines) and not (lines[j][:1] not in (" ", "\t", "", ")", "|") and DECL_START.match(lines[j])):
            if lines[j].strip() == "" and j + 1 < len(lines) and lines[j + 1][:1] not in (" ", "\t", ")", "|"):
                break
            j += 1
        out.append((i, "\n".join(lines[i:j])))
        i = j
    return out


def check_bodiless_prfun(srcs):
    impl = set()
    for s in srcs.values():
        for m in re.finditer(r"\bprimplement\s+(?:\{[^}]*\}\s*)*(\w+)", s.bare_text):
            impl.add(m.group(1))
    for s in srcs.values():
        if not s.ats:
            continue
        for idx, d in decls(s.bare, re.compile(r"^\s*(?:extern\s+)?(prfun|prfn)\b")):
            m = re.match(r"\s*(?:extern\s+)?(?:prfun|prfn)\s+(?:\{[^}]*\}\s*)*(\w+)", d)
            if not m:
                continue
            if header_end(d, 0) < len(d):
                continue   # govdeli
            if m.group(1) not in impl:
                report("G02", s.path, idx + 1, "govdesiz prfun/prfn %s icin primplement yok" % m.group(1))


def check_datatypes(s):
    if not s.ats:
        return
    for idx, d in decls(s.bare, re.compile(r"^\s*datatype\b")):
        body = d[d.find("=") + 1:] if "=" in d else ""
        for m in re.finditer(r"\bof\b\s*(\(\s*\)|\S)", body):
            if not re.match(r"\(\s*\)", m.group(1)):
                name = re.match(r"\s*datatype\s+(\w+)", d)
                report("G08", s.path, idx + 1, "yuklu kurucu iceren datatype %s (datavtype kullanin)" % (name.group(1) if name else "?"))
                break


def is_public_sats(path):
    r = rel(path)
    return r.endswith(".sats") and "/private/" not in r and "_internal." not in r


def check_bare_int(s):
    if not is_public_sats(s.path):
        return
    for idx, d in decls(s.bare, re.compile(r"^fun\b")):
        if '"mac#' in "\n".join(s.code[idx: idx + d.count("\n") + 1]):
            continue
        # donus tipi: parametre parantezleri kapandiktan sonraki ilk ':' ile '=' / son arasi
        dd = d
        depth = 0
        ret = None
        for k, c in enumerate(dd):
            if c in "([{":
                depth += 1
            elif c in ")]}":
                depth -= 1
            elif c == ":" and depth == 0 and k > 0 and dd[k - 1] != ":":
                ret = dd[k + 1:]
        if ret is None:
            continue
        ret = re.sub(r"^\s*<[^>]*>", "", ret.split("=")[0]).strip()   # etki eki `:<>` / `:<!wrt>` donus degildir
        if ret == "int":
            name = re.match(r"fun\s+(?:\{[^}]*\}\s*)*(\w+)", d)
            report("G15", s.path, idx + 1, "acik yuzde ciplak int donus: %s" % (name.group(1) if name else "?"))


# --- G16 baglama dizeleri, G17 C kaynaklari --------------------------------------------------------

# G16: C'ye baglanan ("mac#"/"ext#"/"sta#") ve ATS'te gerceklenmeyen bildirimler yalniz bu sinir dosyalarinda.
# Liste bugunku yerlerden turetildi (ATS'te implement edilen ve C adiyla disa verilenler muaf); yalniz kuculur.
BIND_BOUNDARY = (
    "src/sys/airlock.sats",     # strnlen (airlock_cstr_len'in siniri)
    "src/sys/bounded_int.hats", # kanitli int ilkelleri: prelude atspre_g0int_{add,sub,mul,neg,div,nmod}_int32 (kosul imzada)
    "src/sys/bounded_uint.hats", # kanitli isaretsiz ilkeller: prelude atspre_g0uint_{add,mul,lsl}_uint32, succ_uintptr (kosul imzada)
    "src/sys/nzfloat.dats",     # kanitli kayan bolme ilkelleri: prelude atspre_g0float_div_* (kosul tipte, G03d/T004)
    "src/sys/fmath.dats",       # derleyici yerlesikleri __builtin_sqrt / __builtin_sqrtf (libm portlarinin tek C baglamalari)
    "src/sys/libc.sats",        # libm, sscanf
    "src/sys/libc.dats",        # heap, getenv
    "src/sys/stdio.sats",       # acik dosyanin ISO C islevleri (FS_IO): arka uclarin ortak yarisi (os_posix, os_win)
    "src/os_posix/posix.sats",  # POSIX isletim sistemi: zaman (CLOCK_IO), dosya (FS_IO), stderr (LOG_IO); arka ucun tek C yuzu
    "src/os_win/win.sats",      # Windows isletim sistemi: ayni uc etki; arka ucun tek C yuzu
    "src/sys/text_io.dats",     # snprintf (arguman turu basina bir baglama)
    "src/gfx_gl/gl_io.sats",    # GL cagrilari ve sabitleri (GL_IO)
    "src/surf_gl_x11/glx.sats",      # glX*
    "src/surf_gl_wl/gbm.sats",       # gbm_*, aygit dosyasi (open, close)
    "src/surf_gl_wl/egl.sats",       # egl*, kare sirasinin glFinish'i
    "src/gfx_cpu/mem.sats",     # calloc (tile / goruntu / geri al dizileri; sifir bayt = saydam / siyah piksel)
    "src/win_x11/x_io.sats",        # X11 sunucu cagrilari (X_IO)
    "src/win_wl/posix.sats",        # POSIX soket, poll, paylasilan bellek (CONN_IO); Wayland arka ucunun tek C yuzu
    "src/win_win32/hwnd.sats",      # pencere tutamacinin NULL sinamasi (prelude)
    "src/win_win32/win32.sats",     # user32, kernel32 (CONN_IO); Win32 pencere arka ucunun tek C yuzu
    "src/surf_cpu_win32/gdi.sats",  # GetDC, ReleaseDC, SetDIBitsToDevice (WIN_IO); yuzeyin tek C yuzu
    "src/gfx_dx/d3d.sats",          # ID3D11*, D3DCompile, IDXGISwapChain1_* (COM nesneleri dogrusal); arka ucun tek C yuzu
    "src/surf_dx_win32/dxgi.sats",  # DXGI uretec zinciri: IDXGIDevice/Adapter/Factory2
    "src/win_x11/xi2.dats",         # strncpy (atom adi -> muhursuz Text)
    "src/win_x11/xlib_copy.dats",   # TEK memcpy okuma baglamasi (G31); strncpy (Xlib'in NUL'lu dizgesi -> muhursuz Text)
)

BIND_RE = re.compile(r'"(mac|ext|sta)#(\w*)"')


def ats_implemented(srcs):
    impl = set()
    for s in srcs.values():
        if not s.ats:
            continue
        for m in re.finditer(r"\bimplement\s+(?:\{[^}]*\}\s*)*(\w+)", s.bare_text):
            impl.add(m.group(1))
    return impl


def binding_decls(s):
    """(satir, ats_adi, tur, c_adi) dizisi: `fun NAME ... = "mac#c"` bildirimleri."""
    out = []
    text = s.code_text
    for m in BIND_RE.finditer(text):
        # geri dogru en yakin fun/fn/fnx bildirimi
        k = m.start()
        best = None
        for mm in re.finditer(r"\b(?:fun|fn|fnx|prfun|val)\s+(?:\{[^}]*\}\s*)*(\w+)", text[max(0, k - 2000):k]):
            best = mm
        name = best.group(1) if best else "?"
        line = text.count("\n", 0, m.start()) + 1
        cname = m.group(2) or name
        out.append((line, name, m.group(1), cname))
    return out


def check_bindings(srcs):
    impl = ats_implemented(srcs)
    for path, s in srcs.items():
        if not s.ats:
            continue
        r = rel(path)
        for line, name, kind, cname in binding_decls(s):
            if name in impl or cname in impl:
                continue
            if r not in BIND_BOUNDARY:
                report("G16", path, line, "%s#%s baglamasi (%s) sinir dosyasi disinda" % (kind, cname, name), s.raw[line - 1])
            else:
                table_use["BIND_BOUNDARY"][r] += 1


# G32: ATS'te implement edilen C adinin tek baglama bildirimi. `impl` ATS adlari; bir bildirimin ATS adi ya da C adi
# impl'deyse onun C adi "gerceklenen" sayilir; gerceklenen her anahtara (ATS adi ya da C adi) bagli bildirim sayisi 1 olmali.
MANGLED_C_RE = re.compile(r"^_057_|_056_[sd]ats__")


def check_single_decl(srcs):
    impl = ats_implemented(srcs)
    decls = []
    for path, s in srcs.items():
        if s.ats:
            for line, name, kind, cname in binding_decls(s):
                decls.append((path, line, name, cname, kind))
    # iki ayri ad uzayi: gerceklenen C adlari (implement edilen ATS adinin kendi bildiriminin C adi) ve gerceklenen ATS adlari
    c_keys = set(c for _, _, n, c, _ in decls if n in impl)
    for what, keys, col in (("C adi", c_keys, 3), ("ATS adi", set(n for _, _, n, _, _ in decls if n in impl), 2)):
        for key in sorted(keys):
            ds = [d for d in decls if d[col] == key]
            for path, line, name, cname, kind in ds[1:]:
                report("G32", path, line, "ATS'te gerceklenen %s `%s` ikinci baglama bildirimi (%s#%s, ATS adi %s; ilk bildirim %s:%d)"
                       % (what, key, kind, cname, name, rel(ds[0][0]), ds[0][1]), srcs[path].raw[line - 1])
    # ext# olmayan ATS islevlerinin uretilen C adlari (`_057_<yol>_056_sats__<ad>__<n>`) da ATS'te gerceklenir: baglanamaz
    for path, line, name, cname, kind in decls:
        if MANGLED_C_RE.search(cname):
            report("G32", path, line, "%s#%s ATS'in uretilen C adidir (ATS'te gerceklenen islev baglanamaz)" % (kind, cname),
                   srcs[path].raw[line - 1])


# G17: src/ altinda elle yazilmis C YOKTUR. Muafiyet listesi yoktur: .c/.cats/.h uzantili her dosya ihlaldir
# (tests/rule_fixtures/g17_hand_c.c bunu oz-sinamada sinar).
# G33: ekrana giden yol dize tasimaz. Cizim dosyalari ve fikstur oneki.
DRAW_FILES = ("src/ui/scene.dats", "src/ui/render.dats", "src/gfx_gl/gl_ui.dats")
DRAW_FIXTURE = "tests/rule_fixtures/g33_draw"
FMT_CALL_RE = re.compile(r"\bmp_snprintf_[fi]\(")


def check_draw_strings(s):
    r = rel(s.path)
    if r not in DRAW_FILES and not r.startswith(DRAW_FIXTURE):
        return
    for n, raw in enumerate(s.raw, 1):
        l, b = s.code[n - 1], s.bare[n - 1]
        lits = re.findall(r'"(?:[^"\\\n]|\\.)*"', l)
        if re.match(r"\s*(?:staload|#include|dynload|#dynload)\b", l):
            lits = []
        if lits and not FMT_CALL_RE.search(b):
            report("G33", s.path, n, "ekran yolunda dize literali (yazi ui/text_art resim tablosundan gelir)", raw)
        if re.search(r"\bstring\b", b):
            report("G33", s.path, n, "ekran yolunda `string` tipi (yazi ui/text_art resim tablosundan gelir)", raw)


# G35: GL karisim denklemi tek yoldan (gfx_gl/gl_store.dats gl_blend, BlendEq(s, d)); ham glBlendFunc yalniz burada.
BLEND_RAW_FILES = ("src/gfx_gl/gl_io.sats", "src/gfx_gl/gl_store.dats", "src/gfx_gl/gl_ui.dats")
BLEND_RAW_RE = re.compile(r"\bglBlendFunc\b")
# Direct3D karsiligi: karisim nesnesi yalniz gpu.dats'ta Mix(i, s, d) satirindan kurulur, yalniz dx_store.dats'ta baglanir.
BLEND_DX = {
    "CreateBlendState": ("src/gfx_dx/d3d.sats", "src/gfx_dx/gpu.dats"),
    "ctx_blend": ("src/gfx_dx/d3d.sats", "src/gfx_dx/dx_store.dats"),
}
BLEND_DX_RE = re.compile(r"\b(%s)\b" % "|".join(BLEND_DX))


def check_blend_raw(s):
    r = rel(s.path)
    if not r.endswith(ATS_EXT):
        return
    for n, raw in enumerate(s.raw, 1):
        for m in BLEND_DX_RE.finditer(s.bare[n - 1]):
            if r not in BLEND_DX[m.group(1)]:
                report("G35", s.path, n, "ham %s: karisim gfx_dx/mix_pure.sats Mix(i, s, d) ile kurulur (kodlama tipte)" % m.group(1), raw)
    if r in BLEND_RAW_FILES:
        return
    for n, raw in enumerate(s.raw, 1):
        if BLEND_RAW_RE.search(s.bare[n - 1]):
            report("G35", s.path, n, "ham glBlendFunc: karisim gl_blend(BlendEq(s, d)) ile kurulur (kodlama tipte)", raw)


# G34: uretilmis yazi resmi (scripts/gen_text_art.py) girdi listesiyle tazedir.
TEXT_ART_LIST = "src/ui/text_art.list"
TEXT_ART_OUT = ("src/ui/text_art.sats", "src/ui/text_art.dats")
LIST_SHA_RE = re.compile(r"^// list_sha256: ([0-9a-f]{64})$", re.M)


def check_text_art(list_bytes, outputs):
    """list_bytes: liste dosyasinin baytlari; outputs: {goreli_yol: metin}. Bayat/eksik baslik G34."""
    import hashlib
    want = hashlib.sha256(list_bytes).hexdigest()
    for r, text in sorted(outputs.items()):
        m = LIST_SHA_RE.search(text or "")
        if text is None:
            report("G34", os.path.join(ROOT, r), 1, "uretilmis dosya yok (scripts/gen_text_art.py kosun)")
        elif not m:
            report("G34", os.path.join(ROOT, r), 1, "`// list_sha256:` basligi yok (scripts/gen_text_art.py)")
        elif m.group(1) != want:
            n = text[:m.start()].count("\n") + 1
            report("G34", os.path.join(ROOT, r), n, "bayat: %s degisti, scripts/gen_text_art.py yeniden kosulmali "
                   "(baslik %s, liste %s)" % (TEXT_ART_LIST, m.group(1)[:12], want[:12]))


def check_text_art_tree():
    lp = os.path.join(ROOT, TEXT_ART_LIST)
    if not os.path.exists(lp):
        return
    outs = {}
    for r in TEXT_ART_OUT:
        p = os.path.join(ROOT, r)
        outs[r] = open(p, encoding="utf-8").read() if os.path.exists(p) else None
    check_text_art(open(lp, "rb").read(), outs)


def check_c_sources(srcs):
    for path in srcs:
        if path.endswith(C_EXT):
            report("G17", path, 1, "src/ altinda elle yazilmis C yok (.c/.cats/.h ihlaldir; ayirici ATS libc ayiricisidir)")


# --- G28: muafiyet tablolari, ratchet ve HEAD'e gore buyume -----------------------------------------

RULES_TOML = os.path.join(os.path.dirname(os.path.abspath(__file__)), "rules.toml")
RULES_TOML_HEADER = """\
# scripts/rules.toml: G28 ratchet tablolari (scripts/check_rules.py okur; elle buyutmeyin).
#
# [ratchet.KURAL] tablosu: dosya -> donmus ihlal sayisi. Tabloda yer alan kuralin ihlalleri tek tek
# engellemez; bunun yerine:
#   * dosyanin gercek sayisi donmus sayiyi ASARSA            -> G28r (engelleyici)
#   * donmus sayi gercek sayidan BUYUKSE ya da dosyada 0 ihlal -> G28s bayat satir (engelleyici)
# yani tablo yalniz kuculur. Kod duzeltilince `python3 scripts/check_rules.py --freeze KURAL` tabloyu yeniden
# uretir (kucultur). Tabloda olmayan dosya 0 sayilir. Bos `[ratchet.KURAL]` = her dosyada 0.
# Satir eklemek ya da sayi yukseltmek G28 (HEAD'e gore buyume) olarak raporlanir; --strict ya da
# MINEPAINT_FREEZE_STRICT=1 ile engelleyicidir.
"""


def load_ratchet(path=None):
    path = path or RULES_TOML
    if not os.path.exists(path):
        return {}
    import tomllib
    with open(path, "rb") as fh:
        data = tomllib.load(fh)
    return {k: dict(v) for k, v in data.get("ratchet", {}).items()}


def dump_ratchet(ratchet, path=None):
    path = path or RULES_TOML
    out = [RULES_TOML_HEADER]
    for rule in sorted(ratchet):
        out.append("\n[ratchet.%s]\n" % rule)
        for f, c in sorted(ratchet[rule].items()):
            out.append('"%s" = %d\n' % (f, c))
    with open(path, "w", encoding="utf-8") as fh:
        fh.write("".join(out))


RATCHET = {}   # main() rules.toml'dan doldurur
USE_RATCHET = True


def paranoid_blank():
    """check_paranoid.py PX00 kancasi: tablolar bosaltilinca ratchet da sifir sayilir (rules.toml okunmaz)."""
    global USE_RATCHET
    USE_RATCHET = False


def rule_counts(rule):
    return Counter(p for r, p, _ in hits if r == rule)


def check_ratchet():
    for rule, frozen in sorted(RATCHET.items()):
        real = rule_counts(rule)
        for f, c in sorted(real.items()):
            if c > frozen.get(f, 0):
                violations.append(("G28r", f, "G28r %s: %s ihlali %d > donmus %d (scripts/rules.toml [ratchet.%s]; sayi yalniz azalir)" % (f, rule, c, frozen.get(f, 0), rule)))
                hits.append(("G28r", f, 0))
        for f, c in sorted(frozen.items()):
            if c > real.get(f, 0):
                violations.append(("G28s", f, "G28s %s: [ratchet.%s] donmus %d > gercek %d: bayat satir, `check_rules.py --freeze %s` ile kucultun" % (f, rule, c, real.get(f, 0), rule)))
                hits.append(("G28s", f, 0))


# "Burada izinli" listeleri: tablo adi -> (aciklama, anahtarlar). ASSUME_OWNERS / ASSUME_ALLOWED zaten tam sayi
# esitligiyle denetlenir (G03 "tam bir kez", R2 "tam N assume"); bayat satirlari o kurallar yakalar.
def exemption_tables():
    return {
        "EXT_BOUNDARY": list(EXT_BOUNDARY),
        "BIND_BOUNDARY": list(BIND_BOUNDARY),
        "CAP_SITES": list(CAP_SITES),
        "TEXT_C_ALLOWED": list(TEXT_C_ALLOWED),
        "R16_LOOP_ALLOWED": ["%s:%s" % (f, fn) for f, fns in R16_LOOP_ALLOWED.items() for fn in fns],
        "NONTERM_ALLOWED": list(NONTERM_ALLOWED),
        "G04_ALLOWED": list(G04_ALLOWED),
        "BOUNDED_RECURSION": ["%s:%s" % (e[0], ",".join(e[1])) for e in BOUNDED_RECURSION],
    }


def check_stale_tables():
    for table, keys in exemption_tables().items():
        for k in keys:
            if table_use[table][k] == 0:
                violations.append(("G28s", "scripts/check_rules.py", "G28s scripts/check_rules.py %s satiri `%s` artik kullanilmiyor: bayat muafiyet, listeden silin" % (table, k)))
                hits.append(("G28s", "scripts/check_rules.py", 0))


# G28 buyume denetimi: bu adlarin HEAD'deki (git show HEAD:scripts/check_rules.py) degerine gore buyumesi raporlanir.
GROWTH_TABLES = ("ASSUME_ALLOWED", "ASSUME_OWNERS", "EXT_BOUNDARY", "BIND_BOUNDARY", "CAP_SITES",
                 "TEXT_C_ALLOWED", "R16_LOOP_ALLOWED", "NONTERM_ALLOWED", "G04_ALLOWED", "BOUNDED_RECURSION")
EXEMPTION_TABLES = GROWTH_TABLES + ("RATCHET",)   # check_paranoid.py PX00 bunlari bosaltir


def literal_tables(source):
    import ast
    out = {}
    try:
        tree = ast.parse(source)
    except SyntaxError:
        return out
    for node in tree.body:
        if isinstance(node, ast.Assign) and len(node.targets) == 1 and isinstance(node.targets[0], ast.Name):
            name = node.targets[0].id
            if name in GROWTH_TABLES:
                try:
                    out[name] = ast.literal_eval(node.value)
                except ValueError:
                    pass
    return out


def table_items(name, value):
    """Tabloyu karsilastirilabilir {anahtar: deger} bicimine cevirir."""
    if isinstance(value, dict):
        return {k: (tuple(v) if isinstance(v, (list, tuple)) else v) for k, v in value.items()}
    if name == "BOUNDED_RECURSION":
        return {(e[0], tuple(sorted(e[1]))): e[2] for e in value}
    return {k: True for k in value}


def growth(name, old, new):
    """old -> new buyume aciklamalari: yeni anahtar, yukselen sayi, genisleyen demet, degisen sahip."""
    out = []
    o, n = table_items(name, old), table_items(name, new)
    for k, v in n.items():
        if k not in o:
            if name == "BOUNDED_RECURSION" and any(ok[0] == k[0] and set(k[1]) <= set(ok[1]) for ok in o):
                continue
            out.append("yeni satir %r" % (k,))
        elif isinstance(v, int) and not isinstance(v, bool) and isinstance(o[k], int) and v > o[k]:
            out.append("%r: %d -> %d" % (k, o[k], v))
        elif isinstance(v, tuple) and isinstance(o[k], tuple) and set(v) - set(o[k]):
            out.append("%r: + %s" % (k, ", ".join(sorted(set(v) - set(o[k])))))
        elif isinstance(v, str) and v != o[k]:
            out.append("%r: %s -> %s" % (k, o[k], v))
    return out


def git_head(relpath):
    import subprocess
    try:
        r = subprocess.run(["git", "-C", ROOT, "show", "HEAD:" + relpath], capture_output=True, text=True, timeout=20)
    except (OSError, subprocess.SubprocessError):
        return None
    return r.stdout if r.returncode == 0 else None


def check_growth(head_rules=None, head_toml=None, cur_rules=None):
    """G28: muafiyet tablolarinin ve ratchet sayilarinin git HEAD'e gore buyumesi."""
    if head_rules is None:
        head_rules = git_head("scripts/check_rules.py")
    if head_toml is None:
        head_toml = git_head("scripts/rules.toml") or ""
    if head_rules is None:
        print("check_rules: G28 atlandi (git HEAD okunamadi)", file=sys.stderr)
        return
    if cur_rules is None:
        with open(os.path.abspath(__file__), encoding="utf-8") as fh:
            cur_rules = fh.read()
    old_t, new_t = literal_tables(head_rules), literal_tables(cur_rules)
    for name in GROWTH_TABLES:
        for g in growth(name, old_t.get(name, ()), new_t.get(name, ())):
            violations.append(("G28", "scripts/check_rules.py", "G28 scripts/check_rules.py %s HEAD'e gore buyudu: %s" % (name, g)))
            hits.append(("G28", "scripts/check_rules.py", 0))
    import tomllib
    try:
        old_r = {k: dict(v) for k, v in tomllib.loads(head_toml).get("ratchet", {}).items()}
    except tomllib.TOMLDecodeError:
        old_r = {}
    for rule, frozen in sorted(RATCHET.items()):
        if rule not in old_r:
            continue   # yeni donmus kural bir sikilastirmadir (onceden tavan yoktu)
        for f, c in sorted(frozen.items()):
            if c > old_r[rule].get(f, 0):
                violations.append(("G28", "scripts/rules.toml", "G28 scripts/rules.toml [ratchet.%s] %s HEAD'e gore buyudu: %d -> %d" % (rule, f, old_r[rule].get(f, 0), c)))
                hits.append(("G28", "scripts/rules.toml", 0))


def list_non_tail():
    for r, line, name, callee, exempt in sorted(non_tail):
        print("%s:%d %s -> %s%s" % (r, line, name, callee, "  [BOUNDED_RECURSION]" if exempt else ""))
    print("kuyruk-disi ozyinelemeli cagri: %d (%d muaf)" % (len(non_tail), sum(1 for x in non_tail if x[4])))


def run_checks(srcs):
    for p, s in srcs.items():
        check_tokens(s)
        check_misc(s)
        check_lines(s)
        check_datatypes(s)
        check_bare_int(s)
        check_g14(s)
        if p.endswith((".dats", ".hats")):
            check_recursion(s)
            check_mutual(s)
            check_jokers(s)
            check_tail(s)
        check_draw_strings(s)
        check_blend_raw(s)
    check_assume(srcs)
    check_flit_table(srcs)
    check_fmt_strings(srcs)
    check_bodiless_prfun(srcs)
    check_bindings(srcs)
    check_text_bindings(srcs)
    check_single_decl(srcs)
    check_memcpy_binding(srcs)
    check_c_sources(srcs)


def load_srcs():
    srcs = {}
    for p in files():
        with open(p, encoding="utf-8", errors="replace") as fh:
            srcs[p] = Src(p, fh.read())
    return srcs


def gate_hits():
    """check_ast.py icin: varsayilan src agacinda regex kapisinin raporladigi (kural, goreli_yol, satir) kumesi."""
    del violations[:]
    del hits[:]
    run_checks(load_srcs())
    return list(hits)


# --- oz sinama (--selftest) -----------------------------------------------------------------------

FIXTURE_DIR = os.path.join(ROOT, "tests", "rule_fixtures")


def selftest():
    """tests/rule_fixtures/*.dats: `// beklenen: KURAL` ile isaretli her satir o kurali tam olarak vermeli
    (G12/G14b/G14c ve R3/R18 icin eksik ya da fazla bulgu hatadir); ardindan ratchet, bayat tablo ve
    HEAD buyume denetimleri uydurma girdilerle sinanir."""
    global SRC, RATCHET, BOUNDED_RECURSION, EXT_BOUNDARY
    ok = True
    new_rules = ("G12", "G14b", "G14c", "R3", "R18", "G03d", "G26", "R19", "G31", "G17", "G32", "G33", "G35")
    SRC = FIXTURE_DIR
    srcs = load_srcs()
    want = set()
    for p, s in srcs.items():
        for n, raw in enumerate(s.raw, 1):
            for m in re.finditer(r"//\s*beklenen:\s*([\w ,]+)$", raw):
                for rule in re.split(r"[ ,]+", m.group(1).strip()):
                    if rule in new_rules:
                        want.add((rule, rel(p), n))
    del violations[:]
    del hits[:]
    run_checks(srcs)
    got = {(r, p, n) for r, p, n in hits if r in new_rules}
    for x in sorted(want - got):
        ok = False
        print("selftest EKSIK  %s %s:%d" % x)
    for x in sorted(got - want):
        ok = False
        print("selftest FAZLA  %s %s:%d" % x)
    print("selftest kural bulgulari: %d beklenen, %d bulunan" % (len(want), len(got)))
    # G34: taze baslik sessiz; bayat, eksik baslik ve eksik dosya ates eder
    def art_case(lst, outs, expect):
        del violations[:]
        check_text_art(lst, outs)
        got_a = len([1 for r, _, _ in violations if r == "G34"])
        good = got_a == expect
        print("selftest G34 %-28s -> %d %s" % (",".join(sorted(k for k, v in outs.items())), got_a,
                                                "ok" if good else "HATA beklenen %d" % expect))
        return good
    import hashlib
    lst = b"label\tA\t12\tA\n"
    hdr = "// list_sha256: %s\n" % hashlib.sha256(lst).hexdigest()
    ok &= art_case(lst, {"a.sats": hdr, "a.dats": hdr}, 0)
    ok &= art_case(lst + b"label\tB\t12\tB\n", {"a.sats": hdr, "a.dats": hdr}, 2)
    ok &= art_case(lst, {"a.sats": hdr, "a.dats": "// baslik yok\n"}, 1)
    ok &= art_case(lst, {"a.sats": hdr, "a.dats": None}, 1)
    fx = "tests/rule_fixtures/g14_clamp.dats"
    real = rule_counts("G14b").get(fx, 0)

    def ratchet_case(table, expect):
        del violations[:]
        RATCHET.clear()
        RATCHET.update(table)
        check_ratchet()
        got_r = sorted(r for r, _, _ in violations)
        good = got_r == sorted(expect)
        print("selftest ratchet %-40s -> %-16s %s" % (table, ",".join(got_r) or "-", "ok" if good else "HATA beklenen %s" % expect))
        return good
    ok &= ratchet_case({"G14b": {fx: real}}, [])
    ok &= ratchet_case({"G14b": {fx: real - 1}}, ["G28r"])
    ok &= ratchet_case({"G14b": {fx: real + 1}}, ["G28s"])
    ok &= ratchet_case({"G14b": {fx: real, "tests/rule_fixtures/yok.dats": 2}}, ["G28s"])
    ok &= ratchet_case({"G14b": {}}, ["G28r"])
    # bayat "burada izinli" listesi
    del violations[:]
    table_use.clear()
    EXT_BOUNDARY = ("tests/rule_fixtures/hicbir_sey.dats",)
    check_stale_tables()
    stale = [t for r, _, t in violations if r == "G28s" and "EXT_BOUNDARY" in t]
    print("selftest bayat EXT_BOUNDARY satiri -> %s" % ("ok" if stale else "HATA"))
    ok &= bool(stale)
    # HEAD'e gore buyume
    del violations[:]
    RATCHET.clear()
    RATCHET.update({"G14b": {"a.dats": 3, "b.dats": 1}})
    head = 'EXT_BOUNDARY = ("src/a.dats",)\nASSUME_OWNERS = {"X": "src/a.dats"}\nBOUNDED_RECURSION = []\n'
    cur = ('EXT_BOUNDARY = ("src/a.dats", "src/b.dats")\nASSUME_OWNERS = {"X": "src/c.dats"}\n'
           'BOUNDED_RECURSION = [("src/a.dats", ("f",), 4, "neden")]\n')
    check_growth(head_rules=head, head_toml='[ratchet.G14b]\n"a.dats" = 2\n"b.dats" = 1\n', cur_rules=cur)
    g = [t for r, _, t in violations if r == "G28"]
    for t in g:
        print("selftest buyume: " + t)
    good = len(g) == 4
    print("selftest G28 buyume (4 beklenir: EXT_BOUNDARY, ASSUME_OWNERS, BOUNDED_RECURSION, ratchet) -> %s" % ("ok" if good else "HATA"))
    ok &= good
    del violations[:]
    check_growth(head_rules=cur.replace('"src/c.dats"', '"src/a.dats"'),
                 head_toml='[ratchet.G14b]\n"a.dats" = 3\n"b.dats" = 1\n"c.dats" = 1\n', cur_rules=head)
    good = not violations
    print("selftest G28 kuculme raporlanmaz -> %s" % ("ok" if good else "HATA"))
    ok &= good
    # G03f kayan literal tablosu: dogru tablo sessiz; yanlis deger, eksik kol ve binary32'de ayni kalan sira ates eder
    def flit_case(face_rows, arms, expect):
        del violations[:]
        fs = Src(os.path.join(ROOT, FLIT_FACE), "datatype FLit(int, int) =\n" + "".join(
            "    | %s(%s, %s) of ()\n" % r for r in face_rows))
        ow = Src(os.path.join(ROOT, FLIT_OWNER), "implement flit_val(l) =\n    case+ l of\n" + "".join(
            "    | %s() => %s\n" % a for a in arms))
        check_flit_table({fs.path: fs, ow.path: ow})
        got_f = len([1 for r, _, _ in violations if r == "G03f"])
        good = got_f == expect
        print("selftest G03f %-34s -> %d %s" % (face_rows[-1][0], got_f, "ok" if good else "HATA beklenen %d" % expect))
        return good
    base = [("FL_0_2", "2", "10"), ("FL_1000", "1000", "1")]
    base_arms = [("FL_0_2", "0.2f"), ("FL_1000", "1000.0f")]
    ok &= flit_case(base, base_arms, 0)
    ok &= flit_case(base + [("FL_bad", "1", "3")], base_arms + [("FL_bad", "0.3f")], 1)
    ok &= flit_case(base + [("FL_missing", "1", "1")], base_arms, 1)
    ok &= flit_case(base + [("FL_near", "999999999", "1000000000")], base_arms + [("FL_near", "0.999999999f")], 1)
    # flit_dval: dogru double kollari sessiz; metni farkli double kolu ates eder
    ok &= flit_case(base, base_arms + [("FL_0_2", "0.2"), ("FL_1000", "1000.0")], 0)
    ok &= flit_case(base, base_arms + [("FL_0_2", "0.25"), ("FL_1000", "1000.0")], 1)
    # G18f: sabit, sarmalayici parametresi ve sabit donduren fonksiyon yollari; 4 hatali cagri beklenir
    del violations[:]
    kinds_arg.clear()
    fx_path = os.path.join(ROOT, "src/zz/fmt.dats")
    fx = Src(fx_path, (
        "fn w(s: int, fmt: string, v: int): int = mp_snprintf_i(t, 256, fmt, v)\n"
        "fn tab(i: int): string =\n"
        "    case+ i of\n"
        "    | 0 => \"a %.6f\\n\"\n"
        "    | 1 => \"b %d\\n\"\n"
        "fn ok1(): int = mp_snprintf_f(t, 256, \"%.2f\", 1.0)\n"
        "fn bad1(): int = mp_snprintf_f(t, 256, \"%d\", 1)\n"
        "fn bad2(): int = w(0, \"x %f\\n\", 1)\n"
        "fn ok2(): int = w(0, \"x %d%%\\n\", 1)\n"
        "fn bad3(): int = mp_snprintf_f(t, 256, tab(0), 1.0)\n"
        "fn bad4(f: string): int = mp_snprintf_fff(t, 256, g(f), 1.0, 2.0, 3.0)\n"))
    check_fmt_strings({fx_path: fx})
    got_f = sorted(n for r, _, n in hits[-len(violations):] if r == "G18f") if violations else []
    good = got_f == [7, 8, 10, 11]
    print("selftest G18f bicim dizeleri -> %s %s" % (got_f, "ok" if good else "HATA beklenen [7, 8, 10, 11]"))
    ok &= good
    # R5 NONTERM_ALLOWED: izinli `dosya:fonksiyon` (!ntm basligiyla) sessiz; ayni dosyadaki ikinci metriksiz fonksiyon,
    # ayni adin baska dosyadaki kopyasi ve !ntm'siz izinli satir R5 verir; kullanilmayan satir G28s'tir.
    def r5_case(path, text, expect_lines, label):
        del violations[:]
        table_use.clear()
        sx = Src(os.path.join(ROOT, path), text)
        check_recursion(sx)
        got_l = sorted(int(re.search(r":(\d+) ", t).group(1)) for r, _, t in violations if r == "R5")
        good = got_l == expect_lines
        print("selftest R5 %-44s -> %s %s" % (label, got_l, "ok" if good else "HATA beklenen %s" % expect_lines))
        return good
    drive = "fun app_drive{n:int}(w: !W(n)):<!all> void =\n    if app_step(w) then app_drive(w) else ()\n"
    ok &= r5_case("src/window/events.dats", drive, [], "izinli app_drive (!all)")
    ok &= r5_case("src/window/events.dats", drive.replace("<!all>", "<!ntm,!exn>"), [], "izinli app_drive (!ntm)")
    ok &= r5_case("src/window/events.dats",
                  drive + "\nfun other_drive{n:int}(w: !W(n)):<!all> void =\n    if app_step(w) then other_drive(w) else ()\n",
                  [4], "ikinci metriksiz fonksiyon reddedilir")
    ok &= r5_case("src/ui/clone.dats", drive, [1], "ayni ad baska dosyada reddedilir")
    ok &= r5_case("src/window/events.dats", drive.replace(":<!all>", ""), [1], "izinli ama !ntm etkisi yok -> reddedilir")
    del violations[:]
    table_use.clear()
    check_stale_tables()
    stale = [t for r, _, t in violations if r == "G28s" and "NONTERM_ALLOWED" in t]
    print("selftest bayat NONTERM_ALLOWED satiri -> %s" % ("ok" if stale else "HATA"))
    ok &= bool(stale)
    # G04_ALLOWED: g1ofg0 izinli dosyada sessiz, baska dosyada G04
    def g04_case(path, expect):
        del violations[:]
        table_use.clear()
        sx = Src(os.path.join(ROOT, path), "implement{} airlock_int(i) = g1ofg0(i)\n")
        check_lines(sx)
        got_g = len([1 for r, _, _ in violations if r == "G04"])
        good = got_g == expect
        print("selftest G04 %-30s -> %d %s" % (path, got_g, "ok" if good else "HATA beklenen %d" % expect))
        return good
    ok &= g04_case("src/sys/airlock.hats", 0)
    ok &= g04_case("src/ui/other.hats", 1)
    print("check_rules selftest: %s" % ("GECTI" if ok else "BASARISIZ"))
    return 0 if ok else 1


def freeze(rule):
    real = rule_counts(rule)
    old = RATCHET.get(rule, {})
    RATCHET[rule] = dict(sorted(real.items()))
    dump_ratchet(RATCHET)
    for f in sorted(set(old) | set(real)):
        if old.get(f) != real.get(f):
            print("freeze %s %s: %s -> %s" % (rule, f, old.get(f, "-"), real.get(f, 0)))
    print("freeze %s: %d dosya, %d ihlal donduruldu (%s)" % (rule, len(real), sum(real.values()), rel(RULES_TOML)))


def main(argv):
    global STRICT
    global SRC
    STRICT = "--strict" in argv
    if "--selftest" in argv:
        return selftest()
    full_tree = "--src" not in argv
    if "--src" in argv:
        SRC = os.path.abspath(argv[argv.index("--src") + 1])
    ozet = "--ozet" in argv
    turet = "--sinir-turet" in argv
    if turet:
        # Sinir listelerini bugunku yerlerden yeniden turetmek icin: listeler bos kabul edilir.
        global EXT_BOUNDARY, BIND_BOUNDARY
        EXT_BOUNDARY, BIND_BOUNDARY = (), ()
    if USE_RATCHET:
        RATCHET.update(load_ratchet())
    srcs = load_srcs()
    run_checks(srcs)
    if turet:
        for rule in ("G06b", "G16"):
            fc = Counter(rel(p) for r, p, _ in violations if r == rule)
            print("%s sinir adaylari: %s" % (rule, ", ".join("%s=%d" % kv for kv in sorted(fc.items()))))
        return 0
    if "--list-non-tail" in argv:
        list_non_tail()
        return 0
    if "--freeze" in argv:
        freeze(argv[argv.index("--freeze") + 1])
        return 0
    check_ratchet()
    if full_tree:
        check_stale_tables()
        check_growth()
        check_text_art_tree()
    blocking = 0
    rapor = 0
    for rule, _, text in violations:
        if is_blocking(rule):
            blocking += 1
            print(text)
    for rule, _, text in violations:
        if not is_blocking(rule):
            rapor += 1
            print("[rapor] " + text)
    if ozet:
        per = Counter(r for r, _, _ in violations)
        for rule in sorted(set(list(RULE_MODE) + list(per))):
            files_c = Counter(rel(p) if os.path.isabs(p) or p.startswith(SRC) else p for r, p, _ in violations if r == rule)
            top = ", ".join("%s=%d" % kv for kv in files_c.most_common(5))
            mode = "engelleyici" if is_blocking(rule) else "rapor"
            print("ozet %-5s %-11s %4d  %s" % (rule, mode, per.get(rule, 0), top))
    print("check_rules: %d ihlal (engelleyici), %d rapor%s" % (blocking, rapor, " [--strict]" if STRICT else ""))
    return 1 if blocking else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
