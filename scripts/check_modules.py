#!/usr/bin/env python3
"""modul siniri kapisi (G24, G21): bir module yalniz acik .sats yuzunden erisilir.

Modul = src/ altindaki bir dizin (app, brushes, canvas, draw_engine, gl, sys, ui, window, win, ...).
src/main.dats kok kabuktur ve her seyi ice alabilir. Bir modulun acik yuzu dogrudan kendi
dizinindeki .sats dosyalaridir. Kabuk modulleri (SHELL_MODULES: src/main.dats, src/app, src/window) dis
dunya yuzlerini ve etki kokunu ice alabilen tek yerlerdir (G21).

Kurallar:
  M001 bir dosya baska modulun .dats dosyasini `staload`/`#include` edemez; baska modulun .hats
       dosyasini yalniz PUBLIC_HATS listesindeyse ice alabilir.
  M002 bir dosya baska modulun .sats dosyasinda bildirilen fonksiyonu `implement` edemez
       (ad kendi modulunun bir .sats'inda da bildirilmisse sayilmaz).
  M003 bir .dats/.hats, baska modulde gerceklenen NAME icin `extern fun NAME` bildiremez
       (`= "mac#..."` C baglamasi tasiyan bildirimler sayilmaz).
  M004 test alani: tests/ altindaki her test sinadigi modulu bildirir ve yalniz O modulun ozel dosyalarini
       (.dats, PUBLIC_HATS disindaki .hats, `private/`, `*_internal.*`) ice alabilir; diger modullerden yalniz
       acik .sats ve PUBLIC_HATS. Modul bildirimi: ilk 10 satirda `// modul: <ad>` (ad = src/<ad>/ dizini) ya
       da dosya tests/<ad>/ altindadir ve <ad> bir src modulu ise dizin adi (ya da TEST_AREAS: alan -> modul). Bildirimsiz test, var olmayan
       modul adi ve baska modulun ozel dosyasi hatadir. tests/*fixtures/ dizinleri (check_ast.py / check_rules.py
       kural girdileri; kasitli ihlal tasir, ornegin tests/ast_fixtures, tests/rule_fixtures) taranmaz.
  M005 ham dis dunya yuzleri (RAW_FACES: dosya sistemi/ortam, X11 sunucusu, XEvent alanlari, XI2 ham verisi,
       saat) yalniz yuzun sahip modulu ve kabuk modulleri tarafindan ice alinir. Bugun baska modullerde
       kalan ice almalar RAW_FACE_IMPORTERS tablosundadir ve tablo YALNIZ KUCULUR: tabloda olmayan yeni
       (dosya, yuz) cifti hatadir; tabloda olup artik ice almayan satir da hatadir (tablo dusurulmeli).
       `--freeze` tabloyu bugunku ice almalardan yeniden yazar (yalniz kucultmek icin kullanin; buyuyen
       tablo inceleme ister, check_paranoid.py PX42 bu dosyadaki degisikligi listeler).
       gfx/gfx.sats listede DEGILDIR: cizim ara katmaninin yuzudur (her cagri `!GFX_IO` kaniti ister ve kanit yalniz
       window.dats gfx_start'ta dogar), dis dunyadan deger okumaz; canvas/ui/window onun mesru kullanicilaridir.
       sys/log_io.sats de yalniz cikti etkisidir (`!LOG_IO`), listede degildir.
       Arka uc dizinleri (BACKEND_DIR_RE: src/gfx_*, src/surf_* `gfx`, src/win_* `win` moduludur) KAPALIDIR: icindeki
       hicbir dosya gfx modulu disindan (kabuk dahil) ice alinamaz, tablosu yoktur. Boylece motor, arayuz ve pencere
       hicbir grafik API'sinin adini goremez; arka uc derleme zamaninda degisir (MINEPAINT_BACKEND, MINEPAINT_WINDOW).
  M006 etki koku (sys/effect_root.sats: env_open/env_close surec boyu LOG/CLOCK/FS kanitlarini basar) yalniz
       kabuk modullerinden (ve kendi gerceklemesi sys/effect_root.dats'tan) ice alinir. "Tek acilis"
       (G21/ATS023 karsiligi): src icinde `env_open(` cagrisi tam bir kez; `display_open(` ve `gfx_win_open(`
       (X_IO / GFX_IO kanitini doguran yerler) yalniz src/window/window.dats icinde.
       tests/ M005/M006 disindadir (testler kanit ve yuz ice alabilir; M004 yalniz ozel dosyayi sinirlar).
  M007 saf cekirdek (Bolum 0 madde 4, G21/G22): PURE_MODULES (src/draw_engine, src/brushes, src/effect) altindaki
       dosyalar kabuk/etki modullerinin (SHELL_FACE_MODULES: gfx, win, window, canvas, ui, app) HICBIR dosyasini ve
       etki yuzlerini (EFFECT_FACES: sys/fs_io, sys/clock_io, sys/log_io, sys/effect_root, gfx/gfx, gfx_gl/gl_io, x11/x_io)
       `staload`/`#include` edemez ve kodda (yorum/dize disinda) hicbir `*_IO` etki kaniti adi gecemez. Motor
       ihtiyacini veri olarak dondurur (firca: draw_engine/brush_view.sats adim arayuzu; dab'i canvas/dab_driver.dats
       cizer); ret/log gerekiyorsa ret veri olarak kabuga doner ve kabuk loglar. Istisna tablosu yoktur.
       `--selftest` gecici bir agacta dedektorun ates ettigini ve yorumda/kabukta ates etmedigini sinar.
  M008 saf cekirdek / kabuk ayrimi, kabuk modulu icinde (SPLIT_MODULES: src/canvas, src/ui, src/window, src/win*,
       src/app, src/gfx*; gfx/window/win/app'te saf dosyalar `*_pure.*`, kabuk fonksiyonu imzasi HERHANGI bir `*_IO` tutan
       fonksiyondur: X_IO, CLOCK_IO, LOG_IO, FS_IO, GFX_IO, GL_IO):
       (a) saf dosyalar (canvas: adi `*_pure.sats|dats|hats`; ui: SPLIT_SHELL_FILES disindaki her dosya, yani
           render.dats ve ui.sats disi) etki yuzu (EFFECT_FACES), baska kabuk modulunun dosyasi ve kendi
           modulunun saf olmayan dosyasini ice alamaz (izinli yuzler: SPLIT_PURE_FACES), kodda `*_IO` adi gecemez ve
           `.sats` bildirimi `*_IO` tasiyan bir islevi `implement` edemez;
       (b) saf olmayan .dats/.hats icinde imzasi `!GFX_IO` tutan her fonksiyon (yerel `fn/fun` basligi ya da `.sats`
           bildirimi `*_IO` tasiyan `implement`) INCE KABUKTUR: govdesinde aritmetik islec (`+ - * / %`, `mod`,
           sabit olmayan tekli `~`) ve matematik yardimcisi (`f_*`, `i2f`, `g0float_*`, `g0int2float*`, `sqrtf`,
           `sinf`, `max`, ...) yasaktir; yalniz cagri, siralama ve karsilastirma. Dar, yazili izin: fonksiyonun KENDI
           ozyinelemeli cagrisinin argumaninda `ad + 1` / `ad - 1` (G11 metrik adimi: sayac ilerletmek hesap degil
           siralamadir). Statik kisimlar (`{...}`, `.<...>.`, `[...]`) ve sayi sabitleri taranmaz. Hesap ve karar
           saf dosyalara tasinir (canvas: view_pure, tile_pure, dab_pure, stroke_pure). Istisna tablosu yoktur.

Kip: RULE_MODE (hepsi engelleyici); rapor kipindeki kural `[rapor]` onekiyle yazilir, `--strict` hepsini engelleyici yapar.
`--ozet` kural basina sayi, moduller arasi ice alinan .hats/.dats dosyalarini ve M005 tablosunu listeler.
`--root DIR` baska bir agaci (DIR/src, DIR/tests) tarar (kural testleri icin).
"""
import os
import re
import sys
from collections import Counter, defaultdict

sys.dont_write_bytecode = True   # scripts/__pycache__ birakma
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from check_rules import mask_source  # noqa: E402

SELF = os.path.abspath(__file__)
ROOT = os.path.abspath(os.path.join(os.path.dirname(SELF), ".."))
# verify.sh / CMake -IATS ile ayni. Arka ucun durum yuzu (gfx_state.sats) iki dizinde de vardir; gfx/ dosyalarindan
# ilk bulunan (GL) cozulur, arka uc dosyalarindan kendi dizinindeki (goreli yol once denenir).
INCLUDE_DIRS = ("src", "src/draw_engine", "src/gfx_gl", "src/gfx_cpu", "src/win_x11", "src/win_wl", "src/surf_gl_x11",
                "src/surf_cpu_x11", "src/surf_cpu_wl", "src/surf_gl_wl", "src/gfx_dx", "src/win_win32", "src/surf_dx_win32",
                "src/surf_cpu_win32")
# M005: kapali arka uc dizinleri. gfx_* ve surf_* gfx, win_* win, os_* sys modulunun parcasidir; surf_<cizim>_<pencere>
# ayrica kendi pencere arka ucunun dizinini gorur (WIN_DIR_OF).
BACKEND_DIR_RE = re.compile(r"^src/(gfx|surf|win|os)_\w+/")
BACKEND_MODULE = {"gfx": "gfx", "surf": "gfx", "win": "win", "os": "sys"}
WIN_DIR_OF = re.compile(r"^src/surf_[a-z]+_([a-z0-9]+)/")
ROOT_SHELL = ("src/main.dats",)
SHELL_MODULES = ("app", "window")           # kok kabuk (src/main.dats) ayrica ROOT_SHELL'de
TEST_SKIP_DIRS = ("tests/ast_fixtures",)
# M004: modul adi olmayan test alani dizini -> sinadigi modul (dosya basligi yoksa kullanilir).
TEST_AREAS = {
    "alloc": "sys",     # bellek testleri (ASan + LeakSanitizer; ATS libc ayiricisi)
}

# Moduller arasi ice alinabilen .hats dosyalari (tip/makro on ekleri). Liste yalniz kuculur.
PUBLIC_HATS = (
    "src/sys/airlock.hats",              # hava kilidi (airlock_int, airlock_cstr_len)
    "src/sys/arena.hats",                # Ix(n), ix_try / nat_try
    "src/draw_engine/minepaint_types.hats",
    "src/sys/bounded_int.hats",          # tasmasi tipte kanitli + - * ~ / mod (draw_engine, brushes, canvas, ui; T003)
    "src/sys/bounded_uint.hats",         # tasmasi tipte kanitli isaretsiz + * succ ve tek bit (sys, win_x11; T003u)
    "src/sys/narrow.hats",               # daraltan donusumlerin sahibi: int2float_exact / _round (canvas, ui, window; T007)
)

# M005: ham dis dunya yuzu -> sahip modul. Yuz yalniz sahip modulden ve kabuktan ice alinir.
RAW_FACES = {
    "src/sys/fs_io.sats": "sys",         # fopen/fgets/rename/mkdir/getenv (FS_IO)
    "src/sys/stdio.sats": "sys",         # fputs/fgets/fflush/fclose (FS_IO); arka uclarin ortak yarisi
    "src/sys/clock_io.sats": "sys",      # saat okuma, uyuma (CLOCK_IO)
    "src/win_x11/x_io.sats": "win",          # X sunucusu cagrilari (X_IO)
    "src/win_x11/event.sats": "win",         # XEvent C yapisinin ham alan okuyuculari (dis veri)
    "src/win_x11/raw_box.sats": "win",       # XI2 ham cerez verisi yetkisi (RAW_LIVE)
}

# M006: etki koku ve onu gerceklemesine izinli tek dosya.
EFFECT_ROOT_FACE = "src/sys/effect_root.sats"
EFFECT_ROOT_OWNER = "src/sys/effect_root.dats"
SINGLE_OPEN = "env_open"                                   # src icinde tam bir cagri
OPENERS_ONLY_IN = {"win_link_open": "src/window/window.dats", "gfx_win_open": "src/window/window.dats"}

# M007: saf cekirdek modulleri, ice alamayacaklari moduller ve etki yuzleri, yasak kanit adi kalibi.
PURE_MODULES = ("draw_engine", "brushes", "effect")
SHELL_FACE_MODULES = ("gfx", "win", "window", "canvas", "ui", "app")
# E01 (scripts/check_ast.py, etki annotasyonu; politika src/sys/EFFECTS.md): src/ altindaki her ATS dosyasi effect_class ile
# siniflanir (None yok). PURE_MODULES altindaki her dosya ve asagidaki saf src/sys dosyalari saftir. Buralardaki her fun/fn/fnx bildirimi ve tanimi (extern, sablon, yerel dahil; prfun/
# prfn haric) EFFECT_ALLOWED'den acik bir etki annotasyonu tasir; tip denetleyicisi cagri uyumunu denetler.
PURE_SYS_FILES = ("src/sys/ascii_ci.sats", "src/sys/ascii_ci.dats", "src/sys/airlock.sats", "src/sys/airlock.hats", "src/sys/arena.hats", "src/sys/bounded_int.sats",
                  "src/sys/bounded_int.hats", "src/sys/bounded_uint.sats", "src/sys/bounded_uint.hats",
                  "src/sys/narrow.sats", "src/sys/narrow.hats", "src/sys/buf.sats", "src/sys/fmath.sats", "src/sys/fmath.dats",
                  "src/sys/libc.sats", "src/sys/nzfloat.sats",
                  "src/sys/nzfloat.dats", "src/sys/ret.sats", "src/sys/ret.dats", "src/sys/screen_px.sats", "src/sys/text_io.sats", "src/sys/text_io.dats",
                  "src/sys/units.sats")
EFFECT_ALLOWED = ("<>", "<!wrt>")
# Kabuk dosyalari (canvas'in `*_pure` / saf veri yuzu disindakiler, ui/render.dats + ui/ui.sats, cizim ara katmani
# gfx/ ve arka uclari) EFFECT_ALLOWED'e ek olarak G/C kumesini tasiyabilir: `!GFX_IO` tutan fonksiyonlar.
# `ntm` ve annotasyonsuz fonksiyon (tum etkiler) kabukta da yoktur; tek istisna NTM_CHAIN'dir (asagida).
EFFECT_IO = "<!exn,!ref,!wrt>"
EFFECT_ALLOWED_SHELL = EFFECT_ALLOWED + (EFFECT_IO,)
# NTM_CHAIN: ATS `ntm` etkisini her cagirana tasir (cagiranin kumesi `ntm` icermiyorsa tip hatasi; `$effmask*` yasak). Tek
# sonlanmayan fonksiyon check_rules.NONTERM_ALLOWED'daki `app_drive`'dir; asagidaki girdiler tam olarak onun cagri zinciridir
# (app_drive -> run_app -> window_create_and_run -> ui_init -> main; `main` bir `implement main`'dir, fun/fn basligi yok).
# E01 bu `dosya:fonksiyon` girdileri icin ayrica tam olarak EFFECT_NTM kumesini kabul eder; baska her yerde `ntm` ihlaldir.
EFFECT_NTM = "<!ntm,!exn,!ref,!wrt>"
NTM_CHAIN = ("src/window/events.dats:app_drive", "src/window/events.dats:run_app",
             "src/window/window.sats:window_create_and_run", "src/app/app.sats:ui_init",
             "src/app/ui.dats:run_window")
# Canvas'in saf dosyalari: `*_pure.*` + PURE_DATA_FACES + tutamac yuzu; ui'de cizim kabugu yalniz asagidakilerdir.
CANVAS_PURE_EXTRA = ("src/canvas/canvas_id.sats",)
# window/input.{sats,dats}: yalniz `:<>`/`:<!wrt>` (kanitsiz girdi durumu yuzu) -> saf sinif; `*_pure.*` window/win/app'te de saf.
OUTER_PURE_FACES = ("src/window/input.sats", "src/window/input.dats", "src/win/image_box.sats")
SHELL_EFFECT_FILES = ("src/ui/render.dats", "src/ui/ui.sats")
# gfx: `*_pure.*` ve komut kayitlari saftir; kalan her sey kabuk (yuz bildirimleri G/C kumesini tasir).
GFX_PURE_EXTRA = ("src/gfx/draw_cmd.sats",)
# ui/scene.{sats,dats} siradan saf ui dosyalaridir (izinli {:<>, :<!wrt>}): sahne kabugun cektigi bir imlectir
# (scene_next); cizim cagrisi yalniz render.dats'in cekme dongusundedir (src/sys/EFFECTS.md).


def effect_class(r):
    """r: depo koduna gore yol (src/...). E01 sinifi: 'pure' | 'shell' | None (zorunlu degil)."""
    if r in PURE_SYS_FILES or any(r.startswith("src/%s/" % m) for m in PURE_MODULES):
        return "pure"
    if r in SHELL_EFFECT_FILES:
        return "shell"
    if r.startswith("src/ui/"):
        return "pure"
    if PURE_FILE_RE.search(r) and (module_of(r) in OUTER_SHELL_MODULES or BACKEND_DIR_RE.match(r)) or r in GFX_PURE_EXTRA:
        return "pure"
    if r in OUTER_PURE_FACES:
        return "pure"
    if r.startswith("src/canvas/"):
        if PURE_FILE_RE.search(r) or r in PURE_DATA_FACES or r in CANVAS_PURE_EXTRA:
            return "pure"
        return "shell"
    if r.startswith("src/") and r.endswith((".sats", ".dats", ".hats")):
        return "shell"      # kalan gfx/window/win/app/main/sys: kabuk
    return None


def effect_annotated(r):
    """E01 bu dosyada zorunlu mu?"""
    return effect_class(r) is not None


def effect_allowed(r, name=None):
    base = EFFECT_ALLOWED_SHELL if effect_class(r) == "shell" else EFFECT_ALLOWED
    if name is not None and "%s:%s" % (r, name) in NTM_CHAIN:
        return base + (EFFECT_NTM,)
    return base


EFFECT_FACES = ("src/sys/fs_io.sats", "src/sys/stdio.sats", "src/sys/clock_io.sats", "src/sys/log_io.sats", "src/sys/effect_root.sats",
                "src/gfx/gfx.sats", "src/gfx/gfx_win.sats", "src/gfx_gl/gl_io.sats", "src/surf_gl_x11/glx.sats", "src/win/win.sats",
                "src/win_x11/x_io.sats")
EFFECT_PROOF_RE = re.compile(r"\b[A-Z][A-Z0-9]*_IO\b")

# M008: saf/kabuk ayrimi zorlanan kabuk modulleri, saf dosya adi kalibi, saf dosyalarin ice alabilecegi saf veri
# yuzleri (etki kaniti ve GL tasimayan tip/tutamac yuzleri), kabuk etkisi ve yasak simgeler.
SPLIT_MODULES = ("canvas", "ui", "window", "win", "app", "gfx")
PURE_FILE_RE = re.compile(r"_pure\.(?:sats|dats|hats)$")
PURE_DATA_FACES = ("src/canvas/layer_box.sats", "src/canvas/surface_target.sats")
# En dis kabuk (gfx/window/win/app): saf dosyalar `*_pure.*`; kabuk dosyalarinda imzasi HERHANGI bir `*_IO` kaniti tutan
# fonksiyon (X_IO, CLOCK_IO, LOG_IO, FS_IO, GFX_IO) ince kabuktur (canvas/ui'de yalniz GFX_IO vardir, kural ayni).
OUTER_SHELL_MODULES = ("window", "win", "app", "gfx")
# ui: `_pure` adi yerine ters liste; dosyalarin tamami saftir, kabuk yalniz burada listelenenlerdir (tek cizim
# dongusu ve cizim girislerini bildiren acik yuz). Liste yalniz kuculur.
SPLIT_SHELL_FILES = {"ui": ("src/ui/render.dats", "src/ui/ui.sats")}
# Saf dosyanin modul basina ice alabilecegi kabuk yuzleri. ui: kendi acik yuzu (UiState; cizim girisleri bildirimdir,
# saf dosya kaniti adlandiramadigi icin cagiramaz) ve canvas'in kanitsiz durum yuzu (cv_set_brush_* vb.).
SPLIT_PURE_FACES = {"canvas": PURE_DATA_FACES, "ui": ("src/ui/ui.sats", "src/canvas/canvas.sats", "src/gfx/draw_cmd.sats"),
                    # gfx saf dosyalari: tuvalin saf geometri yuzleri (cizim komutunun tipleri) ve komut kayitlari
                    "gfx": ("src/gfx/draw_cmd.sats", "src/canvas/layer_box.sats", "src/canvas/dab_pure.sats",
                            "src/canvas/tile_pure.sats", "src/canvas/history_pure.sats", "src/canvas/view_pure.sats",
                            "src/canvas/surface_target.sats", "src/win/image_box.sats",
                            # CPU arka ucunun piksel ve durum tipleri
                            "src/gfx_cpu/px.sats", "src/gfx_cpu/gfx_state.sats",
                            # surf_*_wl: ekran tamponu yerlerinin saf tipleri; ekran karti duzenleri ve protokol sabitleri
                            "src/win_wl/wl_pure.sats", "src/win_wl/wire_pure.sats", "src/win_wl/gpu_pure.sats",
                            "src/win_wl/proto_pure.sats"),
                    # window/win saf dosyalari: arayuz ve canvas'in kanitsiz yuzleri, girdi durumu yuzu (window/input.sats:
                    # kanitsiz, saf). Ham X yuzleri (x11/event, x11/raw_box, x11/x_io) ve etki yuzleri izinli DEGILDIR.
                    "window": ("src/ui/ui.sats", "src/canvas/canvas.sats", "src/window/input.sats",
                               "src/win/win_event_pure.sats"),
                    "win": ("src/window/input.sats", "src/win/image_box.sats"), "app": ()}
SHELL_PROOF_RE = EFFECT_PROOF_RE   # canvas/ui'de tek etki kaniti GFX_IO'dur; window/win/app'te her `*_IO`
SHELL_MATH_RE = re.compile(
    r"\b(f_[a-z]\w*|i2f|i2d|g0float_\w+|g1float_\w+|g0int_\w+|g1int_\w+|g0int2float\w*|g1int2float\w*|g0float2\w+|"
    r"g0int2int\w*|sqrtf|sinf|cosf|tanf|powf|floorf|ceilf|hypotf|expf|logf|fabsf|max|min|imax|imin|abs|succ|pred)\s*\(")
TOPLEVEL_RE = re.compile(r"^(?:fn|fun|fnx|implement|and|val|var|typedef|vtypedef|viewtypedef|datatype|datavtype|"
                         r"dataview|staload|dynload|#|assume|extern|prfn|prfun|prval|praxi|local|absvtype|absview|"
                         r"abstype|abst@ype|stadef|sortdef|macdef|exception|overload)\b|^#")
DEF_RE = re.compile(r"^(fn|fun|fnx|implement|and)\s+(?:\{[^}]*\}\s*)*(\w+)")

# --- M005 tablosu (--freeze uretir; yalniz kuculur) ---
RAW_FACE_IMPORTERS = {
    "src/win_wl/sock.dats": ("src/sys/fs_io.sats",),
}
# --- M005 tablosu sonu ---

RULE_MODE = {"M001": "block", "M002": "block", "M003": "block", "M004": "block", "M005": "block", "M006": "block",
             "M007": "block", "M008": "block",
             # M009 (kabuk fonksiyonu yalniz yorumlar) ve M008s (src/sys kabuk dosyalarinda M008 hesap yasagi): engelleyici
             "M008s": "block", "M009": "block"}
STRICT = False

IMPORT_RE = re.compile(r'^[ \t]*(?:staload|dynload|#include)\b[^"\n]*"([^"]+)"', re.M)
IMPL_RE = re.compile(r"\bimplement\s*(?:\{[^}]*\}\s*)*(\w+)")
SATS_FUN_RE = re.compile(r"^[ \t]*(?:fun|fn|fnx|prfun|prfn|praxi|castfn)\s+(?:\{[^}]*\}\s*)*(\w+)", re.M)
EXTERN_RE = re.compile(r"\bextern\s+(?:fun|fn|fnx)\s+(?:\{[^}]*\}\s*)*(\w+)")
TEST_MODULE_RE = re.compile(r"^//\s*modul:\s*(\S+)\s*$")


def rel(p):
    return os.path.relpath(p, ROOT)


def module_of(r):
    parts = r.split("/")
    if len(parts) >= 3 and parts[0] == "src":
        m = BACKEND_DIR_RE.match(r)   # arka uclar ara katmanin gerceklemesidir
        return parts[1] if m is None else BACKEND_MODULE[m.group(1)]
    return ""   # kok (src/main.dats)


def backend_visible(r, tgt):
    """r, kapali arka uc dizinindeki tgt'yi ice alabilir mi? Ayni modul; pencere dizini yalniz kendi surf_* dizinlerinden;
    isletim sistemi dizini yalniz kendi icinden (src/sys yuzu de goremez)."""
    if tgt.startswith("src/os_"):
        return os.path.dirname(r) == os.path.dirname(tgt)
    if module_of(r) == module_of(tgt):
        return not (tgt.startswith("src/surf_") and r.startswith("src/gfx_"))   # cizim arka ucu pencere tanimaz
    m = WIN_DIR_OF.match(r)
    return m is not None and tgt.startswith("src/win_%s/" % m.group(1))


def is_shell(r):
    return r in ROOT_SHELL or module_of(r) in SHELL_MODULES


def is_private(tgt):
    """Baska modulden ice alinamayan dosya: .dats, PUBLIC_HATS disi .hats, private/ ya da *_internal.*."""
    if "/private/" in tgt or "_internal." in tgt:
        return True
    if tgt.endswith(".dats"):
        return True
    return tgt.endswith(".hats") and tgt not in PUBLIC_HATS


def include_dirs(from_rel):
    """Derlemenin -IATS yollari: arka uc dizinindeki dosya yalniz kendi birlesiminin dizinlerini gorur (ayni adli
    win_state.sats / gfx_state.sats / surf_state.sats dosyalari baska birlesimindir)."""
    m = re.match(r"^src/(?:surf_([a-z]+)_([a-z0-9]+)|win_([a-z0-9]+)|gfx_([a-z]+))/", from_rel)
    if not m:
        return INCLUDE_DIRS
    draw, win = m.group(1) or m.group(4), m.group(2) or m.group(3)

    def seen(d):
        b = re.match(r"^src/(?:surf_([a-z]+)_([a-z0-9]+)|win_([a-z0-9]+)|gfx_([a-z]+))$", d)
        if not b:
            return True
        return all(x is None or y is None or x == y for x, y in ((b.group(1) or b.group(4), draw), (b.group(2) or b.group(3), win)))
    return [d for d in INCLUDE_DIRS if seen(d)]


def resolve(from_rel, target):
    cands = [os.path.join(os.path.dirname(from_rel), target)] + [os.path.join(d, target) for d in include_dirs(from_rel)]
    for c in cands:
        c = os.path.normpath(c)
        if os.path.isfile(os.path.join(ROOT, c)):
            return c
    return None


def load(top):
    out = {}
    base = os.path.join(ROOT, top)
    for d, _, fs in os.walk(base):
        if any(rel(d) == s or rel(d).startswith(s + "/") for s in TEST_SKIP_DIRS) or re.match(r"^tests/\w*fixtures(/|$)", rel(d)):
            continue
        for f in sorted(fs):
            p = os.path.join(d, f)
            if f.endswith((".dats", ".sats", ".hats")) and os.path.isfile(p):
                with open(p, encoding="utf-8", errors="replace") as fh:
                    text = fh.read()
                code, bare, _ = mask_source(text, True)
                out[rel(p)] = (text.split("\n"), code, bare)
    return out


def imports(r, code):
    """(satir, cozulmus_hedef) dizisi; cozulemeyen ya da src disi hedefler atlanir."""
    for m in IMPORT_RE.finditer(code):
        tgt = resolve(r, m.group(1))
        if tgt is None or not tgt.startswith("src/"):
            continue
        yield code.count("\n", 0, m.start()) + 1, tgt


def src_modules():
    base = os.path.join(ROOT, "src")
    return {d for d in os.listdir(base) if os.path.isdir(os.path.join(base, d))} if os.path.isdir(base) else set()


def test_module(r, raw, mods):
    """(modul, hata_metni): bildirilen modul ya da tests/<alan>/ dizin adi."""
    for l in raw[:10]:
        m = TEST_MODULE_RE.match(l.strip())
        if m:
            name = m.group(1)
            if name not in mods:
                return None, "`// modul: %s` var olmayan modul (src/%s/ yok)" % (name, name)
            return name, None
    parts = r.split("/")
    if len(parts) >= 3 and parts[1] in mods:
        return parts[1], None
    if len(parts) >= 3 and TEST_AREAS.get(parts[1]) in mods:
        return TEST_AREAS[parts[1]], None
    return None, "test sinadigi modulu bildirmiyor (`// modul: <ad>` basligi ya da tests/<modul>/ dizini)"


def is_split_pure(r):
    mod = module_of(r)
    if mod in SPLIT_SHELL_FILES:
        return r not in SPLIT_SHELL_FILES[mod]
    return mod in SPLIT_MODULES and PURE_FILE_RE.search(r) is not None


def blank(text, a, b):
    return text[:a] + "".join(c if c == "\n" else " " for c in text[a:b]) + text[b:]


STATIC_BRACE_RE = re.compile(r"\{\s*\w+(?:\s*,\s*\w+)*\s*:")


def blank_balanced(text, opener, closer, skip_prev=None, only=None):
    """`opener ... closer` (ic ice) bolgelerini bosluga cevirir; skip_prev onundeki karakterse dokunmaz (`@{` kayit);
    only verilirse yalniz o kalipla baslayan bolgeler (statik niceleyici `{i:nat | ...}`; `= { val ... }` govdesi degil)."""
    out = text
    i = 0
    while True:
        a = out.find(opener, i)
        if a < 0:
            return out
        if (skip_prev and a > 0 and out[a - 1] in skip_prev) or (only and not only.match(out, a)):
            i = a + len(opener)
            continue
        depth, j = 0, a
        while j < len(out):
            if out.startswith(opener, j):
                depth += 1
                j += len(opener)
                continue
            if out.startswith(closer, j):
                depth -= 1
                j += len(closer)
                if depth == 0:
                    break
                continue
            j += 1
        out = blank(out, a, j)
        i = j


def header_end(text):
    """Basligi bitiren ilk `=` (parantez/kume/koseli/metrik derinligi 0; `==`, `=>`, `<=`, `>=`, `!=`, `:=` degil)."""
    depth = 0
    i = 0
    while i < len(text):
        c = text[i]
        if text.startswith(".<", i):
            depth += 1
            i += 2
            continue
        if text.startswith(">.", i):
            depth -= 1
            i += 2
            continue
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        elif c == "=" and depth == 0:
            prev = text[i - 1] if i > 0 else ""
            nxt = text[i + 1] if i + 1 < len(text) else ""
            if prev not in "=<>!:" and nxt not in "=>":
                return i
        i += 1
    return -1


def gl_declared(srcs):
    """`.sats` bildirimi bir etki kaniti (SHELL_PROOF_RE: GL_IO ve diger `*_IO`) tasiyan fonksiyon adlari
    (implement edilenin imzasi orada)."""
    names = set()
    for r, (_, _, bare) in srcs.items():
        if not r.endswith(".sats"):
            continue
        starts = [m for m in SATS_FUN_RE.finditer(bare)]
        for k, m in enumerate(starts):
            end = starts[k + 1].start() if k + 1 < len(starts) else len(bare)
            if SHELL_PROOF_RE.search(bare[m.start():end]):
                names.add(m.group(1))
    return names


def shell_defs(bare):
    """(ad, tur, baslangic, govde_baslangici, bitis) sutun-0 fn/fun/implement tanimlari."""
    lines = bare.split("\n")
    offs = []
    pos = 0
    for l in lines:
        offs.append(pos)
        pos += len(l) + 1
    starts = [k for k, l in enumerate(lines) if TOPLEVEL_RE.match(l)]
    out = []
    for n, k in enumerate(starts):
        m = DEF_RE.match(lines[k])
        if not m:
            continue
        a = offs[k]
        b = offs[starts[n + 1]] if n + 1 < len(starts) else len(bare)
        h = header_end(bare[a:b])
        if h < 0:
            continue
        out.append((m.group(2), m.group(1), a, a + h + 1, b))
    return out


METRIC_STEP_RE = re.compile(r"\b[a-z_]\w*\s*[+-]\s*1(?![\w.])")
NUM_RE = re.compile(r"(?<![\w.])(?:\d+\.\d*|\.\d+|\d+)(?:[eE][+-]?\d+)?[fFlLuU]*(?![\w.])")
ARITH_RE = re.compile(r"(?<![=<>!:])([+*/%])|(?<![-<=>!])(-)(?![>])|\bmod\b|~(?!\s*\d)")


def shell_violations(name, body):
    """GL kabugu govdesinde aritmetik/matematik: (goreli_konum, simge) listesi."""
    text = body
    # izinli metrik adimi: fonksiyonun kendi cagrisinin argumanlarinda `ad +/- 1`
    for m in re.finditer(r"\b%s\s*\(" % re.escape(name), text):
        depth, j = 0, m.end() - 1
        while j < len(text):
            if text[j] == "(":
                depth += 1
            elif text[j] == ")":
                depth -= 1
                if depth == 0:
                    break
            j += 1
        seg = text[m.end():j]
        for st in METRIC_STEP_RE.finditer(seg):
            a = m.end() + st.start()
            text = blank(text, a, a + len(st.group(0)))
    for opener, closer, skip, only in (("{", "}", "@", STATIC_BRACE_RE), (".<", ">.", None, None), ("[", "]", None, None)):
        text = blank_balanced(text, opener, closer, skip, only)
    # kip isaretleri (`case+`, `val+`, `case-`, `val-`), yikici desen (`~CONS(`) ve oklar islec degildir
    text = re.sub(r"->|=>|=<|\b(?:case|val|prval)[+-]|~(?=\s*[A-Z])", lambda m: " " * len(m.group(0)), text)
    # kucuk harfli kurucunun yikici deseni (`| ~list_vt_cons(x, xs) =>`, `val ~f(..) = ..`): desen konumunda `~`
    text = re.sub(r"(?:(?<=\|)|(?<=\bval)|(?<=\bval\+))(\s*)~(?=\s*[a-z_]\w*\s*\()",
                  lambda m: m.group(1) + " ", text)
    found = []
    for m in SHELL_MATH_RE.finditer(text):
        found.append((m.start(), m.group(1) + "("))
    text = NUM_RE.sub(lambda m: "0" * len(m.group(0)), text)
    for m in ARITH_RE.finditer(text):
        found.append((m.start(), m.group(0).strip() or "-"))
    return sorted(found)


# M009: kanit tutan kabuk fonksiyonu yalniz yorumlar; karar (karsilastirma/mantik islecleri) saf siniflayicidadir.
IO_SET_RE = re.compile(r":<(?:!ntm,)?!exn,!ref,!wrt>")
M009_BINDERS = frozenset(("val", "var", "and", "fun", "fn", "fnx", "implement", "prval", "prfun", "prfn", "typedef",
                          "vtypedef", "viewtypedef", "stadef", "sortdef", "macdef", "assume", "praxi", "castfn"))
M009_TOKEN_RE = re.compile(r"<=|>=|!=|<>|&&|\|\||<|>|=|\bandalso\b|\borelse\b")
M009_PREFIX_RE = re.compile(r"[()\[\]{}]|=>|[;=|]|\b\w+\b")
M009_OPERAND = r"(?:[A-Za-z_]\w*(?:\s*[+-]\s*\d+)?|\d+)"
M009_ATOM_RE = re.compile(r"\s*\(*\s*" + M009_OPERAND + r"\s*(?:<=|>=|!=|<>|<|>|=)\s*" + M009_OPERAND + r"\s*\)*\s*$")
M009_SPLIT_RE = re.compile(r"&&|\|\||\bandalso\b|\borelse\b")


def m009_header_proof(header):
    pm = SHELL_PROOF_RE.search(header)
    if pm:
        return "!" + pm.group(0)
    sm = IO_SET_RE.search(re.sub(r"\s+", "", header))
    return sm.group(0) if sm else None


def m009_is_binder(text, i):
    """text[i] bir `=`: onceki belirteclere geri bakarak baglayici mi (val/var/and/fun/implement ... `=`)? Parantez gruplari atlanir."""
    toks = list(M009_PREFIX_RE.finditer(text, 0, i))
    skip = 0
    for m in reversed(toks):
        t = m.group(0)
        if t in ")]}":
            skip += 1
        elif t in "([{":
            if skip == 0:
                return False
            skip -= 1
        elif skip:
            continue
        elif t in M009_BINDERS:
            return True
        elif t in ("=", ";", "=>", "|") or t in ("let", "in", "then", "else", "of", "do", "end", "begin", "if", "while",
                                                  "when", "andalso", "orelse", "case", "where", "for"):
            return False
    return False


def m009_branch_end(text, a):
    """`then` sonrasi dal: ayni grubun kapanisina (eslesmeyen `)` ya da `end`) kadar."""
    depth = 0
    for m in re.finditer(r"[()]|\b(?:let|begin|local|end)\b", text[a:]):
        t = m.group(0)
        if t in ("(", "let", "begin", "local"):
            depth += 1
        else:
            depth -= 1
            if depth < 0:
                return a + m.start()
    return len(text)


def m009_guards(name, text):
    """Izinli (metrik bekcisi) `if ... then` kosul araliklari: kosul yalniz tanimlayici/tamsayi (`ad +/- n`) karsilastirmalari
    ve dallarindan biri fonksiyonun kendi adini cagirir."""
    spans = []
    stack = []
    for m in re.finditer(r"\b(if|then)\b", text):
        if m.group(1) == "if":
            stack.append(m.end())
        elif stack:
            ca, cb = stack.pop(), m.start()
            atoms = [x for x in M009_SPLIT_RE.split(text[ca:cb])]
            if not all(M009_ATOM_RE.match(x) for x in atoms):
                continue
            branch = text[m.end():m009_branch_end(text, m.end())]
            if re.search(r"\b%s\s*\(" % re.escape(name), branch):
                spans.append((ca, cb))
    return spans


def m009_violations(name, body):
    """Kabuk govdesinde karar: (goreli_konum, simge) listesi."""
    text = body
    for opener, closer, skip, only in (("{", "}", "@", STATIC_BRACE_RE), (".<", ">.", None, None), ("[", "]", None, None)):
        text = blank_balanced(text, opener, closer, skip, only)
    text = re.sub(r"[:=-]<[^<>=]*>|==>|=>|->|:=", lambda m: " " * len(m.group(0)), text)
    # sablon argumani: tanimlayiciya bitisik `<T>(` / `<T>`
    text = re.sub(r"(?<=[\w$])<[^\s<>=&|;]*(?:<[^\s<>]*>[^\s<>=&|;]*)*>",
                  lambda m: " " * len(m.group(0)), text)
    # kayit alani `@{a = b}`
    for m in re.finditer(r"@\{", text):
        depth, j = 0, m.end() - 1
        while j < len(text):
            if text[j] == "{":
                depth += 1
            elif text[j] == "}":
                depth -= 1
                if depth == 0:
                    break
            j += 1
        seg = text[m.end():j]
        seg = re.sub(r"(?<![\w=<>!])((?:^|(?<=[,{]))\s*\w+\s*)=(?![=>])", lambda x: x.group(1) + " ", seg)
        text = text[:m.end()] + seg + text[j:]
    guards = m009_guards(name, text)
    found = []
    for m in M009_TOKEN_RE.finditer(text):
        tok = m.group(0)
        if tok == "=" and m009_is_binder(text, m.start()):
            continue
        if any(a <= m.start() < b for a, b in guards):
            continue
        found.append((m.start(), tok))
    return found


def raw_face_pairs(srcs):
    """M005: sahip ve kabuk disindan ham yuz ice alan (dosya, yuz) -> satir."""
    pairs = {}
    for r, (_, code, _) in srcs.items():
        if is_shell(r):
            continue
        for line, tgt in imports(r, code):
            owner = RAW_FACES.get(tgt)
            if owner is not None and module_of(r) != owner:
                pairs.setdefault((r, tgt), line)
    return pairs


def freeze(pairs):
    table = defaultdict(list)
    for (r, tgt) in sorted(pairs):
        table[r].append(tgt)
    body = "RAW_FACE_IMPORTERS = {\n" + "".join(
        '    "%s": (%s),\n' % (r, " ".join('"%s",' % t for t in ts)) for r, ts in sorted(table.items())) + "}\n"
    with open(SELF, encoding="utf-8") as fh:
        text = fh.read()
    a = text.index("# --- M005 tablosu (--freeze")
    a = text.index("\n", a) + 1
    b = text.index("# --- M005 tablosu sonu ---")
    new = text[:a] + body + text[b:]
    if new != text:
        with open(SELF, "w", encoding="utf-8") as fh:
            fh.write(new)
    print(body, end="")
    print("check_modules --freeze: M005 tablosu %d dosya, %d cift%s" % (
        len(table), len(pairs), "" if new != text else " (degisiklik yok)"))


def main(argv):
    global STRICT, ROOT
    STRICT = "--strict" in argv
    ozet = "--ozet" in argv
    if "--root" in argv:
        ROOT = os.path.abspath(argv[argv.index("--root") + 1])
    srcs = load("src")
    tests = load("tests")
    mods = src_modules()
    out = []   # (kural, dosya, metin)

    def add(rule, r, line, msg):
        out.append((rule, r, "%s %s:%d %s" % (rule, r, line, msg)))

    # sats bildirimleri: ad -> moduller
    declared = defaultdict(set)
    for r, (_, _, bare) in srcs.items():
        if r.endswith(".sats"):
            for m in SATS_FUN_RE.finditer(bare):
                declared[m.group(1)].add(module_of(r))
    # ATS gerceklemeleri: ad -> moduller
    implemented = defaultdict(set)
    for r, (_, _, bare) in srcs.items():
        if r.endswith((".dats", ".hats")):
            for m in IMPL_RE.finditer(bare):
                implemented[m.group(1)].add(module_of(r))

    gl_names = gl_declared(srcs)
    cross = Counter()
    for r, (raw, code, bare) in srcs.items():
        mod = module_of(r)
        is_root = r in ROOT_SHELL
        # M001
        for line, tgt in imports(r, code):
            tmod = module_of(tgt)
            if tmod == mod or is_root:
                continue
            if tgt.endswith(".dats"):
                cross[tgt] += 1
                add("M001", r, line, "baska modulun .dats dosyasi ice aliniyor: %s" % tgt)
            elif tgt.endswith(".hats") and tgt not in PUBLIC_HATS:
                cross[tgt] += 1
                add("M001", r, line, "baska modulun ozel .hats dosyasi ice aliniyor: %s" % tgt)
            elif tgt.endswith((".hats", ".cats")):
                cross[tgt] += 1
        # M006 etki koku yuzu
        for line, tgt in imports(r, code):
            if tgt == EFFECT_ROOT_FACE and not is_shell(r) and r != EFFECT_ROOT_OWNER:
                add("M006", r, line, "etki koku %s yalniz kabuktan (src/main.dats, src/app, src/window) ice alinir" % tgt)
        # M007 saf cekirdek: kabuk/etki yuzu ice alma ve etki kaniti adi yok
        if mod in PURE_MODULES:
            for line, tgt in imports(r, code):
                if module_of(tgt) in SHELL_FACE_MODULES or tgt in EFFECT_FACES:
                    add("M007", r, line, "saf cekirdek modulu (%s) kabuk/etki yuzunu ice aliyor: %s; ihtiyac veri olarak kabuga donmeli" % (mod, tgt))
            for m in EFFECT_PROOF_RE.finditer(bare):
                line = bare.count("\n", 0, m.start()) + 1
                add("M007", r, line, "saf cekirdek modulunde etki kaniti adi: %s (etki yalniz kabukta)" % m.group(0))
        # M008 (a) saf dosyalar (canvas *_pure, ui kabuk listesi disi)
        if is_split_pure(r):
            allowed = SPLIT_PURE_FACES.get(mod, ())
            for line, tgt in imports(r, code):
                tmod = module_of(tgt)
                bad = tgt in EFFECT_FACES
                if tmod in SHELL_FACE_MODULES and tgt not in allowed:
                    bad = bad or (tmod != mod) or not is_split_pure(tgt)
                if bad:
                    add("M008", r, line, "saf dosya kabuk/etki yuzunu ice aliyor: %s (izinli: modulun saf dosyalari ve %s)" % (
                        tgt, ", ".join(allowed)))
            for m in EFFECT_PROOF_RE.finditer(bare):
                line = bare.count("\n", 0, m.start()) + 1
                add("M008", r, line, "saf dosyada etki kaniti adi: %s (etki yalniz kabukta)" % m.group(0))
            # imzasi .sats'ta etki kaniti tasiyan islevi gerceklemek kaniti adlandirmadan almak olurdu
            for name, kind, a, hb, b in shell_defs(bare):
                if kind == "implement" and name in gl_names:
                    add("M008", r, bare.count("\n", 0, a) + 1,
                        "saf dosya etki kaniti imzali %s islevini gerceklemis; gerceklemesi kabuk dosyasina" % name)
        # M008 (b) kabuk fonksiyonlari (imzasi etki kaniti tutan) ince olmali
        elif mod in SPLIT_MODULES and r.endswith((".dats", ".hats")):
            for name, kind, a, hb, b in shell_defs(bare):
                header = bare[a:hb]
                pm = SHELL_PROOF_RE.search(header)
                if not (pm or (kind == "implement" and name in gl_names)):
                    continue
                proof = pm.group(0) if pm else "*_IO"
                seen = set()
                for off, tok in shell_violations(name, bare[hb:b]):
                    line = bare.count("\n", 0, hb + off) + 1
                    if line in seen:
                        continue
                    seen.add(line)
                    add("M008", r, line, "kabuk %s (`!%s`) govdesinde hesap: `%s`; aritmetik/matematik saf dosyaya "
                        "(*_pure) tasinmali" % (name, proof, tok))
        # M009 (src/ tamami, saf sinif haric): kanit/IO etki kumesi tutan fonksiyon yalniz yorumlar; M008s: src/sys
        # kabuk dosyalarinda M008 hesap yasagi (rapor)
        if r.endswith((".dats", ".hats")) and effect_class(r) != "pure":
            for name, kind, a, hb, b in shell_defs(bare):
                header = bare[a:hb]
                proof = m009_header_proof(header)
                if proof is None and kind == "implement" and name in gl_names:
                    proof = "*_IO"
                if proof is None:
                    continue
                seen = set()
                for off, tok in m009_violations(name, bare[hb:b]):
                    line = bare.count("\n", 0, hb + off) + 1
                    if line not in seen:
                        seen.add(line)
                        add("M009", r, line, "kabuk %s (`%s`) govdesinde karar: `%s`; karar saf bir siniflayiciya (*_pure) "
                            "tasinmali" % (name, proof, tok))
                if module_of(r) == "sys":
                    seen = set()
                    for off, tok in shell_violations(name, bare[hb:b]):
                        line = bare.count("\n", 0, hb + off) + 1
                        if line not in seen:
                            seen.add(line)
                            add("M008s", r, line, "kabuk %s (`%s`) govdesinde hesap: `%s`; aritmetik/matematik saf dosyaya "
                                "(*_pure) tasinmali" % (name, proof, tok))
        if is_root:
            continue
        # M002
        if r.endswith((".dats", ".hats")):
            for m in IMPL_RE.finditer(bare):
                name = m.group(1)
                mods_d = declared.get(name)
                if mods_d and mod not in mods_d:
                    line = bare.count("\n", 0, m.start()) + 1
                    add("M002", r, line, "%s baska modulun .sats yuzunde bildirili (%s)" % (name, ",".join(sorted(mods_d))))
        # M003
        if r.endswith((".dats", ".hats")):
            for m in EXTERN_RE.finditer(bare):
                name = m.group(1)
                # bildirimin sonuna kadar (sonraki bos satir ya da sutun-0 satiri) mac# aranir
                end = code.find("\n\n", m.end())
                seg = code[m.start(): end if end > 0 else len(code)]
                nxt = re.search(r"\n(?=[^ \t)\n|])", seg)
                if nxt:
                    seg = seg[: nxt.start()]
                if '"mac#' in seg:
                    continue
                mods_i = implemented.get(name, set())
                if mods_i and mod not in mods_i:
                    line = bare.count("\n", 0, m.start()) + 1
                    add("M003", r, line, "extern fun %s baska modulde gerceklenir (%s); acik .sats yuzunu ice alin" % (name, ",".join(sorted(mods_i))))

    # M006 tek acilis: env_open tam bir cagri; display_open/glctx_create yalniz window.dats
    opens = []
    for r, (_, _, bare) in srcs.items():
        for m in re.finditer(r"\b(\w+)\s*\(", bare):
            name = m.group(1)
            if name != SINGLE_OPEN and name not in OPENERS_ONLY_IN:
                continue
            before = bare[max(0, m.start() - 40): m.start()]
            if re.search(r"\b(fun|fn|fnx|implement|and)\s+(\{[^}]*\}\s*)*$", before):
                continue   # bildirim/gercekleme, cagri degil
            line = bare.count("\n", 0, m.start()) + 1
            if name == SINGLE_OPEN:
                opens.append((r, line))
            elif r != OPENERS_ONLY_IN[name]:
                add("M006", r, line, "%s( (kanit doguran acilis) yalniz %s icinde cagrilir" % (name, OPENERS_ONLY_IN[name]))
    if len(opens) != 1:
        where = ", ".join("%s:%d" % o for o in opens) or "hic"
        site = opens[1] if len(opens) > 1 else (EFFECT_ROOT_FACE, 1)
        add("M006", site[0], site[1],
            "%s( src icinde tam bir kez cagrilmali, bulundu %d (%s)" % (SINGLE_OPEN, len(opens), where))
    for r, line in opens:
        if not is_shell(r):
            add("M006", r, line, "%s( yalniz kabuk modulunde cagrilir" % SINGLE_OPEN)

    # M005 ham yuzler (yalniz kuculen tablo)
    pairs = raw_face_pairs(srcs)
    if "--freeze" in argv:
        freeze(pairs)
        return 0
    allowed = {(r, t) for r, ts in RAW_FACE_IMPORTERS.items() for t in ts}
    for (r, tgt), line in sorted(pairs.items()):
        if (r, tgt) not in allowed:
            add("M005", r, line, "ham dis dunya yuzu %s sahip modul (%s) ve kabuk disindan ice aliniyor; yeni ice alma yasak (RAW_FACE_IMPORTERS yalniz kuculur)" % (tgt, RAW_FACES[tgt]))
    for r, t in sorted(allowed - set(pairs)):
        add("M005", r, 1, "RAW_FACE_IMPORTERS satiri bayat: %s artik %s ice almiyor; tabloyu kucultun (--freeze)" % (r, t))

    # M005 kapali arka uc dizinleri: kendi modulu disindan (kabuk dahil) hicbir dosyasi ice alinamaz
    for r, (_, code, _) in sorted(srcs.items()):
        for line, tgt in imports(r, code):
            if BACKEND_DIR_RE.match(tgt) and not backend_visible(r, tgt):
                add("M005", r, line, "arka uc dosyasi %s kendi ara katmani disindan ice aliniyor; yalniz gfx/, win/ ve sys/ "
                    "yuzleri kullanilir" % tgt)

    # M004 test alani
    for r, (raw, code, _) in sorted(tests.items()):
        tmod, err = test_module(r, raw, mods)
        if err:
            add("M004", r, 1, err)
            continue
        for line, tgt in imports(r, code):
            if is_private(tgt) and module_of(tgt) != tmod:
                add("M004", r, line, "test (modul %s) baska modulun ozel dosyasini ice aliyor: %s" % (tmod, tgt))

    blocking = 0
    rapor = 0
    for rule, _, text in out:
        if STRICT or RULE_MODE.get(rule) == "block":
            blocking += 1
            print(text)
    for rule, _, text in out:
        if not (STRICT or RULE_MODE.get(rule) == "block"):
            rapor += 1
            print("[rapor] " + text)
    if ozet:
        per = Counter(r for r, _, _ in out)
        for rule in sorted(RULE_MODE):
            fc = Counter(f for r, f, _ in out if r == rule)
            mode = "engelleyici" if (STRICT or RULE_MODE[rule] == "block") else "rapor"
            print("ozet %s %-11s %d  %s" % (rule, mode, per.get(rule, 0), ", ".join("%s=%d" % kv for kv in fc.most_common(5))))
        for tgt, c in sorted(cross.items()):
            tag = "acik" if tgt in PUBLIC_HATS else "ozel"
            print("moduller-arasi %s %s x%d" % (tag, tgt, c))
        for (r, t), line in sorted(pairs.items()):
            print("ham-yuz %s:%d -> %s%s" % (r, line, t, "" if (r, t) in allowed else " (TABLODA YOK)"))
    print("check_modules: %d ihlal (engelleyici), %d rapor%s" % (blocking, rapor, " [--strict]" if STRICT else ""))
    return 1 if blocking else 0


def selftest():
    """M007 ve M008 dedektorleri gecici bir agacta: yasak ice alma, kanit adi ve GL kabugundaki hesap ates etmeli;
    yorum/dizedeki ad, kabuk modulu, izinli yuzler, metrik adimi, sabitler ve GL'siz fonksiyondaki hesap ates
    etmemeli. Yalniz M007/M008 satirlari karsilastirilir (gecici agacta M006 da ates eder)."""
    import contextlib
    import io
    import shutil
    import tempfile
    global ROOT
    saved = ROOT
    tmp = tempfile.mkdtemp(prefix="check_modules_selftest.")
    files = {
        "src/gfx/gfx.sats": "absview GFX_IO\n",
        "src/gfx_gl/gl_io.sats": "absview GL_IO\n",
        "src/gfx_gl/gfx_state.sats": "typedef GfxState = int\n",
        "src/sys/log_io.sats": "absview LOG_IO\n",
        "src/sys/libc.sats": "fun expf(x: float): float\n",
        "src/canvas/layer_view.sats": "absvtype LayerArena = ptr\n",
        "src/ui/color.sats": "fun hsv(h: float): float\n",
        # ates etmeli: 1 gfx/gfx, 2 canvas yuzu, 3 GFX_IO adi
        "src/draw_engine/bad.dats": 'staload "gfx/gfx.sats"\nstaload "canvas/layer_view.sats"\n'
                                    "fun f(gio: !GFX_IO | x: int): int = x\n",
        # ates etmeli: 1 sys/log_io, 2 ui yuzu, 3 LOG_IO adi
        "src/brushes/bad.dats": 'staload "sys/log_io.sats"\n#include "ui/color.sats"\nfun g(l: !LOG_IO | ): void = ()\n',
        # ates etmemeli: izinli sys yuzu, yorum ve dizede kanit adi
        "src/effect/ok.dats": 'staload "sys/libc.sats"\n// GFX_IO yalniz kabukta\nval s = "X_IO"\n',
        # ates etmemeli: kabuk modulu
        "src/canvas/shell.dats": 'staload "gfx/gfx.sats"\nfun h(gio: !GFX_IO | ): void = ()\n',
        # M008 (a) saf canvas dosyalari
        "src/canvas/layer_box.sats": "typedef T = int\n",
        "src/canvas/ok_pure.sats": "fun okf(x: float): float\n// GFX_IO yalniz kabukta\n",
        # ates etmeli: 1 gfx/gfx, 2 saf olmayan canvas yuzu, 6 GFX_IO adi; etmemeli: 3 veri yuzu, 4 saf yuz, 5 hesap
        "src/canvas/geo_pure.dats": 'staload "gfx/gfx.sats"\nstaload "canvas/layer_view.sats"\n'
                                    'staload "canvas/layer_box.sats"\nstaload "canvas/ok_pure.sats"\n'
                                    "fun f(x: int): int = x + 1\nfun g(gio: !GFX_IO | ): void = ()\n",
        # M008 (b) GL kabugu: ates etmeli 2 (f_mul), 3 (+), 7 (~x), 8 (implement, .sats GFX_IO), 10 (baska cagrida +1),
        # 13 (cok satirli govde), 18 (`= { ... }` govdesi); etmemeli 4 (GL'siz), 5 (metrik adimi, statikler),
        # 6 (sabitler), 9 (yorum), 11 (kayit/statik baslik, case+)
        "src/canvas/mix.sats": "fun shell_impl(gio: !GFX_IO | x: int): int\n",
        "src/canvas/mix.dats": (
            'staload "gfx/gfx.sats"\n'
            "fn bad1(gio: !GFX_IO | x: float): float = f_mul(x, 2.0f)\n"
            "fn bad2(gio: !GFX_IO | a: int, b: int): int = a + b\n"
            "fn ok1(a: int, b: int): int = a * b - 1\n"
            "fun loop{i:nat | i <= 9} .<9-i>. (gio: !GFX_IO | i: int(i)): void = if i < 9 then loop(gio | i + 1)\n"
            "fn ok2(gio: !GFX_IO | ): void = glOrtho(gio | 0.0, 1.0, ~1.0, 1e-3)\n"
            "fn bad3(gio: !GFX_IO | x: float): float = ~x\n"
            "implement shell_impl(gio | x) = x * 2\n"
            "fn ok3(gio: !GFX_IO | x: float): float = (* a + b *) x\n"
            "fn bad4(gio: !GFX_IO | i: int): int = other(i + 1)\n"
            "fn ok4{n:int | n >= 0}(gio: !GFX_IO | p: @{a = int}): void = case+ p.a of _ => ()\n"
            "fn bad5(gio: !GFX_IO | x: float): void = let\n    val y = x / 2.0f\nin\n    ()\nend\n"
            "fn bad6(gio: !GFX_IO | x: float): void = {\n    val () = draw(gio | x + 1.0f)\n}\n"
            # etki annotasyonlu basliklar (E01): `:<..>` basligi M008'in GFX_IO tespitini bozmamali. ates etmeli 20, 23
            "fn bad7(gio: !GFX_IO | x: float):<!exn,!ref,!wrt> float = x + 1.0f\n"
            "fn ok5(gio: !GFX_IO | ):<!exn,!ref,!wrt> void = glEnd(gio | )\n"
            "fun loop2{i:nat | i <= 9} .<9-i>. (gio: !GFX_IO | i: int(i)):<!exn,!ref,!wrt> void = if i < 9 then loop2(gio | i + 1)\n"
            "fn bad8{n:int}(gio: !GFX_IO | a: int):<!wrt> int = a * 2\n"
        ),
        # M008 en dis kabuk (window/win/app): saf dosya; ates etmeli 1 (etki yuzu x11/x_io), 2 (ham X yuzu x11/event),
        # 5 (LOG_IO adi); etmemeli 3 (izinli ui yuzu), 4 (kendi saf yuzu)
        "src/win_x11/x_io.sats": "absview X_IO\n",
        "src/win_x11/event.sats": "fun ev_type(e: int): int\n",
        "src/ui/ui.sats": "fun shown(u: int): bool\n",
        "src/window/step_pure.sats": "fun step(x: int): int\n",
        "src/window/step_pure.dats": 'staload "win_x11/x_io.sats"\nstaload "win_x11/event.sats"\nstaload "ui/ui.sats"\n'
                                     'staload "window/step_pure.sats"\nfun f(l: !LOG_IO | ): void = ()\n',
        # kabuk: ates etmeli 2 (CLOCK_IO + aritmetik), 4 (X_IO + i2d); etmemeli 3 (kanitsiz hesap), 5 (yalniz cagri),
        # 6 (desen konumundaki `~` kucuk harfli kurucu)
        "src/window/shell.dats": (
            'staload "sys/clock_io.sats"\n'
            "fn s1(clk: !CLOCK_IO | x: int): int = x + 1\n"
            "fn s2(x: int): int = x * 2\n"
            "fn s3(xio: !X_IO | x: int): double = i2d(x)\n"
            "fn s4(xio: !X_IO, logio: !LOG_IO | ): void = log_error(logio | step(xio | ))\n"
            "fn s5(logio: !LOG_IO | xs: list_vt(int, 1)): void = case+ xs of | ~list_vt_cons(x, r) => free(r)\n"
        ),
        "src/sys/clock_io.sats": "absview CLOCK_IO\n",
        # M009: ates etmeli 1 (`r = 0`, !X_IO), 4 (`&&`, !LOG_IO), 5 (`>=`, yalniz IO kumesi); M008s: sys kabuk hesabi (satir 10)
        "src/window/m009_bad.dats": (
            "fn b1(xio: !X_IO | r: int): void = if r = 0 then ()\n"
            "fn b2(r: int): void = ()\n"
            "fn b3(logio: !LOG_IO | a: bool, b: bool): bool =\n"
            "    a && b\n"
            "fn b4(x: int):<!exn,!ref,!wrt> bool = x >= 0\n"
        ),
        # ates etmemeli: metrik bekcisi, baglayici `=`, kayit, etki/statik `<`, desen; saf dosya; kanitsiz
        "src/window/m009_ok.dats": (
            "fun loop{i,n:nat | i <= n} .<n-i>. (pf: !X_IO | i: int(i), n: int(n)): void =\n"
            "    if i < n then (draw(pf | i); loop(pf | i + 1, n))\n"
            "fn o2{n:nat | n >= 0}(pf: !X_IO | y: int(n), p: @{a = int}):<!wrt> void = let\n"
            "    val x = f(pf | y)\n"
            "    var z: int = 0\n"
            "    val q = @{a = 1, b = 2}\n"
            "in\n"
            "    case+ r of\n"
            "    | A() => ()\n"
            "    | B(k) => g<int>(k)\n"
            "end\n"
            "fn o3(x: int): bool = x >= 0 && x < 9\n"
            "implement h(pf | x) = let val () = k(pf | x) in () end\n"
        ),
        # M005 kapali arka uc: ates etmeli 1 (motor kabugu -> gl_io), 2 (durum yuzu -IATS yoluyla), 1 (kabuk modulu window da);
        # etmemeli: gfx yuzu, arka ucun kendi dosyalari
        "src/canvas/backend_bad.dats": 'staload "gfx_gl/gl_io.sats"\nstaload "gfx_state.sats"\nstaload "gfx/gfx.sats"\n',
        "src/window/backend_bad.dats": 'staload "gfx_gl/gl_io.sats"\nstaload "win_x11/visual_box.sats"\n',
        "src/win_x11/visual_box.sats": "absvtype Vis = ptr\n",
        # surf_* kendi pencere dizinini gorur (etmemeli), cizim dizini gormez (etmeli 1)
        "src/surf_gl_x11/ok.dats": 'staload "win_x11/visual_box.sats"\n',
        "src/gfx_gl/backend_bad.dats": 'staload "win_x11/visual_box.sats"\n',
        "src/gfx_gl/ok.dats": 'staload "gfx_gl/gl_io.sats"\nstaload "gfx_state.sats"\nstaload "gfx/gfx.sats"\n',
        # M008 arka uc kabugu da incedir: ates etmeli 1 (+); saf dosya ates etmeli 1 (etki yuzu), etmemeli 2 (saf tuval yuzu)
        "src/gfx_gl/shell.dats": "fn q(gio: !GFX_IO | a: int, b: int): int = a + b\n",
        "src/gfx_gl/x_pure.dats": 'staload "gfx/gfx.sats"\nstaload "canvas/layer_box.sats"\n',
        "src/ui/m009_pure.dats": "fn p1(x: int):<!wrt> bool = x >= 0 && x < 9\n",
        "src/sys/m009_sys.dats": "fn s1(l: !LOG_IO | x: int): int = x * 2\n",
    }
    want = {
        ("M007", "src/draw_engine/bad.dats", 1), ("M007", "src/draw_engine/bad.dats", 2),
        ("M007", "src/draw_engine/bad.dats", 3), ("M007", "src/brushes/bad.dats", 1),
        ("M007", "src/brushes/bad.dats", 2), ("M007", "src/brushes/bad.dats", 3),
        ("M008", "src/canvas/geo_pure.dats", 1), ("M008", "src/canvas/geo_pure.dats", 2),
        ("M008", "src/canvas/geo_pure.dats", 6), ("M008", "src/canvas/mix.dats", 2), ("M008", "src/canvas/mix.dats", 3),
        ("M008", "src/canvas/mix.dats", 7), ("M008", "src/canvas/mix.dats", 8), ("M008", "src/canvas/mix.dats", 10),
        ("M008", "src/canvas/mix.dats", 13), ("M008", "src/canvas/mix.dats", 18),
        ("M008", "src/canvas/mix.dats", 20), ("M008", "src/canvas/mix.dats", 23),
        ("M008", "src/window/step_pure.dats", 1), ("M008", "src/window/step_pure.dats", 2),
        ("M008", "src/window/step_pure.dats", 5), ("M008", "src/window/shell.dats", 2),
        ("M008", "src/window/shell.dats", 4),
        ("M009", "src/window/m009_bad.dats", 1), ("M009", "src/window/m009_bad.dats", 4),
        ("M009", "src/window/m009_bad.dats", 5), ("M008s", "src/sys/m009_sys.dats", 1),
        ("M005", "src/canvas/backend_bad.dats", 1), ("M005", "src/canvas/backend_bad.dats", 2),
        ("M005", "src/window/backend_bad.dats", 1), ("M005", "src/window/backend_bad.dats", 2),
        ("M005", "src/gfx_gl/backend_bad.dats", 1),
        ("M008", "src/gfx_gl/shell.dats", 1), ("M008", "src/gfx_gl/x_pure.dats", 1),
    }
    try:
        for r, text in files.items():
            os.makedirs(os.path.join(tmp, os.path.dirname(r)), exist_ok=True)
            with open(os.path.join(tmp, r), "w", encoding="utf-8") as fh:
                fh.write(text)
        os.makedirs(os.path.join(tmp, "tests"), exist_ok=True)
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            main(["--root", tmp])
        got = set()
        for l in buf.getvalue().splitlines():
            m = re.match(r"^(?:\[rapor\] )?(M008s|M00[5789]) (\S+):(\d+) ", l)
            # M009 yalniz m009_* dosyalarinda karsilastirilir (diger deneme dosyalari kasitli karar icerebilir)
            if m and (m.group(1) != "M009" or "/m009_" in m.group(2)) and (m.group(1) != "M005" or "/backend_" in m.group(2) or "/gfx_" in m.group(2)):
                got.add((m.group(1), m.group(2), int(m.group(3))))
    finally:
        ROOT = saved
        shutil.rmtree(tmp, ignore_errors=True)
    ok = got == want
    for miss in sorted(want - got):
        print("selftest FAIL %s ates etmedi: %s:%d" % miss)
    for extra in sorted(got - want):
        print("selftest FAIL %s yanlis alarm: %s:%d" % extra)
    print("check_modules --selftest: %s (M005/M007/M008/M009 %d/%d)" % ("ok" if ok else "FAIL", len(got & want), len(want)))
    return 0 if ok else 1


if __name__ == "__main__":
    if "--selftest" in sys.argv[1:]:
        sys.exit(selftest())
    sys.exit(main(sys.argv[1:]))
