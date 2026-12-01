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
  R3 `praxi` hicbir yerde yok (aksiyom yok; cap_mint/cap_burn sys/capability.dats'ta primplement ile ispatli);
     `extern prfun` hicbir yerde yok
  R4 `mp_id_ptr` .dats/.hats icinde adlandirilamaz (yalniz .sats ve cprelude.h)
  R5 kendini cagiran fun/fnx metrik (.<...>.) tasimali; tek istisna "tek izinli sonsuz dongu" isaretli fonksiyon
  R6 fonksiyon govdesi icinde `case-` yok (duz `case` icin G05)
  R8 ptr tabanli sinir hava kilidi ailesi (airlock_*_n, airlock_alloc) yok: tamponlar tipli arrayref + Ix(n)
  R9 `gl*` (GL) bildirimleri yalniz src/gl/gl_io.sats icinde (GL_IO efekt kaniti); glX* yalniz src/gl/glx.sats
  R10 malloc/free/memset/realloc cagrilari yalniz src/sys/libc.dats (heap_new/heap_free/bytes_zero)
  R11 etki bildirimleri tek yerde: X11 sunucu cagrilari (X*, mp_x_*, c_xi2_query_*/cookie_get|free_data...; salt veri okuyucular serbest) x11/x_io.sats; dosya/ortam (fopen..getenv) sys/fs_io.sats; zaman (gettimeofday, usleep) sys/libc.dats + clock_io.sats
  R13 odunc "gorunum" tipi yok: MpText/MpXEvent/MpSwa/MpHints/MpDisplay/MpVisual/MpXVisual/MpGlCtx yasak (sahipli Buf(k)/Display + `!`)
  R15 joker kolu yok: `| _ =>` yasak (kapsamli case+; dis dunya tamsayilari tipli tablolarla ayristirilir)
  R16 .cats/.h icinde algoritma yok: for/while yalniz sinir korumasi airlock_cstr_len'de (algoritma ATS'tedir)
  R19 Text(n) NUL kaniti (tip durumu): `!Text` alan C islemleri yalniz salt okurlardir; yazicilar `!Text(n) >> TextRaw(n)` tipindedir ve ancak text_seal ile Text'e doner
  R18 cap_mint/cap_burn yalniz kanit ureten kaynak modullerde (mapping, brush, layer, canvas, window, effect_root).
      Ikinci savunma hattidir: asil sinir tiptedir (CAP_AUTH_* yetkisi yalniz sahip dosyada assume edilir, G03).
      CAP_AUTH_X adi yalniz capability.sats ve X'in ASSUME_OWNERS sahibinde gecebilir (yetki disari sizdirilmaz)
  R14 ekran/baglam yasam dongusu cagrilari (mp_x_open_display, mp_x_close_display, glXCreateContext, glXDestroyContext) yalniz window.dats
  R7 duz `Option(`/`Some(`/`None()` yok: kutulu kurucu her cagrida bellek ayirir ve GC yoktur
     (Option_vt / option_v / duz demet @(bool, x) kullanin)

Kurallar (garanti adli; .agents/skills/ats2-safety-guarantees/SKILL.md G01..G30). Kip RULE_MODE tablosundadir:
  G01  tip sistemi atlanamaz: `$UN`, unsafe.sats/unsafe.dats yukleyen dize
  G02  denetimsiz donusum/aksiyom: `castvwtp*`, `$solver_assert`; govdesiz `prfun`/`prfn` ancak src icinde
       ayni adin `primplement`i varsa (praxi: R3, hicbir yerde)
  G03  `assume` AD ile denetlenir: ASSUME_OWNERS (ad -> sahip dosya), her ad tam bir kez
  G04  `g1ofg0*`, `g0ofg1*` hicbir yerde (yukseltme yalniz airlock_int + `if`)
  G05  kapsamli eslesme: duz `case` (case+ degil), `val-`, `$showtype`
  G05b joker kolu: `| x =>` (ciplak kucuk harfli degisken) ve demet jokeri `| (_, _) =>`; yalniz o eslesmenin
       diger tum kollari int/char sabiti (ya da sabit demeti) ise izinli (`| _ =>` R15'te)
  G06  kacis yapilari (ATS dosyalari): `$effmask*`, `$extmcall`, `$vcopyenv*`, `$tempenver`, `$raise`, `try`,
       `exception`, `while`/`while*`, `for`/`for*`, `ptr0_get/set`, `ptr_get0/set0`
  G06b `$extval`/`$extype`/`$extype_struct`/`$extkind`/`extern val|var` yalniz EXT_BOUNDARY dosyalarinda
  G08  yuklu kurucusu olan `datatype` (`of ()` haric; datavtype/dataviewtype serbest)
  G11  `fun/fnx ... and ...` grubunda cagri cevrimi varsa her uye `.<...>.` metrigi tasir (R5 oz-cagriyi denetler)
  G13  `airlock_nat(`, `airlock_below(`, `airlock_span(`, `airlock_word(`, `airlock_cstr_at(` CAGRILARI src/sys disinda 0
  G15  acik .sats yuzunde ciplak `: int` donen `fun` bildirimi (`= "mac#..."` C baglamalari sayilmaz)
  G16  "mac#..."/"ext#..."/"sta#..." baglama dizeleri yalniz BIND_BOUNDARY dosyalarinda; ATS'te `implement`
       edilip C adiyla disa verilen fonksiyon muaf
  G17  src altindaki her .cats/.h/.c C_SOURCES listesinde
  G26  `val _ = ...` ayni ya da onceki satirda `(* ... *)` / `//` gerekcesi olmadan atilamaz
  G12  kuyruk konumu: her ozyineleme cevrimindeki (oz cagri ve ayni `and` grubu) cagri kuyruk konumunda olmali
       ya da BOUNDED_RECURSION'da (dosya, adlar, statik sinir, gerekce) listelenmeli. Metin sezgisi: cagridan
       once `then/else/in/andalso/orelse/=>/begin/||/&&` ya da govde basi, sonra `end/)/|/else/and/where` ya da
       govde sonu; ciplak `(f(x))` grubu ve `(a; f(x))` ardisikliginin son elemani grubun konumunu alir;
       `val r = f(x) [prval ...]* in r end` kuyruk sayilir. Sinir: `val y = if c then f(x) else 0` gibi
       kuyruk olmayan bir `if` icindeki dal kuyruk sanilir (eksik rapor); uretilen C'nin atlama yaptigi
       denetlenmez (`fun` grubunda karsilikli kuyruk cagrisini ATS yalniz `fnx` ile donguye cevirir).
       `--list-non-tail` hepsini (muaflar dahil) yazar.
  G14a `airlock_nat(imax(0, ...))` / `airlock_nat(max(0, ...))` her yerde yasak
  G14b sessiz kirpma (`imax/max/imin/min(SABIT, ...)`, `if x < K then K`, `if x > m then m` ve <= / >=) ayni ya
       da onceki satirda `(* clamp: neden *)` gerekcesi ister (gerekcenin dogrulugu denetlenmez)
  G14c `status=rejected` (ya da JSON `"status":"rejected"`) iceren her dize ayni dizede `reason=` ve
       `fallback=` alanlarini adlandirir
  G28  muafiyet tablolarinin (GROWTH_TABLES) ve rules.toml ratchet sayilarinin git HEAD'e gore BUYUMESI. Yalniz
       `--strict` ya da MINEPAINT_FREEZE_STRICT=1 ile engeller: mesru bir muafiyet eklemek mumkun kalir ama
       gorunur bir adimdir (rapor satiri + inceleme). HEAD'de olmayan tablo bos sayilir.
  G28r ratchet asimi: scripts/rules.toml [ratchet.KURAL] icinde dosyanin gercek sayisi donmus sayiyi asti
  G28s bayat muafiyet: donmus sayi gercekten buyuk / dosyada 0 ihlal; ya da "burada izinli" listesinin
       (EXT_BOUNDARY, BIND_BOUNDARY, C_SOURCES, CAP_SITES, TEXT_C_ALLOWED, R16_LOOP_ALLOWED,
       BOUNDED_RECURSION) bir satiri artik hicbir ihlali muaf tutmuyor. ASSUME_OWNERS / ASSUME_ALLOWED zaten tam
       sayi esitligiyle denetlenir (G03, R2). Bayat denetimi yalniz tam agacta (`--src` yokken) kosar.

Ratchet: rules.toml'da `[ratchet.KURAL]` tablosu olan kuralin ihlalleri tek tek engellemez (rapor olarak
yazilir); engelleme G28r/G28s'tedir. `--freeze KURAL` tabloyu bugunku sayilardan yeniden uretir (kod
duzeltildikce kucultmek icin; yeni bir kurali dondurmak da buyume sayilmaz, cunku onceden tavan yoktu).

Diger secenekler: `--list-non-tail` (G12 listesi), `--freeze KURAL`, `--selftest` (tests/rule_fixtures/
fiksturleri `// beklenen: KURAL` isaretleriyle G12/G14a/G14b/G14c'yi; ratchet, bayat tablo ve HEAD buyume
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
    "G04": "block",
    "G05": "block",
    "G05b": "block",
    "G06": "block",
    "G06b": "block",
    "G08": "block",
    "G11": "block",
    "G13": "block",
    "G15": "block",
    "G16": "block",
    "G17": "block",
    "G26": "block",
    "G12": "block",
    "G14a": "block",
    "G14b": "block",
    "G14c": "block",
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
            report("R4", path, n, "mp_id_ptr yalniz .sats/cprelude.h", raw)
        if re.search(r"\bOption\(|\bSome\(|\bNone\(\)", b):
            report("R7", path, n, "kutulu Option/Some/None yasak (bellek sizintisi)", raw)
        if re.search(r"\bfun\s+gl(?!X)[A-Z]\w*\s*[({]", b) and not path.endswith("gl/gl_io.sats"):
            report("R9", path, n, "GL bildirimi yalniz gl_io.sats", raw)
        if re.search(r"\bfun\s+glX\w*\s*[({]", b) and not path.endswith("gl/glx.sats"):
            report("R9", path, n, "glX bildirimi yalniz glx.sats", raw)
        if re.search(r"\b(malloc|free|memset|realloc)\(", b) and not path.endswith("sys/libc.dats") and not path.endswith(C_EXT):
            report("R10", path, n, "ham bellek cagrisi yalniz libc.dats", raw)
        if re.search(r"\bfun\s+(X[A-Z]\w*|mp_x_(?!default_screen|root_window)\w+|mp_XCreateWindow|c_xi2_(?:query_\w+|select_root_events|device_class_val_label|cookie_get_data|cookie_free_data))\s*[({]", b) and not path.endswith("x11/x_io.sats"):
            report("R11", path, n, "X11 bildirimi yalniz x_io.sats", raw)
        if re.search(r"\bfun\s+(fopen|fclose|fgets|fputs|fflush|fileno|fsync|rename|perror|fseek|ftell|rewind|getenv|mkdir)\s*[({]", b) and not path.endswith("sys/fs_io.sats"):
            report("R11", path, n, "dosya/ortam bildirimi yalniz fs_io.sats", raw)
        if re.search(r"\bfun\s+(gettimeofday|usleep)\s*\(", b) and not path.endswith("sys/libc.dats"):
            report("R11", path, n, "zaman bildirimi yalniz libc.dats", raw)
        if path.endswith((".dats", ".hats")) and re.search(r"\b(stderr_ref|stdout_ref|fprint\w*!?|println!?|prerr\w*)\b", b) and not path.endswith(("sys/libc.dats", "sys/airlock.dats")):
            report("R11", path, n, "stderr/stdout yazimi yalniz libc.dats (LOG_IO)", raw)
        if re.search(r"\b(MpText|MpXEvent|MpSwa|MpHints|MpDisplay|MpVisual|MpXVisual|MpGlCtx)\b|\b(text_of|xev_of|swa_of|hints_of|buf_ptr|dpy_of|text_str)\(", b):
            report("R13", path, n, "odunc gorunum tipi yasak (sahipli Buf(k)/Display kullanin)", raw)
        if re.search(r"\b(mp_x_open_display|mp_x_close_display|glXCreateContext|glXDestroyContext)\(", b) and path.endswith((".dats", ".hats")) and not path.endswith(("window/window.dats",)):
            report("R14", path, n, "yasam dongusu cagrisi yalniz window.dats", raw)
        m19 = re.search(r"\bText\(.*\"mac#(\w*)\"", l)
        if m19 and ">> TextRaw" not in l and m19.group(1) not in TEXT_C_ALLOWED:
            report("R19", path, n, "Text(n) degismezi (NUL sonlu): yalniz izinli C islemleri Text alir", raw)
        if m19 and ">> TextRaw" not in l and m19.group(1) in TEXT_C_ALLOWED:
            table_use["TEXT_C_ALLOWED"][m19.group(1)] += 1
        # primplement satiri (sys/capability.dats: ispat) cagri yeri degildir.
        if path.endswith((".dats", ".hats")) and re.search(r"\bcap_(mint|burn)\b", b) and not re.match(r"\s*primplement\b", b):
            if not path.endswith(CAP_SITES):
                report("R18", path, n, "cap_mint/cap_burn yalniz *_new/*_claim/*_stash/*_free kaynak modullerinde", raw)
            else:
                table_use["CAP_SITES"][next(c for c in CAP_SITES if path.endswith(c))] += 1
        # Yetki sizmaz: CAP_AUTH_X adi yalniz capability.sats'ta ve X'in assume sahibinde gecer (bir sahip yetkisini
        # dondururen bir fonksiyon yayimlarsa tipteki sinir delinirdi).
        for m in re.finditer(r"\bCAP_AUTH_\w+", b):
            owner = ASSUME_OWNERS.get(m.group(0))
            if not path.endswith("sys/capability.sats") and rel(path) != owner:
                report("R18", path, n, "%s yalniz sys/capability.sats ve sahibi %s icinde" % (m.group(0), owner), raw)
        if re.search(r"\bairlock_[a-z0-9]*_n\b|\bairlock_alloc\b", b):
            report("R8", path, n, "ptr tamponu hava kilidi yasak (tipli arrayref kullanin)", raw)
        if s.ats and re.search(r"\bcase-", b):
            report("R6", path, n, "case- yasak", raw)


TEXT_C_ALLOWED = ("sscanf", "fopen", "fputs", "rename", "mkdir", "strcasestr", "mp_text_byte", "unlink")
# R18 cagri yerleri = CAP_AUTH_* assume sahipleri (ASSUME_OWNERS); tip zaten baska yerde uretimi reddeder.
CAP_SITES = ("draw_engine/mapping.dats", "draw_engine/brush.dats", "canvas/layer.dats", "canvas/canvas.dats", "window/window.dats", "sys/effect_root.dats")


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
R16_LOOP_ALLOWED = {
    "src/sys/cprelude.h": ("airlock_cstr_len",),   # NUL'a kadar en fazla MP_AIRLOCK_CAP bayt sayan sinir korumasi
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
    "window/window.dats": 5,   # MpApp, Display, GlCtx, Vis + CAP_AUTH_WINDOW
    "x11/xi2.dats": 2,         # DevList + Xi2State
    "window/input.dats": 1,    # InputState
    "sys/libc.dats": 4,        # File, Buf, Text, TextRaw
    "sys/capability.dats": 1,  # CAP (= unit_v: tek model, ispatlar burada)
    "sys/effect_root.dats": 1, # CAP_AUTH_ENV
    "canvas/layer.dats": 3,    # CAP_AUTH_LAYER + LayerId + LayerArena
    "canvas/canvas.dats": 3,   # CAP_AUTH_CANVAS + CanvasId + CanvasArena
    "draw_engine/mapping.dats": 2,  # CAP_AUTH_MAPPING + MappingId
    "draw_engine/brush.dats": 3,    # CAP_AUTH_BRUSH + BrushId + BrushArena
}

# G03: ad -> sahip dosya. Iki grup:
#  * temsil assume'lari (kullanici onayli 9; tablo yalniz kuculur): sahip modul ham `ptr` tutar, degismez yazarla
#    korunur (libc.dats'takilerin degismezleri assume satirinda yazili).
#  * yetki/kanit assume'lari (7): `= unit_p` / `= unit_v`, calisma zamani temsili ve aksiyomu yoktur; yalniz soyutlugu
#    sahip dosyaya acar. Bu tablonun "tek sahip" kurali, cap_mint'in sahip disinda TIPCE uretilememesinin dayanagidir.
ASSUME_OWNERS = {
    "MpApp": "src/window/window.dats",
    "Display": "src/window/window.dats",
    "GlCtx": "src/window/window.dats",
    "Vis": "src/window/window.dats",
    "DevList": "src/x11/xi2.dats",
    "File": "src/sys/libc.dats",
    "Buf": "src/sys/libc.dats",
    "Text": "src/sys/libc.dats",
    "TextRaw": "src/sys/libc.dats",
    "CAP": "src/sys/capability.dats",
    "CAP_AUTH_ENV": "src/sys/effect_root.dats",
    "CAP_AUTH_WINDOW": "src/window/window.dats",
    "CAP_AUTH_LAYER": "src/canvas/layer.dats",
    "CAP_AUTH_CANVAS": "src/canvas/canvas.dats",
    "CAP_AUTH_MAPPING": "src/draw_engine/mapping.dats",
    "CAP_AUTH_BRUSH": "src/draw_engine/brush.dats",
    # Tutamac assume'lari (4): soyut duz tutamac tipi (abst@ype X(i) = int) temsilini (int(i)) yalniz arena sahibine
    # acar; baska modulde tutamac turleri karistirilamaz ve tamsayi islemi yapilamaz. C ABI'si int (degismez).
    "LayerId": "src/canvas/layer.dats",
    "CanvasId": "src/canvas/canvas.dats",
    "MappingId": "src/draw_engine/mapping.dats",
    "BrushId": "src/draw_engine/brush.dats",
    # Durum sahibi assume'lari (5; G25: surec omurlu global yok): dogrusal kutu (datavtype) icindeki dogrusal kayit;
    # kabuk acar, odunc verir, kapanista birakir. Temsil yalniz sahip dosyada acik; ham ptr/aksiyom yoktur.
    "BrushArena": "src/draw_engine/brush.dats",
    "LayerArena": "src/canvas/layer.dats",
    "CanvasArena": "src/canvas/canvas.dats",
    "Xi2State": "src/x11/xi2.dats",
    "InputState": "src/window/input.dats",
}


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


# --- R5 ozyineleme --------------------------------------------------------------------------------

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
        prev = "\n".join(s.raw[max(0, idx - 4): idx])
        if "tek izinli sonsuz dongu" in prev:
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


def check_mutual(s):
    groups = fun_groups(s)
    for g in groups:
        if len(g) < 2:
            continue
        names = [m[0] for m in g]
        edges = {m[0]: {o for o in names if re.search(r"\b%s\s*\(" % re.escape(o), m[3])} for m in g}
        # cevrim: bir uyeden kendine >= 2 adimda (ya da dogrudan) donus
        def reach(a):
            seen, stack = set(), [a]
            while stack:
                x = stack.pop()
                for y in edges.get(x, ()):
                    if y not in seen:
                        seen.add(y)
                        stack.append(y)
            return seen
        cyclic = any(m[0] in reach(m[0]) and (edges[m[0]] - {m[0]}) for m in g)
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

        def reach(x0):
            seen, stack = set(), [x0]
            while stack:
                x = stack.pop()
                for y in edges.get(x, ()):
                    if y not in seen:
                        seen.add(y)
                        stack.append(y)
            return seen
        reach_of = {n: reach(n) for n in names}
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

G14A_RE = re.compile(r"\bairlock_nat\s*\(\s*(?:imax|max|g0int_max|g1int_max)\s*\(\s*0\s*,")
G14B_MAX_RE = re.compile(r"\b(?:imax|max|g0int_max|g1int_max|imin|min|g0int_min|g1int_min)\s*\(\s*~?\d+\s*,")
# `if x < K then K` / `if x > m then m`: karsilastirilan sinir ayni dalda dondurulur (sessiz kirpma)
G14B_IF_RE = re.compile(r"\bif\s+\(?\s*([\w.\->]+)\s*(<|<=|>|>=)\s*(~?[\w.]+)\s*\)?\s+then\s+\(?\s*(~?[\w.]+)\b(?!\s*[(\[+\-*/])")
STR_LIT_RE = re.compile(r'"(?:\\.|[^"\\\n])*"')


def check_g14(s):
    if not s.ats:
        return
    for m in G14A_RE.finditer(s.bare_text):
        n = s.bare_text.count("\n", 0, m.start()) + 1
        report("G14a", s.path, n, "airlock_nat(imax(0, ...)) sessiz kirpma yasak", s.raw[n - 1])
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

# G06b: $extval/$extype/extern val yalniz bu sinir dosyalarinda (bugunku yerler; liste yalniz kuculur).
EXT_BOUNDARY = (
    "src/sys/libc.dats",          # $extype_struct mp_timeval (gettimeofday)
    "src/window/window.dats",     # XC_crosshair, CW* maske sabitleri
    "src/window/events.dats",     # X11 olay turu / tus sabitleri
)

AIRLOCK_CALL_RE = re.compile(r"\b(airlock_nat|airlock_below|airlock_span|airlock_word|airlock_cstr_at)\s*\(")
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
        if re.search(r"\bval\s+_\s*=", b):
            if not ({n - 1, n - 2} & s.cmt_lines):
                report("G26", path, n, "atilan sonuc gerekcesiz (val _ =)", raw)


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
        ret = ret.split("=")[0].strip()
        if ret == "int":
            name = re.match(r"fun\s+(?:\{[^}]*\}\s*)*(\w+)", d)
            report("G15", s.path, idx + 1, "acik yuzde ciplak int donus: %s" % (name.group(1) if name else "?"))


# --- G16 baglama dizeleri, G17 C kaynaklari --------------------------------------------------------

# G16: C'ye baglanan ("mac#"/"ext#"/"sta#") ve ATS'te gerceklenmeyen bildirimler yalniz bu sinir dosyalarinda.
# Liste bugunku yerlerden turetildi (ATS'te implement edilen ve C adiyla disa verilenler muaf); yalniz kuculur.
BIND_BOUNDARY = (
    "src/sys/airlock.sats",     # anth_die_* / airlock_* C ilkelleri (cprelude.h)
    "src/sys/airlock.dats",     # anth_die_*_c
    "src/sys/buf.sats",         # mp_text_byte
    "src/sys/libc.sats",        # libm, sscanf
    "src/sys/libc.dats",        # heap, zaman, stderr
    "src/sys/text_io.dats",     # snprintf yazicilari
    "src/sys/fs_io.sats",       # dosya/ortam (FS_IO)
    "src/gl/gl_io.sats",        # GL cagrilari ve sabitleri (GL_IO)
    "src/gl/glx.sats",          # glX*
    "src/x11/x_io.sats",        # X11 sunucu cagrilari (X_IO)
    "src/x11/event.sats",       # XEvent alan okuyuculari (event.cats)
    "src/x11/raw_box.sats",     # mp_ptr_is_null
    "src/x11/xi2.dats",         # XI2 cihaz listesi okuyuculari (xi2_raw.cats)
    "src/x11/xi2_axis.dats",    # XI2 eksen maskesi okuyuculari (xi2_raw.cats)
    "src/window/events.dats",   # mp_ulint_to_lint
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


# G17: src altindaki C kaynaklari (yalniz bu liste; yeni C dosyasi tasarim karari ister).
C_SOURCES = (
    "src/sys/cprelude.h",       # zorla dahil edilen C on eki (-include)
    "src/sys/checked_int.cats", # G20 isaretli tasma denetimi (_ATS_CCOMP_PRELUDE_USER_)
    "src/sys/memalloc.c",       # G25 ATS_MEMALLOC_USER sayan ayirici (tek C birimi)
    "src/x11/event.cats",       # XEvent alan okuyuculari
    "src/x11/xi2_raw.cats",     # XI2 ham olay okuyuculari
)


def check_c_sources(srcs):
    for path in srcs:
        if path.endswith(C_EXT):
            if rel(path) not in C_SOURCES:
                report("G17", path, 1, "C kaynagi C_SOURCES listesinde degil")
            else:
                table_use["C_SOURCES"][rel(path)] += 1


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
        "C_SOURCES": list(C_SOURCES),
        "CAP_SITES": list(CAP_SITES),
        "TEXT_C_ALLOWED": list(TEXT_C_ALLOWED),
        "R16_LOOP_ALLOWED": ["%s:%s" % (f, fn) for f, fns in R16_LOOP_ALLOWED.items() for fn in fns],
        "BOUNDED_RECURSION": ["%s:%s" % (e[0], ",".join(e[1])) for e in BOUNDED_RECURSION],
    }


def check_stale_tables():
    for table, keys in exemption_tables().items():
        for k in keys:
            if table_use[table][k] == 0:
                violations.append(("G28s", "scripts/check_rules.py", "G28s scripts/check_rules.py %s satiri `%s` artik kullanilmiyor: bayat muafiyet, listeden silin" % (table, k)))
                hits.append(("G28s", "scripts/check_rules.py", 0))


# G28 buyume denetimi: bu adlarin HEAD'deki (git show HEAD:scripts/check_rules.py) degerine gore buyumesi raporlanir.
GROWTH_TABLES = ("ASSUME_ALLOWED", "ASSUME_OWNERS", "EXT_BOUNDARY", "BIND_BOUNDARY", "C_SOURCES", "CAP_SITES",
                 "TEXT_C_ALLOWED", "R16_LOOP_ALLOWED", "BOUNDED_RECURSION")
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
    check_assume(srcs)
    check_bodiless_prfun(srcs)
    check_bindings(srcs)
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
    (G12/G14a/G14b/G14c ve R3/R18 icin eksik ya da fazla bulgu hatadir); ardindan ratchet, bayat tablo ve
    HEAD buyume denetimleri uydurma girdilerle sinanir."""
    global SRC, RATCHET, BOUNDED_RECURSION, EXT_BOUNDARY
    ok = True
    new_rules = ("G12", "G14a", "G14b", "G14c", "R3", "R18")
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
