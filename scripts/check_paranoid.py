#!/usr/bin/env python3
"""paranoyak denetci (G29): kanitin kapsamadigi her yeri listeler. ENGELLEYICI DEGILDIR.

Kapilarin (check_rules.py, check_modules.py, check_c_bindings.py) izin verdigi yerler dahil, ispatin
kapsamadigi her satir gorunur kalir. Cikis kodu her zaman 0'dir; MINEPAINT_PARANOID_STRICT=1 iken esikteki
(--min, varsayilan ORTA) `{acik}` etiketli bir bulgu ya da herhangi bir PX39/PX42 bulgusu cikis kodunu 1 yapar.

Kullanim:
  scripts/check_paranoid.py               esik ORTA ve ustu bulgulari yazar
  scripts/check_paranoid.py --all         tum siddetler ve etiketler (DUSUK ve {ipucu} dahil)
  scripts/check_paranoid.py --min YUKSEK  yalniz YUKSEK
  scripts/check_paranoid.py --explain PX14
  scripts/check_paranoid.py --ozet        kural/siddet/etiket sayilari ve en cok bulgu iceren dosyalar
  scripts/check_paranoid.py --tek-satir   verify.sh icin tek ozet satiri
  scripts/check_paranoid.py --root DIR    baska bir agac (DIR/src, DIR/tests); PX00 atlanir, PX39/PX42 DIR bir git deposuysa
  scripts/check_paranoid.py --kabul-ozet  ACCEPTED satirlari eslesme sayilariyla (bayat satir varsa cikis 1)
  scripts/check_paranoid.py --fn          bulgu satirina icinde bulundugu tanimin adini ekler ([fn:ad])
  scripts/check_paranoid.py --selftest    uydurma girdilerle detektor inceltmelerinin ve kabul tablosunun sinamasi

Siddet: YUKSEK > ORTA > DUSUK. Etiketler:
  {izinli}    onayli istisna (kabul edilmis aksiyom, assume sahibi, sinir listesi, kabuk) altinda
  {gerekceli} ayni ya da onceki satirda gerekce yorumu var (dogrulugu denetlenmez)
  {sinir}     sinir dosyasinda (src/sys, C kaynaklari, C baglama yuzu); yapinin beklendigi yer
  {listede}   donmus bir tabloda: bu dosyadaki ACCEPTED kabul tablosu (tasarim karari, satir basina gerekce), kural
              anlamli kabul (SEMANTIC_ACCEPT: PX39/PX42) ya da kapi zaten [rapor] ile yaziyor (PX00)
  {test}      tests/ altinda
  {ipucu}     kural yok, yalniz dikkat cekme (fonksiyon uzunlugu gibi)
  {acik}      hicbiri: gerekcesiz, istisnasiz bulgu (insanin bakmasi gereken)
Dosya basina bulgu sayisi HEAD'e gore artarsa PX39; denetim araclari / CMake / verify.sh HEAD'den farkliysa PX42.
Ikisi kural anlamiyla {listede}'dir (commit'e kadar bilgi; PX39 yalniz dosyada {acik} bulgu kalmadiysa), STRICT'te
yine engeller. ACCEPTED yalniz kuculur: hicbir {acik} bulguyla eslesmeyen satir HATA satiri olarak yazilir.
Satir kurallari kendi yorum/dize maskesiyle calisir (kapi betiklerinden bagimsiz); PX00 kapi betiklerini ice
aktarir, istisna tablolarini bosaltir ve `--strict` ile kosar (betik o an bozuksa uyari yazar, devam eder).
"""
import contextlib
import importlib.util
import io
import os
import re
import shutil
import subprocess
import sys
from collections import Counter, defaultdict

sys.dont_write_bytecode = True
SCRIPTS = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(SCRIPTS, ".."))
ATS_EXT = (".dats", ".sats", ".hats")
C_EXT = (".cats", ".h", ".c")
SEV_ORDER = {"YUKSEK": 3, "ORTA": 2, "DUSUK": 1}
TAGS = ("{izinli}", "{gerekceli}", "{sinir}", "{listede}", "{test}", "{ipucu}", "{acik}")

FUNC_LEN_HINT = 60          # satir; sinir degil, yalniz {ipucu}
IF_DEPTH_MAX = 2            # Bolum 0 madde 3
GATE_FILES = ("scripts/check_rules.py", "scripts/check_modules.py", "scripts/check_c_bindings.py",
              "scripts/check_paranoid.py", "scripts/check_ast.py", "scripts/verify.sh", "scripts/negative_tests.sh",
              "CMakeLists.txt")
GATE_DIRS = ("cmake/", ".githooks/")
SRC_SYS = "src/sys/"
ACCEPTED_AXIOMS = {"src/sys/capability.sats": ("cap_mint", "cap_burn")}
CAP_SITES = ("src/draw_engine/mapping.dats", "src/draw_engine/brush.dats", "src/canvas/layer.dats",
             "src/canvas/canvas.dats", "src/window/window.dats", "src/sys/effect_root.dats")
ASSUME_OWNER_FILES = ("src/window/window.dats", "src/sys/libc.dats", "src/x11/xi2.dats")

# Kural anlamiyla kabul (dosya listesi degil): HEAD'e gore calisma agaci farki commit'e kadar bilgidir.
SEMANTIC_ACCEPT = {
    "PX39": "dosyanin satir bulgusu HEAD'e gore artti ama her biri incelendi (dosyada {acik} yok); commit'le sifirlanir, "
            "STRICT'te engeller",
    "PX42": "denetim araci / CMake HEAD'den farkli: commit incelemesinde okunur; commit'le sifirlanir, STRICT'te engeller",
}

# Kabul tablosu: satir basina BIR tasarim karari. (kural, dosya ya da dosya demeti [tam yol], eslestirici, gerekce).
# Eslestirici "fn:REGEX" (bulgunun icinde oldugu sutun-0 tanimin adi, tam eslesme) ya da "re:REGEX" (bulgu
# mesajinda arama). Yalniz {acik} bulguya uygulanir ve onu {listede} yapar. Yalniz kuculur: hicbir {acik} bulguyla
# eslesmeyen satir HATA satiri olarak yazilir (G28 ile ayni ilke); `--kabul-ozet` satir basina eslesme sayisini verir.
_ARENA = "int tutamacli tipli arena (onayli cap_mint tasarimi, SKILL G02/G25): "
ACCEPTED = [
    # --- PX05 float->int / daraltma ---
    ("PX05", "src/ui/widgets.dats", "fn:hit_brush_row",
     "float->int yalniz liste bolgesi korumasinin else kolunda: my in [568, ph-8) (NaN korumayi gecemez), sonuc sonlu ve kucuk"),
    ("PX05", "src/window/events.dats", "fn:dispatch_xev",
     "WM_DELETE Atom'u (unsigned long) ClientMessage data.l[0] (long) ile karsilastirilir: X protokolunun temsili, atomlar 29 bit"),
    # --- PX13 tasarim ihlalinde belirleyici durma ---
    ("PX13", ("src/brushes/brush_helpers.hats", "src/brushes/favorites.dats", "src/draw_engine/input_id.dats",
              "src/draw_engine/setting_id.dats"),
     "fn:table_iget|table_fget|table_sget|table_span|favorites_brush_name|favorites_apply|input_of|setting_of",
     "sabit firca/ayar tablosuna aralik disi indeks, ters aralik ya da gecersiz kod: tablo uretim hatasi (SKILL: sabit tabloya "
     "aralik disi indeks tasarim ihlalidir, anth_die_*)"),
    ("PX13", "src/draw_engine/mapping.dats", "fn:input_parse|point_parse|minepaint_mapping_set_n|curve_count|used_count",
     "egri girdi/nokta indeksi ve n sabit firca tablolarindan gelir; aralik disi tablo hatasi, n_get/used_get saklanan "
     "sayac degismezi"),
    ("PX13", "src/canvas/canvas.dats", "fn:canvas_alloc", _ARENA + "CANVAS_CAP yuvasi tukendi"),
    ("PX13", "src/canvas/layer.dats", "fn:recycle_layer|layer_new|probe_insert",
     _ARENA + "katman yuvasi tukenmesi, bos-liste tasmasi, tile hash tablosu dolu (MAX_TILES)"),
    ("PX13", "src/canvas/stroke_queue.dats", "fn:queue_of|recycle_node|make_node",
     _ARENA + "olu kuyruk tutamaci, dugum havuzu (STROKE_CAP) tukenmesi / bos-liste tasmasi"),
    ("PX13", "src/draw_engine/brush.dats", "fn:alloc_brush|recycle_brush|m_claim",
     _ARENA + "firca yuvasi tukenmesi, bos-liste tasmasi, fircanin kendi egrisinin claim'i basarisiz (sahiplik degismezi)"),
    ("PX13", "src/draw_engine/mapping.dats", "fn:find_free_slot", _ARENA + "egri arenasi dolu (brush_arenas_fit kapasiteyi kanitlar)"),
    ("PX13", "src/draw_engine/rng.dats", "fn:find_slot|rng_double_next",
     _ARENA + "uretec yuvasi dolu (BRUSH_CAP <= RNG_CAP kanitli) ya da olu yuvadan okuma"),
    ("PX13", "src/draw_engine/rng.dats", "fn:seed_outer_loop|next_live",
     "Knuth ran_array (libmypaint): tohum dongusu en cok 36 adim, 64 tavan; saklanan arr_pos [0, QUALITY) disi durum bozulmasi"),
    ("PX13", "src/draw_engine/brush.dats", "fn:dab_loop", "onayli tek yakit (SKILL G11): FUEL_DABS_PER_MOTION asilirsa DieFuelDab"),
    ("PX13", "src/ui/color.dats", "fn:sector_of",
     "HSV sozlesmesi h in [0,1] (her cagiran kirpar ya da sabit verir): ton disi/NaN tasarim ihlali"),
    # --- PX14 kirpma ---
    ("PX14", "src/draw_engine/brush.dats", "fn:count_dabs_to|update_actual_geometry|restart_stroke",
     "libmypaint ACTUAL_RADIUS_MIN/MAX (0.2, 1000) kirpmasi motor anlamidir (gerekce clamp_radius taniminda); referansla bit-bit"),
    ("PX14", "src/ui/widgets.dats", "fn:widgets_on_wheel|sync_panel_layout",
     "kaydirma konumu liste araligina oturtulur: UI yerlesim politikasi, ret anlami yok (gerekce sidebar_state.sats clamp_scroll)"),
    # --- PX24 kayan bolen (IEEE: sifira bolme tanimli inf/NaN; risk float->int'te, PX05 orada denetler) ---
    ("PX24", ("src/canvas/canvas.dats", "src/canvas/layer.dats"),
     "fn:draw_layer_content|cam_shift|canvas_start_stroke|canvas_drag_stroke|tile_bleed_rect",
     "tuval zoom'u 1.0 ile kurulur ve tek yazicisi wheel_zoom [0.02, 50] araligina oturtur: bolen pozitif"),
    ("PX24", "src/draw_engine/brush.dats", "fn:dabs_needed|opaque_linearized|compute_anti_aliased_dab",
     "libmypaint dab matematigi: yaricaplar clamp_radius ile >= 0.2, dpp >= 1 (linearize > 0.001), anti-alias paydalari "
     "min_fadeout > 0 kolunda pozitif; bit-bit esitlik icin ifade degistirilmez"),
    ("PX24", "src/draw_engine/helpers.dats", "fn:unit_of_row", "spec_offset() = 1 - 1e-7 sabittir (pozitif)"),
    ("PX24", "src/draw_engine/mapping.dats", "fn:eval_segment",
     "den = x1 - x0; ayni fonksiyonun `x0 = x1` koruma kolu bu yolu ayirir (else kolunda sifirdan farkli)"),
    ("PX24", "src/ui/color.dats", "fn:hue_sextant", "delta tek cagiran rgb_to_hsv'nin `delta < 0.00001` koruma dalindan sonra gelir"),
    ("PX24", "src/ui/sidebar_state.dats", "fn:slider_get_pct", "kaydirici araliklari get_slider_info'da sabittir, her kolda lo < hi"),
    # --- PX28 modul ici degisebilir durum ---
    ("PX28", "src/canvas/canvas.dats", r"re:durum (g_alive|g_claim|g_canvas|g_fresh)$", _ARENA + "tuval arenasi dizileri"),
    ("PX28", "src/canvas/layer.dats", r"re:durum (g_lcount|g_lclaim|g_lfree|g_lfresh|g_lnfree|g_tx|g_ty|g_tex|g_fbo|g_table)$",
     _ARENA + "katman/tile arenasi ve tile hash tablosu"),
    ("PX28", "src/canvas/stroke_queue.dats", r"re:durum (g_x|g_y|g_p|g_t|g_next|g_fresh|g_nfree|g_free)$",
     _ARENA + "vurus kuyrugu dugum havuzu (SoA)"),
    ("PX28", "src/draw_engine/brush.dats",
     r"re:durum (g_alive|g_reset|g_claim|g_rng|g_state|g_base|g_val|g_map|g_fresh|g_nfree|g_free)$",
     _ARENA + "firca arenasi (durum/ayar/egri tutamaci dizileri)"),
    ("PX28", "src/draw_engine/mapping.dats", r"re:durum (g_alive|g_claim|g_base|g_inputs|g_used|g_n|g_x|g_y)$",
     _ARENA + "egri arenasi"),
    ("PX28", "src/draw_engine/rng.dats", r"re:durum (g_pos|g_u|g_buf)$", _ARENA + "uretec durum dizileri"),
    ("PX28", "src/ui/state.dats", r"re:durum (g_pal|g_ui)$",
     "ui modulunun tekil arayuz durumu ve paleti: tek is parcacikli olay dongusu, yalniz ui_get/palet yuzunden erisilir"),
    ("PX28", "src/window/input.dats", r"re:durum g_in$", "tekil giris aygiti durumu (arac/basinc/zaman): tek is parcacikli olay dongusu"),
    ("PX28", "src/x11/xi2.dats", r"re:durum (g_devs|g_xi)$|ref<XI2DevInfo>",
     "XI2 aygit tablosu (128 aygit kimligi) ve arka uc durumu: sunucu aygit kimligiyle indekslenen tekil tablo, new_dev_info yuvalari"),
    # --- PX38 sessiz varsayilan ---
    ("PX38", "src/ui/sidebar_state.dats", "fn:scroll_max", "0 gercek degerdir (liste sigiyor), basarisizlik yedegi degil"),
    ("PX38", "src/x11/xi2_axis.dats", "fn:mask_bits",
     "negatif mask_len reddi bos maske sayilir (fallback=empty_mask, tanim ustu yorum); olay basina sicak yol, log yetkisi yok"),
]

EXPLAIN = {
    "PX00": ("YUKSEK/ORTA", "Kapi kurallari istisnasiz: check_rules/check_modules/check_c_bindings bos istisna tablolari "
             "ve sifir ratchet ile `--strict` kosulur. Normal kosuda gorulmeyen bulgu {izinli} (bir tablo izin veriyor), "
             "normal kosuda da gorulen {listede} (kapi zaten yaziyor)."),
    "PX02": ("YUKSEK", "Aksiyom (`praxi`) ve govdesiz `prfun`: ispatlanmamis onerme. cap_mint/cap_burn kabul edilmis "
             "aksiyomdur ({izinli}); cagri yerleri PX02c olarak listelenir (CAP_SITES disi {acik})."),
    "PX03": ("ORTA", "`assume`: soyut tipin ici acilir; degismezler yazarla korunur (G03 sahip tablosu {izinli})."),
    "PX05": ("ORTA", "Float->int donusumu ve tamsayi daraltma (g0float2int*, f2i, ulint2lint, g0uint2int*, "
             "int2char0...): G20 tasma denetimi bunlari kapsamaz; NaN/aralik disi float C'de tanimsizdir."),
    "PX13": ("YUKSEK/ORTA/DUSUK", "Calisma zamani daraltma/durma: airlock_nat (YUKSEK, src/sys disinda), anth_die_* "
             "(anth_die_flat<T> dahil), anth_require (ORTA), nat_try/ix_try (DUSUK: gorunur ret; sonuc bool'u tanimin "
             "geri kalaninda kullaniliyor ya da demet cagirana iletiliyorsa onayli hava kilidi kalibi {izinli})."),
    "PX14": ("ORTA", "Kirpma: imax/imin/max/min, `if x < K then K` (K sabit; int ya da float). Sessiz kirpma ret yerine gecemez (G14)."),
    "PX17": ("DUSUK/ORTA", "Atilan sonuc: `val _ =` (G26 gerekce ister), seen_* ve `(* seen: *)`."),
    "PX21": ("DUSUK", "Acik .sats yuzunde ciplak `int` parametre (aralik/indeks tipte yok). C baglamalari {sinir}; "
             "`*_try(i): @(bool, T)` ayristiricilari bulgu degildir (girdisi tanim geregi dis tamsayi)."),
    "PX24": ("ORTA", "Sabit olmayan bolene bolme/mod: sifira bolme ispatlanmaz (G20 yalniz calisma zamaninda durdurur). "
             "Bulgu degil: pozitif sabit / #define, statik pozitif tip (`{p:pos}`, `int(20)`, `[p:pos] int(p)`, pozitif "
             "typedef, pozitif donuslu fonksiyon), `val x = floor_f(.., K>0)`, `val x = if x' <= K then K'>0 else x'`, "
             "ayni satirda/ust satirda `if x > K` (K >= 0), else kolunda `if x <= K / x = 0 / f_lte(x, K) then` koruma "
             "dali; `fn f_div(a, b) = g0float_div(a, b)` sarmalayicisi (cagri yerleri denetlenir)."),
    "PX27": ("ORTA", "Kapanis/lambda (lam, llam, fix, cloref, cloptr): GC'siz ortamda tahsis ve yakalanan durum."),
    "PX28": ("ORTA", "Degisebilir global durum: dosya duzeyinde arrayref/ref/var (sag taraf alt satirda olabilir) ve "
             "ref insasi. Sabit veri tablolari (arrayref_make_arrpsz) {izinli}; tip konumundaki `ref(T)` bulgu degildir."),
    "PX30": ("ORTA", "`.dats`/`.hats` icinde `extern`: acik yuzu atlayan bildirim (govdesi \"mac#\"/\"ext#\" olan "
             "baglama {sinir}; baslik birden cok satira bolunmus olabilir)."),
    "PX33": ("ORTA", "C icinde riskli yapi: dongu, malloc/free, tip donusumu (cast), isaretci aritmetigi, memcpy/sprintf."),
    "PX36": ("ORTA", "Elle dogrusal tuketim (free@, __free, ptr_free)."),
    "PX37": ("ORTA", "Ham `ptr` tipi imzada ya da kayit alaninda. C yuzu {sinir}, `abs*type X = ptr` temsili {izinli}."),
    "PX38": ("DUSUK/ORTA", "Sessiz varsayilan dal: `else 0`, `else \"\"`, `=> 0`, `=> \"\"`. Bulgu degil: kapsamli "
             "case+ tablosunda `| Kurucu(..) => 0` kolu ve `if b then 1 else 0` bool kodlamasi."),
    "PX39": ("ORTA", "Dosya basina satir-kurali bulgu sayisi HEAD'e gore artti."),
    "PX41": ("YUKSEK", "Zayif negatif test: `// beklenen:` yok ya da cok genis (her hatayla eslesir)."),
    "PX42": ("YUKSEK", "Denetim araci / verify.sh / negative_tests.sh / CMake HEAD'den farkli (kapiyi gevsetebilir)."),
    "PX43": ("DUSUK", "TODO/FIXME/XXX/HACK yorumu."),
    "PX46": ("ORTA", "`if` ic ice derinligi 2'yi asiyor (Bolum 0 madde 3; `else if` zinciri derinlestirmez). Sezgisel."),
    "PX47": ("ORTA", "Bayrak parametresi: bool ya da 0/1 int parametre govdenin basinda hemen dallaniyor "
             "(Bolum 0 madde 1: iki fonksiyon ya da datatype + case+)."),
    "PX48": ("DUSUK", "Uzun fonksiyon (> %d satir): sinir yok, yalniz {ipucu}." % FUNC_LEN_HINT),
    "PX49": ("ORTA", "Serbest metin log: log_* cagrisindaki dize anahtar=deger ya da JSON degil (Bolum 0 madde 11)."),
}

# --- yorum / dize maskesi (kapilardan bagimsiz kopya) ---------------------------------------------

CHAR_RE = re.compile(r"'(\\[^'\n]{1,4}|[^\\'\n])'")


def mask(text, ats):
    """(kod, ciplak, yorum_satirlari): kod = yorumlar bosluk; ciplak = yorum + dize bosluk."""
    n = len(text)
    cmt, lit = [], []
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
            d, j = 0, i
            while j < n:
                if text.startswith("(*", j):
                    d, j = d + 1, j + 2
                elif text.startswith("*)", j):
                    d, j = d - 1, j + 2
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
    cl = set()
    for a, b in cmt:
        first = text.count("\n", 0, a)
        cl.update(range(first, first + text.count("\n", a, b) + 1))
    return "".join(code), "".join(bare), cl


class Src:
    def __init__(self, r, text):
        self.r = r
        self.ats = r.endswith(ATS_EXT)
        self.text = text
        self.raw = text.split("\n")
        code, bare, self.cmt = mask(text, self.ats)
        self.code_text, self.bare_text = code, bare
        self.code = code.split("\n")
        self.bare = bare.split("\n")
        self._bind = None
        self._encl = None
        self._fstart = None

    def justified(self, idx):
        """0 tabanli satir idx ya da bir onceki satirda yorum var mi."""
        return idx in self.cmt or (idx - 1) in self.cmt

    def bindings(self):
        """satir -> "mac"/"ext": satir, govdesi `= "mac#.."` / `= "ext#.."` olan TEK bir bildirim basligi icinde
        (bicimleyici basligi birden cok satira boldugunde de; ornek: `extern fun f(\\n  a: int\\n): int = "mac#f"`)."""
        if self._bind is None:
            self._bind = {}
            offs = line_offsets(self.bare)
            for idx, b in enumerate(self.bare):
                if not DECL_START_RE.match(b):
                    continue
                he = header_end(self.bare_text, offs[idx])
                hdr = self.bare_text[offs[idx]:he]
                if he >= len(self.bare_text) or re.search(r"\n(?![\s)])", hdr):
                    continue   # govdesiz bildirim: '=' bir sonraki bildirime ait
                m = re.match(r'\s*"(mac|ext)#', self.code_text[he + 1:he + 81])
                if m:
                    for k in range(idx, self.bare_text.count("\n", 0, he) + 1):
                        self._bind[k] = m.group(1)
        return self._bind

    def enclosing(self, idx):
        """idx satirini iceren sutun-0 tanimin adi (fun/fn/implement/and/extern fun) ya da None."""
        if self._encl is None:
            self._encl, self._fstart = [], []
            cur, start = None, 0
            for k, b in enumerate(self.bare):
                if b[:1].strip():
                    m = TOP_FN_RE.match(b)
                    if m:
                        cur, start = m.group(1), k
                    elif not CONT_START.match(b.strip()):
                        cur, start = None, k
                self._encl.append(cur)
                self._fstart.append(start)
        return self._encl[idx]

    def fn_start(self, idx):
        self.enclosing(idx)
        return self._fstart[idx]


# --- bulgu ----------------------------------------------------------------------------------------

class Hit:
    __slots__ = ("rule", "sev", "tag", "r", "line", "msg", "kabul")

    def __init__(self, rule, sev, tag, r, line, msg):
        self.rule, self.sev, self.tag, self.r, self.line, self.msg = rule, sev, tag, r, line, msg
        self.kabul = None   # eslesen ACCEPTED satiri (indeks) ya da SEMANTIC_ACCEPT kurali

    def text(self):
        return "%s %-6s %-11s %s:%d %s" % (self.rule, self.sev, self.tag, self.r, self.line, self.msg)


def is_public_sats(r):
    return r.endswith(".sats") and "/private/" not in r and "_internal." not in r


def in_test(r):
    return r.startswith("tests/")


def tag_for(s, idx, boundary=False, default="{acik}"):
    if in_test(s.r):
        return "{test}"
    if s.justified(idx):
        return "{gerekceli}"
    if boundary:
        return "{sinir}"
    return default


def snippet(s, idx):
    return s.raw[idx].strip()[:110]


DECL_HEAD_RE = re.compile(r"\b(fun|fn|fnx|implement|and|prfun|prfn|praxi|castfn|val|macdef)\s+(?:\{[^}]*\}\s*)*$")


def is_decl_site(b, start):
    return bool(DECL_HEAD_RE.search(b[:start]))


DECL_START_RE = re.compile(r"^\s*(?:extern\s+)?(?:fun|fn|castfn|prfun)\b")
TOP_FN_RE = re.compile(r"^(?:extern\s+)?(?:fun|fn|fnx|implement|and|prfun|prfn|castfn)\b\s*(?:\{[^}]*\}\s*)*(\w+)")


# --- statik pozitiflik (PX24): bolenin sifir olamayacagi tipte ya da yerel koruma dalinda gorunuyor mu ---------

GLOBAL_DEFINES = {}    # ad -> sayi (#define AD sayi; tum agac)
FN_HDRS = {}           # fonksiyon adi -> baslik metni (tum agac; donus tipi icin)
TYPEDEFS = {}          # typedef adi -> tanim metni (tum agac)
NUM_ONLY_RE = re.compile(r"^\(?\s*(~|-)?\s*(\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?[fFlLuU]*\s*\)?$")
DEFINE_RE = re.compile(r"^\s*#define\s+(\w+)\s+(.+?)\s*$", re.M)
CAST_FN_RE = re.compile(r"^(?:i2f|i2d|g[01]int2float\w*|g[01]int2double\w*|g0i2f)\s*\(")
QUANT_RE = re.compile(r"\{([^{}]*)\}")


def num_val(t):
    m = NUM_ONLY_RE.match(t.strip())
    if not m:
        return None
    v = float(m.group(2))
    return -v if m.group(1) else v


def strip_outer(e):
    e = e.strip()
    while e.startswith("(") and call_span(e, 0) == e:
        e = e[1:-1].strip()
    return e


def index_tree(srcs):
    """GLOBAL_DEFINES / FN_HDRS / TYPEDEFS: statik pozitiflik sorgulari icin tum agacin bildirimleri."""
    GLOBAL_DEFINES.clear()
    FN_HDRS.clear()
    TYPEDEFS.clear()
    for s in srcs.values():
        if not s.ats:
            continue
        for m in DEFINE_RE.finditer(s.code_text):
            v = num_val(m.group(2))
            if v is not None:
                GLOBAL_DEFINES.setdefault(m.group(1), v)
        offs = line_offsets(s.bare)
        for idx, b in enumerate(s.bare):
            m = re.match(r"^\s*(?:extern\s+)?(?:fun|fn|fnx)\s+(?:\{[^}]*\}\s*)*(\w+)", b)
            if m:
                FN_HDRS.setdefault(m.group(1), s.bare_text[offs[idx]:header_end(s.bare_text, offs[idx])])
            m = re.match(r"^\s*typedef\s+(\w+)\s*=\s*(.*)$", b)
            if m:
                TYPEDEFS.setdefault(m.group(1), m.group(2))


def sort_pos(var, quant_text):
    """{..} niceleyicilerinde var pozitif mi: `{p:pos}`, `{a,b:pos}`, `{n:int | n > 0}`, `{s:int | 1 <= s; ..}`."""
    for q in QUANT_RE.findall(quant_text):
        decl, _, cons = q.partition("|")
        for part in decl.split(";"):
            names, _, sort = part.partition(":")
            if var not in [x.strip() for x in names.split(",")]:
                continue
            if sort.strip() == "pos":
                return True
            v = re.escape(var)
            if re.search(r"(?:\b%s\s*>\s*0\b|\b%s\s*>=\s*1\b|(?<![\w.])1\s*<=\s*%s\b|(?<![\w.])0\s*<\s*%s\b)" % (v, v, v, v), cons):
                return True
    return False


def type_pos(t):
    """Tip metni statik pozitif tamsayi mi: `Pos`, `intGt(0)`, `[p:pos] int(p)`, `int(20)`, pozitif typedef."""
    t = t.strip()
    if re.match(r"^(Pos|intGt\(\s*0\s*\))\b", t):
        return True
    m = re.match(r"^int\(\s*([^()]+?)\s*\)$", t)
    if m and (num_val(m.group(1)) or 0) > 0:
        return True
    m = re.match(r"^\[\s*(\w+)\s*:([^\]]*)\]\s*int\(\s*(\w+)\s*\)", t)
    if m and m.group(1) == m.group(3) and sort_pos(m.group(1), "{%s:%s}" % (m.group(1), m.group(2))):
        return True
    m = re.match(r"^(\w+)$", t)
    if m and m.group(1) in TYPEDEFS and m.group(1) not in ("int", "float", "double"):
        return type_pos(TYPEDEFS[m.group(1)])
    return False


def fn_returns_pos(name):
    hdr = FN_HDRS.get(name)
    if not hdr:
        return False
    m = re.search(r"\)\s*:\s*(.+?)\s*$", hdr, re.S)
    return bool(m) and type_pos(m.group(1))


def guard_lit(t):
    v = num_val(t)
    return v is not None and v >= 0


def guarded_here(text, x):
    """`if x > K` / `if f_gt(x, K)` (K >= 0) metinde var mi (pozitif dal)."""
    xe = re.escape(x)
    for m in re.finditer(r"\b%s\s*>\s*([~\w.]+)|\b\w*_gt\(\s*%s\s*,\s*([~\w.]+)\s*\)" % (xe, xe), text):
        if guard_lit(m.group(1) or m.group(2)):
            return True
    return False


def guard_clause(text, x):
    """`if x <= K then` / `if x < K then` / `if x = 0 then` / `if f_lte(x, K) then` (K >= 0): koruma dali."""
    xe = re.escape(x)
    for m in re.finditer(r"\bif\b.*?(?:\b%s\s*(<=|<|=)\s*([~\w.]+)|\b\w*_(lte?)\(\s*%s\s*,\s*([~\w.]+)\s*\)).*\bthen\b"
                         % (xe, xe), text):
        op, k = (m.group(1), m.group(2)) if m.group(1) else (m.group(3), m.group(4))
        v = num_val(k)
        if v is None:
            continue
        # else kolunda x > K (<=, lte: K >= 0), x >= K (<, lt: K > 0), x != 0 (=: K = 0)
        if (op in ("<=", "lte") and v >= 0) or (op in ("<", "lt") and v > 0) or (op == "=" and v == 0):
            return True
    return False


def name_pos(s, idx, x):
    """x adi idx satirinda sifir olamaz mi (tip, yerel baglama ya da koruma dali; tanim bolgesine bakilir)."""
    if (GLOBAL_DEFINES.get(x) or 0) > 0:
        return True
    start = s.fn_start(idx)
    region = s.bare[start:idx + 1]
    rtext = "\n".join(region)
    xe = re.escape(x)
    # tip: x: int(V) (V pozitif sabit ya da pozitif niceleyici), x: Pos, x: [p:pos] int(p), x: PozitifTypedef
    for m in re.finditer(r"\b%s\s*:\s*(int\(\s*(\w+)\s*\)|\[[^\]]*\]\s*int\(\s*\w+\s*\)|\w+)" % xe, rtext):
        if type_pos(m.group(1)):
            return True
        if m.group(2) and sort_pos(m.group(2), rtext):
            return True
    # yerel baglama: val x = floor_f(.., K>0) ya da val x = if <x'yi kosul> then K>0 else y
    for m in re.finditer(r"\bval\s+%s\s*(?::\s*\w+\s*)?=\s*(.+)$" % xe, rtext, re.M):
        rhs = m.group(1).strip()
        cm = re.match(r"^(\w+)\s*\(", rhs)
        if cm and call_span(rhs, cm.end() - 1) == rhs[cm.end() - 1:] and fn_returns_pos(cm.group(1)):
            return True   # val x = f(..) ve f'nin donus tipi statik pozitif
        fm = re.match(r"^floor_f\((.*)\)$", rhs)
        if fm:
            args = split_args("(" + fm.group(1) + ")")
            if len(args) == 2 and (num_val(args[1]) or 0) > 0:
                return True
        im = re.match(r"^if\s+(.+?)\s+then\s+(\S+?)\s+else\s+(\w+)$", rhs)
        if im and (num_val(im.group(2)) or 0) > 0 and guard_clause("if %s then" % im.group(1), im.group(3)):
            return True
    # ayni satirda bolmeden once pozitif dal ya da hemen onceki satir `if x > K then`
    if guarded_here(s.bare[idx], x):
        return True
    k = idx - 1
    while k >= start and not s.bare[k].strip():
        k -= 1
    if k >= start and s.bare[k].rstrip().endswith("then") and guarded_here(s.bare[k], x):
        return True
    # koruma dali: onceki bir `if x <= K then ...` ve aradaki `else` (bolme else kolunda)
    for j in range(start, idx):
        if guard_clause(s.bare[j], x) and any(re.match(r"^\s*else\b", s.bare[t]) or re.search(r"\belse\b", s.bare[t])
                                              for t in range(j + 1, idx + 1)):
            return True
    return False


def static_pos(s, idx, expr):
    """Bolen ifadesi sifir olamaz mi: pozitif sabit, #define, pozitif tipli ad/donus, int->float donusumu."""
    e = strip_outer(expr)
    v = num_val(e)
    if v is not None:
        return v != 0
    m = CAST_FN_RE.match(e)
    if m and call_span(e, m.end() - 1) == e[m.end() - 1:]:
        return static_pos(s, idx, e[m.end():-1])
    m = re.match(r"^(\w+)\s*\(", e)
    if m and call_span(e, m.end() - 1) == e[m.end() - 1:]:
        return fn_returns_pos(m.group(1))
    if re.match(r"^\w+$", e):
        return name_pos(s, idx, e)
    return False


# --- satir kurallari ------------------------------------------------------------------------------

NARROW_RE = re.compile(r"\b(g0float2int\w*|f2i|d2i|ulint2lint|lint2int|llint2int|g0uint2int\w*|g0int2int_\w+|"
                       r"int2char0|int2uchar0|int2byte0|i2u|g0int2uint\w*|u2i|sz2i|g0uint2uint_\w+)\b")
CLAMP_RE = re.compile(r"\b(imax|imin|max|min|fmax|fmin|clamp\w*)\s*\(|\bif\s+\(?\s*[\w.>-]+\s*[<>]=?\s*(~?[\d.]+f?)\s*\)?\s+then\s+\2(?![\w.])")
DIV_RE = re.compile(r"(?<![/(*])/(?![/*)])\s*(?![\d.]+f?\b)([A-Za-z_(]\w*)|\bmod\s+(?!\d+\b)([A-Za-z_(]\w*)")
DIVF_RE = re.compile(r"\b(f_div|d_div|g0float_div\w*|g0int_div\w*|g0int_mod\w*|i_div|idiv|div|mod_int\w*)\s*\(")
NUM_RE = re.compile(r"^\s*~?-?[\d.]+[fFlLuU]*\s*$")
LAMBDA_RE = re.compile(r"\b(lam|llam|fix)\b|\bclo(?:ref|ptr)\w*\b")
FREE_RE = re.compile(r"\bfree@|\b__free\b|\bptr_free\b")
TODO_RE = re.compile(r"\b(TODO|FIXME|XXX|HACK)\b")
SILENT_RE = re.compile(r"\belse\s+(0|\"\")\s*$|=>\s*(0|\"\")\s*$|\belse\s+(0|\"\")\s*\)")
PTR_RE = re.compile(r"(?::\s*|\(\s*|,\s*)ptr\b(?!\s*\()|\bptr\s*$")
ABS_PTR_RE = re.compile(r"^\s*(?:abs\w*(?:@ype)?|assume)\s+\w+(?:\([^)]*\))?\s*=\s*ptr\b")
EXTERN_RE = re.compile(r"\bextern\b")
TOPVAR_RE = re.compile(r"^(var|val)\s+(\w+)\b.*=\s*(arrayref_\w+|arrszref\w*|arrayptr\w*|ref_make\w*|ref<|ref\()")
REF_RE = re.compile(r"\bref<|\bref_make\w*|\bref\(")
PX13_RE = re.compile(r"\b(airlock_nat|airlock_below|airlock_span|airlock_word|airlock_cstr_at|anth_die_\w+|anth_require|"
                     r"nat_try|ix_try)\s*[({<]")
DIV_WRAPPER_RE = re.compile(r"^\s*fn\s+(?:f_div|d_div|i_div|idiv)\s*\(\s*(\w+)\s*:\s*\w+\s*,\s*(\w+)\s*:\s*\w+\s*\)\s*:\s*\w+\s*="
                            r"\s*g0(?:float|int)_(?:div|mod)\w*\s*\(\s*\1\s*,\s*\2\s*\)\s*$")
CTOR_ARM_RE = re.compile(r"^\s*\|\s*~?[A-Z]\w*\s*(?:\([^)]*\))?\s*$")
BOOL_CODE_RE = re.compile(r"\bif\s+[^=]*?\s+then\s+1\s+else\s+0\b")


def ref_construct(b, m):
    """REF_RE eslesmesi bir ref INSASI mi (tip konumu degil): `ref<T>(..)`, `ref_make*`, ifadede `ref(x)`.
    `x: ref(T)`, `): ref(T) =`, `tablo<ref(T)>` tip konumudur."""
    if m.group(0).startswith(("ref<", "ref_make")):
        return not is_decl_site(b, m.start())
    before = b[:m.start()].rstrip()
    return not before.endswith((":", "<")) and not is_decl_site(b, m.start())


def try_bool_checked(s, idx, start):
    """nat_try/ix_try sonucunun bool'u kullaniliyor mu: `val @(ok, k) = ix_try(..)` ise `ok` tanimin geri kalaninda
    geciyor olmali (`_` ise atilmistir); baglanmamis cagri (dondurulen / iletilen demet) bool'u cagirana tasir."""
    b = s.bare[idx]
    m = re.search(r"\bval\s+@?\(\s*(\w+)\s*,\s*\w+\s*\)\s*=\s*$", b[:start])
    if not m:
        return not re.search(r"\bval\s+@?\(\s*_\s*,", b[:start])
    ok = m.group(1)
    if ok == "_":
        return False
    end = body_end(s, s.fn_start(idx)) if s.enclosing(idx) else min(len(s.bare) - 1, idx + 20)
    rest = "\n".join([b[start:]] + s.bare[idx + 1:max(end, idx) + 1])
    return bool(re.search(r"\b%s\b" % re.escape(ok), rest))


def silent_exempt(l, m):
    """PX38 istisnasi: `| Kurucu(..) => 0` kapsamli case+ tablosunun bir kolu (joker degil); `if b then 1 else 0`
    bool'un 0/1 kodlamasi (varsayilan degil)."""
    if "=>" in m.group(0):
        return bool(CTOR_ARM_RE.match(l[:l.index("=>", m.start())]))
    return bool(BOOL_CODE_RE.search(l))
C_RISK = (
    (re.compile(r"\b(malloc|calloc|realloc|free)\s*\("), "bellek tahsisi/serbest birakma"),
    (re.compile(r"\b(memcpy|memmove|strcpy|strcat|sprintf|vsprintf|gets)\s*\("), "sinirsiz kopyalama/bicimleme"),
    (re.compile(r"\(\s*(?:const\s+)?(?:unsigned\s+|signed\s+)?(?:char|short|int|long|float|double|void|u?int\d+_t|size_t|"
                r"X\w+|XI\w+|XEvent\w*|XGenericEventCookie)\s*\**\s*\)\s*[\w(&*]"), "tip donusumu (cast)"),
    (re.compile(r"\*\s*\(\s*\w+\s*[+-]|\b\w+\s*(?:\+|-)\s*\w+\s*\)?\s*->|\(\s*\w+\s*\*\s*\)\s*\w+\s*\+|\bptr\s*\+|\+\+\s*\w+\s*\)|\w+\s*\+=\s*\w+.*\*"),
     "isaretci aritmetigi"),
    (re.compile(r"\b(for|while|do|goto)\b"), "dongu/atlama"),
)
LOG_CALL_RE = re.compile(r"\b(log_\w+|\w+_log)\s*\(")
KV_RE = re.compile(r"^\s*(?:[A-Za-z_][\w.]*=[^\s]*\s*)+$")
STR_RE = re.compile(r'"((?:\\.|[^"\\])*)"')


def rule_lines(s):
    """Tek dosyanin satir kurallari (PX00/PX39/PX42 haric). Hit listesi."""
    hits = []

    def add(rule, sev, tag, idx, msg):
        hits.append(Hit(rule, sev, tag, s.r, idx + 1, msg))

    r = s.r
    in_sys = r.startswith(SRC_SYS)
    if not s.ats:
        # C kaynaklari: PX33 ve PX43
        for idx, b in enumerate(s.bare):
            for rx, what in C_RISK:
                if rx.search(b):
                    add("PX33", "ORTA", tag_for(s, idx, boundary=True), idx, "C riskli yapi (%s): %s" % (what, snippet(s, idx)))
            if TODO_RE.search(s.raw[idx]) and idx in s.cmt:
                add("PX43", "DUSUK", "{ipucu}", idx, snippet(s, idx))
        return hits

    topvar_cont = set()
    for idx, b in enumerate(s.bare):
        l = s.code[idx]
        raw = s.raw[idx]
        # PX02 aksiyom / govdesiz prfun
        if re.search(r"\bpraxi\b", b):
            ok = r in ACCEPTED_AXIOMS and any(a in b for a in ACCEPTED_AXIOMS[r])
            add("PX02", "YUKSEK", "{izinli}" if ok else "{acik}", idx, "aksiyom: " + snippet(s, idx))
        for m in re.finditer(r"\bcap_(mint|burn)\b", b):
            if is_decl_site(b, m.start()):
                continue
            ok = r in CAP_SITES
            add("PX02", "ORTA", "{izinli}" if ok else "{acik}", idx, "kabul edilmis aksiyom kullanimi cap_%s" % m.group(1))
        # PX03 assume
        if re.match(r"^\s*assume\s+\w+", b):
            add("PX03", "ORTA", "{izinli}" if r in ASSUME_OWNER_FILES else "{acik}", idx, snippet(s, idx))
        # PX13 calisma zamani daraltma/durma
        for m in PX13_RE.finditer(b):
            name = m.group(1)
            if is_decl_site(b, m.start()):
                continue
            tag = tag_for(s, idx, boundary=in_sys)
            if name.startswith("airlock_"):
                sev = "YUKSEK"
            elif name in ("nat_try", "ix_try"):
                sev = "DUSUK"
                if tag == "{acik}" and try_bool_checked(s, idx, m.start()):
                    tag = "{izinli}"   # onayli hava kilidi kalibi: ret bool'u cagiranca denetleniyor/iletiliyor
            else:
                sev = "ORTA"
            add("PX13", sev, tag, idx, "%s: %s" % (name, snippet(s, idx)))
        # PX14 kirpma
        if any(not is_decl_site(b, m.start()) for m in CLAMP_RE.finditer(b)):
            add("PX14", "ORTA", tag_for(s, idx, boundary=in_sys), idx, "kirpma: " + snippet(s, idx))
        # PX17 atilan sonuc
        if re.search(r"\bval\s+_\s*=", b):
            add("PX17", "DUSUK" if s.justified(idx) else "ORTA", tag_for(s, idx), idx, "atilan sonuc: " + snippet(s, idx))
        if re.search(r"\bseen_\w+\s*\(", b) or re.search(r"\(\*\s*seen:", raw):
            add("PX17", "DUSUK", tag_for(s, idx), idx, "atilan sonuc (seen): " + snippet(s, idx))
        # PX38 sessiz varsayilan (kapsamli case+ icinde kurucu kolu ve bool->0/1 kodlamasi varsayilan degildir)
        m = SILENT_RE.search(l)
        if m and not silent_exempt(l, m):
            sev = "DUSUK" if "=>" in m.group(0) else "ORTA"
            add("PX38", sev, tag_for(s, idx), idx, "sessiz varsayilan: " + snippet(s, idx))
        # PX05 float->int ve daraltma
        for m in NARROW_RE.finditer(b):
            if is_decl_site(b, m.start()):
                continue
            add("PX05", "ORTA", tag_for(s, idx, boundary=in_sys), idx, "donusum/daraltma %s: %s" % (m.group(1), snippet(s, idx)))
        # PX24 sabit olmayan bolen
        if not r.endswith(".sats"):
            for m in DIV_RE.finditer(b):
                dv = m.group(1) or m.group(2)
                st = m.start(1) if m.group(1) else m.start(2)
                if b[st + len(dv):].lstrip().startswith("("):
                    p = b.index("(", st + len(dv))
                    dv = dv + call_span(b, p)
                if static_pos(s, idx, dv):
                    continue
                add("PX24", "ORTA", tag_for(s, idx, boundary=in_sys), idx, "sabit olmayan bolen: " + snippet(s, idx))
                break
        # f_div(a, b) = g0float_div(a, b) sarmalayicisi bulgu degildir: her cagri yeri kendi adiyla denetlenir
        for m in ([] if DIV_WRAPPER_RE.match(b) else DIVF_RE.finditer(b)):
            if is_decl_site(b, m.start()):
                continue
            args = split_args(call_span(l, m.end() - 1))
            if len(args) >= 2 and not NUM_RE.match(args[1]) and not static_pos(s, idx, args[1]):
                fl = m.group(1) in ("f_div", "d_div") or "float" in m.group(1)
                add("PX24", "DUSUK" if fl else "ORTA", tag_for(s, idx, boundary=in_sys), idx,
                    "%s sabit olmayan bolen (%s): %s" % ("kayan" if fl else "tamsayi", args[1][:30], snippet(s, idx)))
        # PX37 ham ptr (C baglamasi: baslik birden cok satira bolunmus olsa da govdesi "mac#"/"ext#")
        binds = s.bindings()
        if PTR_RE.search(b):
            if ABS_PTR_RE.match(b):
                tag = "{izinli}"
            else:
                tag = tag_for(s, idx, boundary=(idx in binds or in_sys))
            add("PX37", "ORTA", tag, idx, "ham ptr: " + snippet(s, idx))
        # PX27 kapanis
        if LAMBDA_RE.search(b):
            add("PX27", "ORTA", tag_for(s, idx), idx, "kapanis/lambda: " + snippet(s, idx))
        # PX28 global durum: dosya duzeyi tanim (sag taraf alt satirda olabilir) ya da ref insasi; tip konumundaki
        # `ref(T)` (parametre / donus / sablon argumani) durumun kendisi degil, ona erisimdir.
        if idx in topvar_cont:
            pass
        else:
            m = TOPVAR_RE.match(b)
            if not m and re.match(r"^(var|val)\s+\w+\b[^=]*=\s*$", b):
                nxt = next((k for k in range(idx + 1, len(s.bare)) if s.bare[k].strip()), None)
                if nxt is not None:
                    m = TOPVAR_RE.match(b.rstrip() + " " + s.bare[nxt].strip())
                    if m:
                        topvar_cont.add(nxt)
            if m:
                tag = "{izinli}" if "arrayref_make_arrpsz" in m.string else tag_for(s, idx)
                add("PX28", "ORTA", tag, idx, "global degisebilir durum %s" % m.group(2))
            elif re.match(r"^var\s+\w+", b) or any(ref_construct(b, rm) for rm in REF_RE.finditer(b)):
                add("PX28", "ORTA", tag_for(s, idx), idx, "global/paylasilan degisebilir durum: " + snippet(s, idx))
        # PX30 extern .dats
        if r.endswith((".dats", ".hats")) and EXTERN_RE.search(b):
            add("PX30", "ORTA", tag_for(s, idx, boundary=(idx in binds)), idx, snippet(s, idx))
        # PX36 elle dogrusal tuketim
        if FREE_RE.search(b):
            add("PX36", "ORTA", tag_for(s, idx, boundary=in_sys), idx, snippet(s, idx))
        # PX43
        if TODO_RE.search(raw) and idx in s.cmt:
            add("PX43", "DUSUK", "{ipucu}", idx, snippet(s, idx))

    if is_public_sats(r):
        hits.extend(rule_bare_int_params(s))
    if r.endswith((".dats", ".hats")):
        hits.extend(rule_if_depth(s))
        hits.extend(rule_flag_params(s))
        hits.extend(rule_func_len(s))
    hits.extend(rule_log_text(s))
    return hits


FUN_HDR_RE = re.compile(r"^([ \t]*)(fun|fn|fnx|and|implement)\b[ \t]*(?:\{[^}]*\}[ \t]*)*(\w+)?")


def header_end(text, start):
    d, i, n = 0, start, len(text)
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


def line_offsets(lines):
    offs = [0]
    for l in lines:
        offs.append(offs[-1] + len(l) + 1)
    return offs


def rule_bare_int_params(s):
    """PX21: acik .sats fun bildirimlerinde ciplak `x: int` parametresi."""
    hits = []
    text = s.bare_text
    offs = line_offsets(s.bare)
    for idx, b in enumerate(s.bare):
        if not re.match(r"^fun\b", b):
            continue
        he = header_end(text, offs[idx])
        hdr = text[offs[idx]:he]
        cut = re.search(r"\n(?![\s)])", hdr)
        if cut:
            hdr = hdr[:cut.start()]   # govdesiz bildirim: baslik bir sonraki sutun-0 bildirimden once biter
        c_face = idx in s.bindings()
        name = re.match(r"fun\s+(?:\{[^}]*\}\s*)*(\w+)", b)
        if name and name.group(1).endswith("_try") and re.search(r"\)\s*:\s*@\(\s*bool\s*,", hdr):
            continue   # *_try(i): @(bool, T) ayristiricisi: girdisi tanim geregi tipsiz dis tamsayidir (G14)
        bare_ps = re.findall(r"(\w+)\s*:\s*int\b(?!\s*\()", hdr.split("):")[0] if "):" in hdr else hdr)
        if bare_ps:
            hits.append(Hit("PX21", "DUSUK", "{sinir}" if c_face else "{acik}", s.r, idx + 1,
                            "acik yuzde ciplak int parametre (%s): %s" % (", ".join(bare_ps), name.group(1) if name else "?")))
    return hits


CONT_START = re.compile(r"^(else|then|in|end|let|\)|\||and|orelse|andalso|where)\b|^\)")


def rule_if_depth(s):
    """PX46: `if` ic ice derinligi > IF_DEPTH_MAX (girintiye dayali sezgisel; `else if` derinlestirmez)."""
    hits = []
    stack = []   # girintiler
    for idx, b in enumerate(s.bare):
        st = b.strip()
        if not st:
            continue
        ind = len(b) - len(b.lstrip())
        cont = bool(CONT_START.match(st))
        while stack and (stack[-1] > ind or (stack[-1] == ind and not cont)):
            stack.pop()
        if re.match(r"^(fun|fn|fnx|implement|and|val|var)\b", b):
            stack = []
        worst = 0
        for m in re.finditer(r"\bif\b", b):
            if re.search(r"\belse\s*$", b[:m.start()]):
                continue   # else if zinciri
            stack.append(ind)
            worst = max(worst, len(stack))
        if worst > IF_DEPTH_MAX:
            hits.append(Hit("PX46", "ORTA", tag_for(s, idx), s.r, idx + 1, "if derinligi %d: %s" % (worst, snippet(s, idx))))
    return hits


PARAM_RE = re.compile(r"\b(\w+)\s*:\s*(bool|int)\b(\s*\(\s*\w+\s*\))?")


def rule_flag_params(s):
    """PX47: bool ya da 0/1 int parametre govdenin ilk satirlarinda dogrudan dallaniyor."""
    hits = []
    text = s.bare_text
    offs = line_offsets(s.bare)
    for idx, b in enumerate(s.bare):
        m = FUN_HDR_RE.match(b)
        if not m or not m.group(3) or m.group(2) == "implement":
            continue
        he = header_end(text, offs[idx])
        hdr = text[offs[idx]:he]
        params = [(p, t) for p, t, ix in PARAM_RE.findall(hdr.split("|")[-1] if "|" in hdr else hdr) if t == "bool" or not ix]
        if not params:
            continue
        body = text[he + 1: he + 1 + 400]
        body = "\n".join(body.split("\n")[:4])
        be = body_end(s, idx)
        whole = text[he + 1: offs[be + 1] if be + 1 < len(offs) else len(text)]
        if re.search(r"\b%s\s*\(" % re.escape(m.group(3)), whole):
            continue   # ozyinelemeli: parametre dongu sayaci/kosulu, bayrak degil
        for p, t in params:
            pe = re.escape(p)
            if t == "bool":
                pat = r"\bif\s+\(?\s*~?\s*%s\s*\)?\s+then\b|\bcase\+?\s+%s\s+of\b" % (pe, pe)
            else:
                pat = r"\bif\s+\(?\s*%s\s*(=|!=|<>)\s*[01]\s*\)?\s+then\b" % pe
            if re.search(pat, body):
                hits.append(Hit("PX47", "ORTA", tag_for(s, idx), s.r, idx + 1,
                                "bayrak parametresi %s: %s hemen dallaniyor" % (m.group(3), p)))
    return hits


def body_end(s, idx):
    """idx satirinda baslayan tanimin son satiri: sonraki sutun-0 (devam olmayan) satirdan once."""
    n = len(s.bare)
    ind = len(s.bare[idx]) - len(s.bare[idx].lstrip())
    j, last = idx + 1, idx
    while j < n:
        t = s.bare[j]
        if t.strip():
            ti = len(t) - len(t.lstrip())
            if ti <= ind and not CONT_START.match(t.strip()):
                break
            if ti == ind and re.match(r"^\s*and\b", t):
                break
            last = j
        j += 1
    return last


def rule_func_len(s):
    """PX48: sutun 0'da baslayan fun/fn/implement/and tanimi FUNC_LEN_HINT satirdan uzun."""
    hits = []
    starts = []
    for idx, b in enumerate(s.bare):
        m = FUN_HDR_RE.match(b)
        if m and not m.group(1):
            starts.append((idx, m.group(3) or "?"))
    for idx, name in starts:
        length = body_end(s, idx) - idx + 1
        if length > FUNC_LEN_HINT:
            hits.append(Hit("PX48", "DUSUK", "{ipucu}", s.r, idx + 1, "fonksiyon %s %d satir" % (name, length)))
    return hits


def call_span(text, start):
    """text[start] '(' konumundan eslesen ')' konumuna kadar."""
    d = 0
    for i in range(start, len(text)):
        if text[i] == "(":
            d += 1
        elif text[i] == ")":
            d -= 1
            if d == 0:
                return text[start:i + 1]
    return text[start:]


def split_args(span):
    """'(a, f(b, c), d)' -> ['a', 'f(b, c)', 'd']."""
    inner = span[1:-1] if span.endswith(")") else span[1:]
    out, d, cur = [], 0, ""
    for ch in inner:
        if ch in "([{":
            d += 1
        elif ch in ")]}":
            d -= 1
        if ch == "," and d == 0:
            out.append(cur.strip())
            cur = ""
        else:
            cur += ch
    out.append(cur.strip())
    return out


def rule_log_text(s):
    """PX49: log_* / *_log cagrisindaki dize sabiti anahtar=deger ya da JSON degil."""
    hits = []
    for m in LOG_CALL_RE.finditer(s.bare_text):
        if is_decl_site(s.bare_text, m.start()):
            continue
        span = call_span(s.code_text, m.end() - 1)
        for sm in STR_RE.finditer(span):
            lit = sm.group(1)
            if not lit.strip():
                continue
            if lit.lstrip().startswith("{") or KV_RE.match(lit):
                continue
            line = s.code_text.count("\n", 0, m.start() + sm.start()) + 1
            hits.append(Hit("PX49", "ORTA", tag_for(s, line - 1), s.r, line, "serbest metin log: \"%s\"" % lit[:70]))
    return hits


# --- testler (PX41) -------------------------------------------------------------------------------

WEAK = {"", ".", ".*", "error", "error\\(3\\)", "error\\(", "patsopt", "FAIL", "failed"}


def rule_tests(srcs):
    hits = []
    for r, s in srcs.items():
        if not (r.startswith("tests/negative/") or r.startswith("tests/runtime/")) or not r.endswith(".dats"):
            continue
        want = None
        for idx, l in enumerate(s.raw[:10]):
            if l.startswith("// beklenen: "):
                want = (idx, l[len("// beklenen: "):].strip())
                break
        if want is None:
            hits.append(Hit("PX41", "YUKSEK", "{test}", r, 1, "negatif test `// beklenen:` tanisi yok"))
        elif want[1] in WEAK or len(want[1]) < 10:
            hits.append(Hit("PX41", "YUKSEK", "{test}", r, want[0] + 1, "beklenen tani cok genis: %s" % want[1]))
    return hits


# --- PX00: kapilar istisnasiz -----------------------------------------------------------------------

BLANK_NAME_RE = re.compile(r"(ALLOWED|OWNERS|BOUNDARY|SITES|SOURCES|RATCHET|FROZEN|EXEMPT|IZIN|MUAF|IMPORTERS|PUBLIC_HATS|"
                           r"SHELL_MODULES|NONTERMINATING|BOUNDED|MACRO_BINDINGS|TABLO|_TABLE)")
KEEP_NAMES = {"RULE_MODE", "EXT", "ATS_EXT", "C_EXT", "INCLUDE_DIRS", "ROOT_SHELL", "RAW_FACES", "TEST_SKIP_DIRS"}
GATE_LINE_RE = re.compile(r"^(?:\[rapor\] )?([A-Z]+\d+[a-z]?)\s+(\S+?)(?::(\d+))?\s+(.*)$")


def load_gate(name, tag):
    path = os.path.join(SCRIPTS, name + ".py")
    spec = importlib.util.spec_from_file_location("px_%s_%s" % (name, tag), path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def blank_tables(mod):
    names = set(getattr(mod, "EXEMPTION_TABLES", ()) or ())
    for k, v in list(vars(mod).items()):
        if k.isupper() and k not in KEEP_NAMES and isinstance(v, (dict, tuple, list, set, frozenset)) and BLANK_NAME_RE.search(k):
            names.add(k)
    for k in sorted(names):
        v = getattr(mod, k, None)
        if isinstance(v, (dict, tuple, list, set, frozenset)):
            setattr(mod, k, type(v)())
    hook = getattr(mod, "paranoid_blank", None)
    if callable(hook):
        hook()
    return sorted(names)


def run_gate(name, tag, blank, argv):
    mod = load_gate(name, tag)
    blanked = blank_tables(mod) if blank else []
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        try:
            mod.main(list(argv))
        except SystemExit:
            pass
    keys = []
    for line in buf.getvalue().splitlines():
        m = GATE_LINE_RE.match(line)
        if not m:
            continue
        keys.append((m.group(1), m.group(2), int(m.group(3) or 1), m.group(4), line.startswith("[rapor] ")))
    return keys, blanked


def rule_gates(warn):
    hits = []
    gates = ["check_rules", "check_modules"]
    if shutil.which("clang"):
        gates.append("check_c_bindings")
    else:
        warn.append("clang yok: check_c_bindings PX00 disinda")
    for g in gates:
        try:
            normal, _ = run_gate(g, "n", False, [])
            strict, blanked = run_gate(g, "b", True, ["--strict"])
        except Exception as e:   # kapi betigi o an bozuk olabilir (baska bir calisma suruyor)
            warn.append("%s calistirilamadi (%s: %s)" % (g, type(e).__name__, str(e)[:120]))
            continue
        seen = {(k[0], k[1], k[2], k[3]): k[4] for k in normal}
        for rule, path, line, msg, _ in strict:
            key = (rule, path, line, msg)
            if key in seen:
                sev = "ORTA" if seen[key] else "YUKSEK"
                tag = "{listede}"
            else:
                sev = "ORTA"
                tag = "{izinli}"
            hits.append(Hit("PX00", sev, tag, path, line, "%s/%s %s" % (g, rule, msg[:120])))
        warn.append("PX00 %s: bosaltilan tablolar: %s" % (g, ", ".join(blanked) or "yok"))
    return hits


# --- git: PX39 / PX42 -------------------------------------------------------------------------------

def git(*args):
    try:
        return subprocess.run(["git", "-C", ROOT] + list(args), capture_output=True, text=True, check=False).stdout
    except OSError:
        return ""


def head_texts(paths):
    """HEAD'deki icerik: yol -> metin (HEAD'de yoksa anahtar yok)."""
    out = {}
    if not paths:
        return out
    try:
        p = subprocess.run(["git", "-C", ROOT, "cat-file", "--batch"], input="".join("HEAD:%s\n" % x for x in paths).encode(),
                           capture_output=True, check=False)
    except OSError:
        return out
    data = p.stdout
    i = 0
    for x in paths:
        nl = data.find(b"\n", i)
        if nl < 0:
            break
        hdr = data[i:nl].decode(errors="replace")
        i = nl + 1
        if hdr.endswith("missing"):
            continue
        size = int(hdr.split()[-1])
        out[x] = data[i:i + size].decode("utf-8", errors="replace")
        i += size + 1
    return out


def rule_growth(cur_counts):
    hits = []
    heads = head_texts(sorted(cur_counts))
    for r, cur in sorted(cur_counts.items()):
        old = 0
        if r in heads:
            old = len(rule_lines(Src(r, heads[r])))
        if cur > old:
            hits.append(Hit("PX39", "ORTA", "{acik}", r, 1, "bulgu sayisi HEAD'e gore artti: %d -> %d (+%d)" % (old, cur, cur - old)))
    return hits


def rule_gate_changes():
    hits = []
    changed = set(git("diff", "--name-only", "HEAD", "--").split())
    changed |= set(git("ls-files", "--others", "--exclude-standard", "--", "scripts", "cmake", ".githooks").split())
    stat = {}
    for line in git("diff", "--numstat", "HEAD", "--").splitlines():
        parts = line.split("\t")
        if len(parts) == 3:
            stat[parts[2]] = "+%s -%s" % (parts[0], parts[1])
    for f in sorted(changed):
        if f in GATE_FILES or f.startswith(GATE_DIRS):
            hits.append(Hit("PX42", "YUKSEK", "{acik}", f, 1, "denetim araci/derleme duzeni HEAD'den farkli (%s)" % stat.get(f, "yeni dosya")))
    return hits


# --- kabul tablosu (ACCEPTED) ve kural anlamli kabul (SEMANTIC_ACCEPT) ------------------------------------------

def fnmatch_path(pat, r):
    return r == pat


def entry_matches(entry, h, srcs):
    rule, files, matcher, _ = entry
    if h.rule != rule or h.tag != "{acik}":
        return False
    files = (files,) if isinstance(files, str) else files
    if not any(fnmatch_path(f, h.r) for f in files):
        return False
    if matcher.startswith("fn:"):
        s = srcs.get(h.r)
        name = s.enclosing(h.line - 1) if s is not None else None
        return name is not None and re.fullmatch(matcher[3:], name) is not None
    if matcher.startswith("re:"):
        return re.search(matcher[3:], h.msg) is not None
    raise ValueError("ACCEPTED eslestirici fn: ya da re: ile baslamali: %r" % matcher)


def apply_accepted(hits, srcs, table):
    """{acik} bulgulari tablo satiriyla eslestirir ({listede}); satir basina eslesme sayisi doner."""
    counts = [0] * len(table)
    for h in hits:
        for i, e in enumerate(table):
            if entry_matches(e, h, srcs):
                h.tag, h.kabul = "{listede}", i
                counts[i] += 1
                break
    return counts


def apply_semantic(hits):
    """PX39/PX42 kural anlamiyla: calisma agacinin HEAD'e gore farki commit'e kadar bilgidir ({listede});
    PX39 ancak dosyadaki her satir bulgusu incelenmisse (hicbiri {acik} degilse) {listede} olur."""
    open_files = {h.r for h in hits if h.tag == "{acik}" and h.rule not in SEMANTIC_ACCEPT}
    counts = Counter()
    for h in hits:
        if h.rule == "PX42" or (h.rule == "PX39" and h.r not in open_files):
            h.tag, h.kabul = "{listede}", h.rule
            counts[h.rule] += 1
    return counts


def fn_label(srcs, h):
    s = srcs.get(h.r)
    name = s.enclosing(h.line - 1) if s is not None and h.line - 1 < len(s.bare) else None
    return " [fn:%s]" % name if name else ""


# --- oz sinama (--selftest): uydurma girdilerle detektor inceltmeleri ve kabul tablosu ---------------------------

SELFTEST_SRCS = {
    "src/zz/bind.dats": (
        "extern fun c_f(\n"                         # 1  PX30 sinir (mac# devam satirinda)
        "    a: int,\n"
        "    p: ptr\n"                              # 3  PX37 sinir
        "): int = \"mac#c_f\"\n"
        "extern fun g(a: int): int\n"               # 5  PX30 acik (govdesiz; sonraki bildirim yutulmaz)
        "extern fun h(q: ptr): int = \"mac#h\"\n"   # 6  PX30 sinir, PX37 sinir
        "fn own(p: ptr): int = 0\n"                 # 7  PX37 acik
    ),
    "src/zz/face.sats": (
        "fun foo_try(i: int): @(bool, int)\n"       # 1  PX21 yok (*_try ayristirici)
        "fun foo(i: int): void\n"                   # 2  PX21 acik (govdesiz; 3. satirin mac#'i bunu sinir yapmaz)
        "fun bar(j: int): void = \"mac#bar\"\n"     # 3  PX21 sinir
        "fun baz(p: ptr): void\n"                   # 4  PX37 acik
    ),
    "src/zz/div.dats": (
        "#define KK 10\n"                                                        # 1
        "#define ZZ 0\n"                                                         # 2
        "typedef StepCount = [st:int | 1 <= st; st <= 100] int(st)\n"            # 3
        "fn f_div(a: float, b: float): float = g0float_div_float(a, b)\n"        # 4  yok (sarmalayici)
        "fn my_div(a: float, b: float): float = g0float_div_float(a, b)\n"       # 5  PX24 (DIVF_RE disi ad)
        "fun loop{p:pos}(x: int, p2: int(p)): int = x / p2\n"                   # 6  yok ({p:pos})
        "fn g(x: int, y: int): int = x / y\n"                                    # 7  PX24
        "fn pw(r: int): [p:pos] int(p) = 1\n"                                    # 8
        "fn h(x: int): int = x / pw(3)\n"                                        # 9  yok (pozitif donus)
        "fn m1(x: int): int = x mod KK\n"                                        # 10 yok (#define 10)
        "fn m2(x: int): int = x mod ZZ\n"                                        # 11 PX24 (#define 0)
        "fn d1(a: float, s: float): float = let\n"                               # 12
        "    val dt = if s <= 0.0f then 0.001f else s\n"                         # 13
        "in f_div(a, dt) end\n"                                                  # 14 yok (koruma baglamasi)
        "fn d2(a: float, zoom: float): float = let\n"                            # 15
        "    val z = floor_f(zoom, 0.01f)\n"                                     # 16
        "in f_div(a, z) end\n"                                                   # 17 yok (floor_f pozitif taban)
        "fn d3(a: float, d: float): float = if d > 0.0001f then f_div(a, d) else 1.0f\n"   # 18 yok
        "fn d4(a: float, d: float): float = if d > ~1.0f then f_div(a, d) else 1.0f\n"     # 19 PX24 (negatif esik)
        "fn d5(t: float, T: float): float =\n"                                   # 20
        "    if f_lte(T, 0.001f) then\n"                                         # 21
        "        0.0f\n"                                                         # 22
        "    else\n"                                                             # 23
        "        expf(f_div(t, T))\n"                                            # 24 yok (koruma dali)
        "fn d6(a: float, x: float): float =\n"                                   # 25
        "    if x < 0.0f then 0.0f else f_div(a, x)\n"                           # 26 PX24 (x = 0 olabilir)
        "fn clamp_steps(c: int): StepCount = 1\n"                                # 27
        "fn d7(a: float, c: int): float = let\n"                                 # 28
        "    val steps = clamp_steps(c)\n"                                       # 29
        "in f_div(a, i2f(steps)) end\n"                                          # 30 yok (StepCount >= 1)
    ),
    "src/zz/misc.dats": (
        "fn p1(i: int): int = let\n"                    # 1
        "    val @(ok, k) = ix_try(i, 8)\n"             # 2  PX13 izinli (bool denetleniyor)
        "in\n"
        "    if ok then k else 0\n"                     # 4  PX38 acik (ok-kolu disi sessiz 0)
        "end\n"
        "fn p2(i: int): int = let\n"                    # 6
        "    val @(ok, k) = ix_try(i, 8)\n"             # 7  PX13 acik (bool kullanilmiyor)
        "in\n"
        "    k\n"
        "end\n"
        "fn p3(i: int): int = let\n"                    # 11
        "    val @(_, k) = ix_try(i, 8)\n"              # 12 PX13 acik (bool atildi)
        "in\n"
        "    k\n"
        "end\n"
        "fn p4(): Foo = anth_die_flat<Foo>(DieX())\n"   # 16 PX13 acik (anth_die_flat<..> taniniyor)
        "fn c1(x: Foo): int =\n"                        # 17
        "    case+ x of\n"
        "    | Foo() => 0\n"                            # 19 PX38 yok (kurucu kolu)
        "    | Bar(_) => 1\n"
        "fn c2(x: int): int =\n"                        # 21
        "    case+ x of\n"
        "    | _ => 0\n"                                # 23 PX38 (joker kol)
        "fn flag(b: bool): int = if b then 1 else 0\n"  # 24 PX38 yok (bool kodlamasi)
        "fn r1(u: ref(T)): void = ()\n"                 # 25 PX28 yok (tip konumu)
        "val g_in =\n"                                  # 26 PX28 acik: global g_in
        "    ref<T>(x)\n"                               # 27 PX28 yok (26'ya ait)
        "val g_tab =\n"                                 # 28 PX28 izinli (sabit tablo)
        "    arrayref_make_arrpsz($arrpsz{int}(1, 2))\n"
        "val g_d: D = arrayref_tabulate<ref(X)>(i2sz(4))\n"   # 30 PX28 acik: global g_d
        "fn mk(): ref(X) = ref<X>(x0)\n"                # 31 PX28 acik (insa)
    ),
}

# (yol, satir, kural, etiket) bulunmali; etiket None ise yalniz bulunmamali
SELFTEST_EXPECT = [
    ("src/zz/bind.dats", 1, "PX30", "{sinir}"), ("src/zz/bind.dats", 3, "PX37", "{sinir}"),
    ("src/zz/bind.dats", 5, "PX30", "{acik}"), ("src/zz/bind.dats", 6, "PX30", "{sinir}"),
    ("src/zz/bind.dats", 6, "PX37", "{sinir}"), ("src/zz/bind.dats", 7, "PX37", "{acik}"),
    ("src/zz/face.sats", 1, "PX21", None), ("src/zz/face.sats", 2, "PX21", "{acik}"),
    ("src/zz/face.sats", 3, "PX21", "{sinir}"), ("src/zz/face.sats", 4, "PX37", "{acik}"),
    ("src/zz/div.dats", 4, "PX24", None), ("src/zz/div.dats", 5, "PX24", "{acik}"), ("src/zz/div.dats", 6, "PX24", None),
    ("src/zz/div.dats", 7, "PX24", "{acik}"), ("src/zz/div.dats", 9, "PX24", None), ("src/zz/div.dats", 10, "PX24", None),
    ("src/zz/div.dats", 11, "PX24", "{acik}"), ("src/zz/div.dats", 14, "PX24", None), ("src/zz/div.dats", 17, "PX24", None),
    ("src/zz/div.dats", 18, "PX24", None), ("src/zz/div.dats", 19, "PX24", "{acik}"), ("src/zz/div.dats", 24, "PX24", None),
    ("src/zz/div.dats", 26, "PX24", "{acik}"), ("src/zz/div.dats", 30, "PX24", None),
    ("src/zz/misc.dats", 2, "PX13", "{izinli}"), ("src/zz/misc.dats", 4, "PX38", "{acik}"),
    ("src/zz/misc.dats", 7, "PX13", "{acik}"), ("src/zz/misc.dats", 12, "PX13", "{acik}"),
    ("src/zz/misc.dats", 16, "PX13", "{acik}"), ("src/zz/misc.dats", 19, "PX38", None),
    ("src/zz/misc.dats", 23, "PX38", "{acik}"), ("src/zz/misc.dats", 24, "PX38", None),
    ("src/zz/misc.dats", 25, "PX28", None), ("src/zz/misc.dats", 26, "PX28", "{acik}"),
    ("src/zz/misc.dats", 27, "PX28", None), ("src/zz/misc.dats", 28, "PX28", "{izinli}"),
    ("src/zz/misc.dats", 30, "PX28", "{acik}"), ("src/zz/misc.dats", 31, "PX28", "{acik}"),
]


def selftest():
    srcs = {r: Src(r, txt) for r, txt in SELFTEST_SRCS.items()}
    saved = (dict(GLOBAL_DEFINES), dict(FN_HDRS), dict(TYPEDEFS))
    index_tree(srcs)
    hits = []
    for s in srcs.values():
        hits.extend(rule_lines(s))
    got = {}
    for h in hits:
        got.setdefault((h.r, h.line, h.rule), set()).add(h.tag)
    ok = True
    for r, line, rule, tag in SELFTEST_EXPECT:
        tags = got.get((r, line, rule), set())
        good = (not tags) if tag is None else (tag in tags)
        ok &= good
        if not good:
            print("selftest HATA %s:%d %s beklenen %s, bulunan %s" % (r, line, rule, tag or "yok", ",".join(sorted(tags)) or "yok"))
    # kabul tablosu: fn: ve re: eslestirici, bayat satir sayimi; yalniz {acik} etiketlenir
    table = [("PX24", "src/zz/div.dats", "fn:g|m2", "deneme"), ("PX28", "src/zz/misc.dats", "re:durum g_in$", "deneme"),
             ("PX24", "src/zz/div.dats", "fn:yok_boyle", "bayat"), ("PX13", "src/zz/misc.dats", "fn:p1", "izinli'ye dokunmaz")]
    counts = apply_accepted(hits, srcs, table)
    good = counts == [2, 1, 0, 0]
    ok &= good
    print("selftest kabul tablosu sayimlari %s -> %s" % (counts, "ok" if good else "HATA beklenen [2, 1, 0, 0]"))
    # kural anlamli: PX39 yalniz dosyada {acik} yoksa {listede}; PX42 her zaman
    sem = [Hit("PX39", "ORTA", "{acik}", "src/zz/misc.dats", 1, "x"), Hit("PX39", "ORTA", "{acik}", "src/zz/temiz.dats", 1, "x"),
           Hit("PX42", "YUKSEK", "{acik}", "scripts/x.py", 1, "x")]
    apply_semantic(hits + sem)
    good = [h.tag for h in sem] == ["{acik}", "{listede}", "{listede}"]
    ok &= good
    print("selftest PX39/PX42 kural anlami -> %s" % ("ok" if good else "HATA %s" % [h.tag for h in sem]))
    GLOBAL_DEFINES.clear(); GLOBAL_DEFINES.update(saved[0])
    FN_HDRS.clear(); FN_HDRS.update(saved[1])
    TYPEDEFS.clear(); TYPEDEFS.update(saved[2])
    print("check_paranoid selftest: %d beklenti, %s" % (len(SELFTEST_EXPECT), "GECTI" if ok else "BASARISIZ"))
    return 0 if ok else 1


# --- surucu ---------------------------------------------------------------------------------------

def load_tree():
    out = {}
    for top in ("src", "tests"):
        base = os.path.join(ROOT, top)
        for d, _, fs in os.walk(base):
            rd = os.path.relpath(d, ROOT)
            if re.match(r"^tests/\w*fixtures(/|$)", rd):
                continue   # kural betiklerinin kasitli ihlal tasiyan girdileri
            for f in sorted(fs):
                p = os.path.join(d, f)
                if f.endswith(ATS_EXT + C_EXT) and os.path.isfile(p):
                    with open(p, encoding="utf-8", errors="replace") as fh:
                        out[os.path.relpath(p, ROOT)] = Src(os.path.relpath(p, ROOT), fh.read())
    return out


def main(argv):
    global ROOT
    if "--selftest" in argv:
        return selftest()
    if "--explain" in argv:
        k = argv[argv.index("--explain") + 1].upper()
        if k not in EXPLAIN:
            print("bilinmeyen kural %s; kurallar: %s" % (k, " ".join(sorted(EXPLAIN))))
            return 0
        sev, txt = EXPLAIN[k]
        print("%s [%s] %s" % (k, sev, txt))
        return 0
    fake_root = "--root" in argv
    if fake_root:
        ROOT = os.path.abspath(argv[argv.index("--root") + 1])
    min_sev = "DUSUK" if "--all" in argv else "ORTA"
    if "--min" in argv:
        min_sev = argv[argv.index("--min") + 1].upper()
        if min_sev not in SEV_ORDER:
            print("--min YUKSEK|ORTA|DUSUK")
            return 2
    ozet = "--ozet" in argv
    tek = "--tek-satir" in argv

    srcs = load_tree()
    index_tree(srcs)
    warn = []
    hits = []
    per_file = Counter()
    for r, s in sorted(srcs.items()):
        if r.startswith("src/"):
            hs = rule_lines(s)
            per_file[r] = len(hs)
            hits.extend(hs)
    hits.extend(rule_tests(srcs))
    if not fake_root:
        hits.extend(rule_gates(warn))
    if os.path.isdir(os.path.join(ROOT, ".git")):
        hits.extend(rule_growth(per_file))
        hits.extend(rule_gate_changes())
    kabul_counts = apply_accepted(hits, srcs, ACCEPTED)
    sem_counts = apply_semantic(hits)
    stale = [(i, e) for i, e in enumerate(ACCEPTED) if kabul_counts[i] == 0]
    stale_lines = ["HATA kabul tablosu bayat satir %d: %s %s %s (hicbir {acik} bulguyla eslesmiyor; satiri silin)"
                   % (i, e[0], e[1] if isinstance(e[1], str) else ",".join(e[1]), e[2]) for i, e in stale]
    if "--kabul-ozet" in argv:
        for i, e in enumerate(ACCEPTED):
            print("kabul %2d %-5s %4d  %s  %s  -- %s" % (i, e[0], kabul_counts[i],
                  e[1] if isinstance(e[1], str) else ",".join(e[1]), e[2], e[3]))
        for rule in sorted(SEMANTIC_ACCEPT):
            print("kabul %-2s %-5s %4d  (kural anlami)  -- %s" % ("-", rule, sem_counts[rule], SEMANTIC_ACCEPT[rule]))
        for x in stale_lines:
            print(x)
        print("kabul tablosu: %d satir, %d bulgu, %d bayat satir; kural anlamli: %d bulgu"
              % (len(ACCEPTED), sum(kabul_counts), len(stale), sum(sem_counts.values())))
        return 1 if stale else 0

    shown = [h for h in hits if SEV_ORDER[h.sev] >= SEV_ORDER[min_sev]]
    if "--all" not in argv:
        shown = [h for h in shown if h.tag != "{ipucu}"]

    sev_c = Counter(h.sev for h in hits)
    tag_c = Counter(h.tag for h in hits)
    summary = "check_paranoid: %d bulgu (YUKSEK %d, ORTA %d, DUSUK %d; %s) [engelleyici degil]" % (
        len(hits), sev_c["YUKSEK"], sev_c["ORTA"], sev_c["DUSUK"],
        " ".join("%s=%d" % (t, tag_c[t]) for t in TAGS if tag_c[t]))
    if stale:
        summary += " HATA bayat kabul satiri=%d" % len(stale)
    if tek:
        print(summary)
    elif ozet:
        rc = Counter(h.rule for h in hits)
        for rule in sorted(rc):
            hs = [h for h in hits if h.rule == rule]
            sv = Counter(h.sev for h in hs)
            tg = Counter(h.tag for h in hs)
            fc = Counter(h.r for h in hs)
            print("ozet %-5s %4d  [%s] [%s]  %s" % (
                rule, rc[rule], " ".join("%s=%d" % (k, sv[k]) for k in ("YUKSEK", "ORTA", "DUSUK") if sv[k]),
                " ".join("%s=%d" % kv for kv in tg.most_common()), ", ".join("%s=%d" % kv for kv in fc.most_common(3))))
        print("en cok bulgu: " + ", ".join("%s=%d" % kv for kv in Counter(h.r for h in hits).most_common(8)))
        for w in warn:
            print("not: " + w)
        for x in stale_lines:
            print(x)
        print(summary)
    else:
        for h in sorted(shown, key=lambda h: (-SEV_ORDER[h.sev], h.rule, h.r, h.line)):
            print(h.text() + (fn_label(srcs, h) if "--fn" in argv else ""))
        for w in warn:
            print("not: " + w)
        for x in stale_lines:
            print(x)
        print(summary + " (gosterilen %d, esik %s)" % (len(shown), min_sev))

    if os.environ.get("MINEPAINT_PARANOID_STRICT") == "1":
        bad = [h for h in shown if h.tag == "{acik}" or h.rule in ("PX39", "PX42")]
        if bad or stale:
            print("MINEPAINT_PARANOID_STRICT=1: %d engelleyici bulgu, %d bayat kabul satiri" % (len(bad), len(stale)))
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
