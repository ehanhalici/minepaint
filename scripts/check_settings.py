#!/usr/bin/env python3
"""Ayar/girdi destek kapisi (T8): katalogun kurdugu her ayar motor tarafindan okunur ya da kabul edilmis bir eksiktir;
kaydiricilarin ayari motor tarafindan okunur; her mapping girdisi girdi cercevesinde ya hesaplanir ya da gerekceli
notr degerdir.

Kaynaklar (metin duzeyi; tip denetimi patsopt'undur):
  * ayar kimlikleri: src/draw_engine/setting_id.sats (sira = indeks), cname/varsayilan: brushsettings_fill.hats;
  * motorun okudugu ayarlar: src/draw_engine/*.{dats,hats} icinde yorum disi `SetX()` gecisleri; yazma cagrilari
    (brush_set_base_value( / brush_set_mapping_) ve kimlik tablosu (setting_id.dats, brushsettings_fill.hats) sayilmaz;
  * katalogun kurdugu ayarlar: src/brushes/*.dats tablolari (taban varsayilandan farkli ya da en az bir egri);
  * kaydiricilar: src/ui/sidebar_state.dats get_slider_info kollari (`| SliderX() => @(TaY(), SetZ(), ...`);
  * girdi cercevesi: src/draw_engine/input_id.sats `typedef InputFrame = @{...}` alanlari ve brush.dats
    `@[float][MAPPING_INPUTS](` dizisi (f.<alan> sirasi) input_id.sats kurucu sirasiyla ayni olmali (alan = kurucu adi, `In` oneki atilmis, kucuk
    harf); cercevede `<alan> = input_neutral(...)` ile kurulan girdiler notrdur.

Tablo SUPPORT (bu dosyada; TOPLAM: her ayar tam bir kez): "okunur" (motor okur), "eksik" (motor okumaz, katalog kurar:
kabul edilmis eksik, gerekce zorunlu), "yok" (motor okumaz, katalog kurmaz).
  S001 SUPPORT toplam degil: setting_id.sats'ta olup tabloda olmayan ya da tabloda olup kimligi olmayan ayar.
  S002 tabloda "okunur" ama motor okumuyor.
  S003 motor okuyor ama tabloda "eksik"/"yok" (bayat satir).
  S004 katalog fircasi motorun okumadigi ayari varsayilan disi kuruyor ve ayar "eksik" degil; ya da "eksik" ayari
       artik hicbir firca kurmuyor (bayat eksik).
  S005 kaydiricinin ayari motor tarafindan okunmuyor (SLIDER_ACCEPTED disinda) ya da SLIDER_ACCEPTED satiri bayat.
  S006 girdi cercevesi input_id.sats ile ayni alanlari ayni sirada tasimiyor (kayit tipi ya da dizi literali).
  S007 notr girdi siniflandirilmamis (INPUT_NEUTRAL_OK / INPUT_GAPS'te yok) ya da tablo satiri bayat (girdi
       hesaplaniyor ya da yok).
Kullanim: python3 scripts/check_settings.py [--selftest] [--list]  (--list tabloyu ve katalog sayimlarini basar)
"""
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SETTING_SATS = "src/draw_engine/setting_id.sats"
FILL = "src/draw_engine/brushsettings_fill.hats"
INPUT_SATS = "src/draw_engine/input_id.sats"
BRUSH = "src/draw_engine/brush.dats"
SIDEBAR = "src/ui/sidebar_state.dats"
ENGINE_SKIP = ("src/draw_engine/setting_id.dats", FILL)

# Ayar destek tablosu (toplam). "eksik" gerekceleri: E2/E3/E6/E8 kimlikleri anlam denetimi raporundandir (README
# "Kabul edilmis eksikler"). Kabul edilmis eksik = katalog bu ayari kurar ama motor uygulamaz; firca o ayarsiz cizer.
SUPPORT = {
    "opaque": ("okunur", ""),
    "opaque_multiply": ("okunur", ""),
    "opaque_linearize": ("okunur", ""),
    "radius_logarithmic": ("okunur", ""),
    "hardness": ("okunur", ""),
    "softness": ("yok", "libmypaint 1.6.1'de yok"),
    "anti_aliasing": ("okunur", ""),
    "dabs_per_basic_radius": ("okunur", ""),
    "dabs_per_actual_radius": ("okunur", ""),
    "dabs_per_second": ("okunur", ""),
    "gridmap_scale": ("okunur", ""),
    "gridmap_scale_x": ("okunur", ""),
    "gridmap_scale_y": ("okunur", ""),
    "radius_by_random": ("eksik", "E8: dab basina rastgele yaricap yok"),
    "speed1_slowness": ("okunur", ""),
    "speed2_slowness": ("okunur", ""),
    "speed1_gamma": ("okunur", ""),
    "speed2_gamma": ("okunur", ""),
    "offset_by_random": ("okunur", ""),
    "offset_y": ("eksik", "E8: sabit dab kaydirmalari yok"),
    "offset_x": ("eksik", "E8: sabit dab kaydirmalari yok"),
    "offset_angle": ("eksik", "E4/E8: yone bagli kaydirma (yon girdisi yok)"),
    "offset_angle_asc": ("eksik", "E4/E8: yone bagli kaydirma (yon girdisi yok)"),
    "offset_angle_view": ("yok", ""),
    "offset_angle_2": ("eksik", "E4/E8: yone bagli kaydirma (yon girdisi yok)"),
    "offset_angle_2_asc": ("eksik", "E4/E8: yone bagli kaydirma (yon girdisi yok)"),
    "offset_angle_2_view": ("yok", ""),
    "offset_angle_adj": ("eksik", "E4/E8: yone bagli kaydirma (yon girdisi yok)"),
    "offset_multiplier": ("eksik", "E4/E8: yone bagli kaydirma (yon girdisi yok)"),
    "offset_by_speed": ("eksik", "E8: hiz vektorune bagli kaydirma yok"),
    "offset_by_speed_slowness": ("eksik", "E8: hiz vektorune bagli kaydirma yok"),
    "slow_tracking": ("okunur", ""),
    "slow_tracking_per_dab": ("okunur", ""),
    "tracking_noise": ("eksik", "E8: izleme gurultusu yok"),
    "color_h": ("okunur", ""),
    "color_s": ("okunur", ""),
    "color_v": ("okunur", ""),
    "restore_color": ("eksik", "E8: renk degisimi yok"),
    "change_color_h": ("eksik", "E8: renk degisimi yok"),
    "change_color_l": ("eksik", "E8: renk degisimi yok"),
    "change_color_hsl_s": ("eksik", "E8: renk degisimi yok"),
    "change_color_v": ("eksik", "E8: renk degisimi yok"),
    "change_color_hsv_s": ("eksik", "E8: renk degisimi yok"),
    "smudge": ("eksik", "E3: leke (smudge) yok; tuvalden geri okuma yolu yok"),
    "paint_mode": ("yok", "E7: motor okumaz, katalog kurmaz; PİGMENT kaydiricisi bu ayara bagli ve GIZLI (SLIDER_ACCEPTED; doc/yapilacaklar/pigment-spektral-karisim.md)"),
    "smudge_transparency": ("eksik", "E3: leke (smudge) yok"),
    "smudge_length": ("eksik", "E3: leke (smudge) yok"),
    "smudge_length_log": ("eksik", "E3: leke (smudge) yok"),
    "smudge_bucket": ("eksik", "E3: leke (smudge) yok"),
    "smudge_radius_log": ("eksik", "E3: leke (smudge) yok"),
    "eraser": ("eksik", "E2: silgi ayari yok; silme yalniz 3. dugme"),
    "stroke_threshold": ("eksik", "E8: vurus esigi yok"),
    "stroke_duration_logarithmic": ("okunur", ""),
    "stroke_holdtime": ("okunur", ""),
    "custom_input": ("okunur", ""),
    "custom_input_slowness": ("okunur", ""),
    "elliptical_dab_ratio": ("okunur", ""),
    "elliptical_dab_angle": ("okunur", ""),
    "direction_filter": ("eksik", "E4: yon girdisi yok"),
    "lock_alpha": ("eksik", "E8: alfa kilidi yok"),
    "colorize": ("eksik", "E8: renklendirme yok"),
    "posterize": ("eksik", "E8: posterlestirme yok"),
    "posterize_num": ("eksik", "E8: posterlestirme yok"),
    "snap_to_pixel": ("eksik", "E8: piksele oturtma yok"),
    "pressure_gain_log": ("okunur", ""),
}

# Motorun okumadigi ayara bagli kaydiricilar (kabul; satir yalniz kuculur). Gerekce zorunlu.
SLIDER_ACCEPTED = {
    "SliderPigment": "gizli (kullanici karari 2026-12-15; E7: paint_mode motor tarafindan okunmuyor; kenar cubugunda gosterilmez, ui/slider_id.sats SLIDER_ROWS; pigment fazi doc/yapilacaklar/pigment-spektral-karisim.md)",
}

# Notr girdiler. INPUT_NEUTRAL_OK: notr deger girdinin dogru anlamidir (aygit bu sinyali vermiyor). INPUT_GAPS: notr
# deger kabul edilmis eksiktir (motor girdiyi hesaplamiyor; egrisi olan firca o egrisiz cizer).
INPUT_NEUTRAL_OK = {
    "tiltdeclination": "egim sinyali yok: kalem dik (libmypaint egimsiz kalem: 90)",
    "tiltascension": "egim sinyali yok (libmypaint: 0)",
    "tiltdeclinationx": "egim sinyali yok (libmypaint egimsiz kalem: 90)",
    "tiltdeclinationy": "egim sinyali yok (libmypaint egimsiz kalem: 90)",
    "barrelrotation": "kalem govdesi donme sinyali yok (libmypaint: 0)",
}
INPUT_GAPS = {
    "direction": "E4: vurus yonu hesaplanmiyor (atan2f portu gerekir)",
    "directionangle": "E4: vurus yonu hesaplanmiyor (atan2f portu gerekir)",
    "attackangle": "E4: vurus yonune bagli",
}


def strip_comments(text):
    return re.sub(r"//[^\n]*", "", re.sub(r"\(\*.*?\*\)", "", text, flags=re.S))


def setting_ids(sats):
    return re.findall(r"^\s*\|\s*(Set\w+)\s*$", sats, re.M)


def fill_table(fill):
    names = re.findall(r'cname = "([^"]+)"', fill)
    defs = [float(x.replace("~", "-")) for x in re.findall(r"def = (~?[0-9.e+-]+)f", fill)]
    return names, defs


def engine_reads(files):
    """files: {yol: metin}. Okunan kurucu -> ilk (yol, satir)."""
    out = {}
    for path in sorted(files):
        if path in ENGINE_SKIP:
            continue
        for no, line in enumerate(strip_comments(files[path]).split("\n"), 1):
            if "brush_set_base_value(" in line or "brush_set_mapping_" in line:
                continue
            for m in re.finditer(r"\b(Set\w+)\(\)", line):
                out.setdefault(m.group(1), (path, no))
    return out


def _arr(text, name):
    m = re.search(r"var " + name + r" = @\[[^\]]*\]\[\d+\] \((.*?)\n    \)", text, re.S)
    return m.group(1) if m else ""


def _nums(s):
    return [float(x.replace("~", "-").rstrip("f")) for x in re.findall(r"~?[0-9.]+(?:e[-+]?\d+)?f?", s)]


def _pairs(s):
    return [(int(a), int(b)) for a, b in re.findall(r"@\((\d+), (\d+)\)", s)]


def catalog_sets(files, defs):
    """files: {yol: metin} (src/brushes). Ayar indeksi -> [(yol, firca)] (varsayilan disi taban ya da egri);
    girdi indeksi -> [(yol, firca)] (egri)."""
    sets, inps_used = {}, {}
    for path in sorted(files):
        t = files[path]
        if "var sids" not in t:
            continue
        names = re.findall(r'v = "([^"]*)"', _arr(t, "tab"))
        items = _pairs(_arr(t, "items"))
        sids = [int(x) for x in re.findall(r"\d+", _arr(t, "sids"))]
        bases = _nums(_arr(t, "bases"))
        curves = _pairs(_arr(t, "curves"))
        inps = [int(x) for x in re.findall(r"\d+", _arr(t, "inps"))]
        for bi, (lo, hi) in enumerate(items):
            bn = names[bi] if bi < len(names) else str(bi)
            for k in range(lo, hi):
                s = sids[k]
                c0, c1 = curves[k]
                if c1 > c0 or bases[k] != defs[s]:
                    sets.setdefault(s, []).append((path, bn))
                for c in range(c0, c1):
                    inps_used.setdefault(inps[c], []).append((path, bn))
    return sets, inps_used


def sliders(text):
    out = []
    for no, line in enumerate(text.split("\n"), 1):
        m = re.match(r"\s*\|\s*(Slider\w+)\(\)\s*=>\s*@\(Ta\w+\(\),\s*(Set\w+)\(\)", line)
        if m:
            out.append((m.group(1), m.group(2), no))
    return out


def input_frame(brush, input_sats):
    """(kurucu alanlari, kayit alanlari, dizi alanlari, notr alanlar, satirlar)."""
    ctors = re.findall(r"^\s*\|\s*In(\w+)\s*$", input_sats, re.M)
    want = [c.lower() for c in ctors]
    code = strip_comments(brush)
    m = re.search(r"typedef InputFrame = @\{(.*?)\}", strip_comments(input_sats), re.S)
    rec = re.findall(r"(\w+)\s*=\s*float", m.group(1)) if m else []
    rec_line = strip_comments(input_sats)[:m.start()].count("\n") + 1 if m else 0
    a = re.search(r"@\[float\]\[MAPPING_INPUTS\]\s*\((.*?)\)\s*\n", code, re.S)
    arr = re.findall(r"\bf\.(\w+)", a.group(1)) if a else []
    arr_line = code[:a.start()].count("\n") + 1 if a else 0
    neutral = {}
    for n in re.finditer(r"\b(\w+)\s*=\s*input_neutral\(In(\w+)\(\)\)", code):
        neutral[n.group(1)] = (n.group(2).lower(), code[:n.start()].count("\n") + 1)
    return want, rec, arr, neutral, rec_line, arr_line


def check(src):
    """src: {yol: metin} (depo kokune gore). Bulgu satirlari: `<KIMLIK> <yol>:<satir>: <mesaj>`."""
    errs = []
    ids = setting_ids(src[SETTING_SATS])
    names, defs = fill_table(src[FILL])
    cname_of = dict(zip(ids, names))
    ix_of = {c: i for i, c in enumerate(ids)}
    tab_line = {}
    me = src.get("scripts/check_settings.py", "")
    for no, line in enumerate(me.split("\n"), 1):
        m = re.match(r'\s*"(\w+)": \("(okunur|eksik|yok)"', line)
        if m:
            tab_line.setdefault(m.group(1), no)
    table = src.get("__support__", SUPPORT)
    loc = lambda c: "scripts/check_settings.py:%d" % tab_line.get(c, 0)
    for c in names:
        if c not in table:
            errs.append("S001 %s: ayar %s destek tablosunda yok (tablo toplam olmali)" % (loc(c), c))
    for c in table:
        if c not in names:
            errs.append("S001 %s: tablo satiri %s bir ayar kimligi degil" % (loc(c), c))
    for c, (kind, why) in table.items():
        if kind == "eksik" and not why:
            errs.append("S001 %s: eksik ayar %s gerekcesiz" % (loc(c), c))
    engine = {k: v for k, v in engine_reads({p: t for p, t in src.items()
                                             if p.startswith("src/draw_engine/")}).items()}
    read = {cname_of[k]: v for k, v in engine.items() if k in cname_of}
    sets, inps_used = catalog_sets({p: t for p, t in src.items() if p.startswith("src/brushes/")}, defs)
    for c, (kind, _) in table.items():
        if c not in names:
            continue
        if kind == "okunur" and c not in read:
            errs.append("S002 %s: %s tabloda okunur ama motor (src/draw_engine) okumuyor" % (loc(c), c))
        if kind != "okunur" and c in read:
            p, n = read[c]
            errs.append("S003 %s:%d: motor %s ayarini okuyor ama tabloda %s (bayat satir)" % (p, n, c, kind))
        used = sets.get(names.index(c), [])
        if kind == "yok" and c not in read and used:
            p, b = used[0]
            errs.append("S004 %s: firca %s motorun okumadigi %s ayarini kuruyor (%d firca); kabul edilmis eksik degil"
                        % (p, b, c, len(used)))
        if kind == "eksik" and not used:
            errs.append("S004 %s: eksik ayar %s hicbir firca tarafindan kurulmuyor (bayat; yok yapin)" % (loc(c), c))
    accepted = src.get("__slider_accepted__", SLIDER_ACCEPTED)
    seen = set()
    for sl, sid, no in sliders(src[SIDEBAR]):
        seen.add(sl)
        c = cname_of.get(sid)
        if c is None or c not in read:
            if sl not in accepted:
                errs.append("S005 %s:%d: kaydirici %s ayari %s motor tarafindan okunmuyor" % (SIDEBAR, no, sl, c or sid))
        elif sl in accepted:
            errs.append("S005 %s:%d: SLIDER_ACCEPTED %s bayat (ayar %s artik okunuyor)" % (SIDEBAR, no, sl, c))
    for sl in accepted:
        if sl not in seen:
            errs.append("S005 %s: SLIDER_ACCEPTED %s bayat (kaydirici yok)" % (SIDEBAR, sl))
    want, rec, arr, neutral, rec_line, arr_line = input_frame(src[BRUSH], src[INPUT_SATS])
    if rec != want:
        errs.append("S006 %s:%d: InputFrame alanlari input_id.sats kurucu sirasiyla ayni degil (%s)"
                    % (INPUT_SATS, rec_line, ",".join(rec)))
    if arr != want:
        errs.append("S006 %s:%d: girdi dizisi f.<alan> sirasi input_id.sats ile ayni degil (%s)"
                    % (BRUSH, arr_line, ",".join(arr)))
    ok = src.get("__input_ok__", INPUT_NEUTRAL_OK)
    gaps = src.get("__input_gaps__", INPUT_GAPS)
    for field, (ctor, no) in sorted(neutral.items()):
        if field != ctor:
            errs.append("S007 %s:%d: alan %s notr degeri baska girdinin (%s)" % (BRUSH, no, field, ctor))
        if (field in ok) == (field in gaps):
            errs.append("S007 %s:%d: notr girdi %s INPUT_NEUTRAL_OK ya da INPUT_GAPS'te tam bir kez olmali"
                        % (BRUSH, no, field))
    for field in list(ok) + list(gaps):
        if field not in neutral:
            errs.append("S007 %s: tablo satiri %s bayat (girdi notr degil ya da yok)" % (BRUSH, field))
    return errs, read, sets, inps_used, names, want


def load():
    src = {}
    for d in ("src/draw_engine", "src/brushes"):
        for f in sorted(os.listdir(os.path.join(ROOT, d))):
            if f.endswith((".dats", ".hats", ".sats")):
                src[d + "/" + f] = open(os.path.join(ROOT, d, f), encoding="utf-8").read()
    src[SIDEBAR] = open(os.path.join(ROOT, SIDEBAR), encoding="utf-8").read()
    src["scripts/check_settings.py"] = open(os.path.abspath(__file__), encoding="utf-8").read()
    return src


def selftest():
    sats = "datatype SettingId =\n    | SetA\n    | SetB\n    | SetC\n    | SetD\n"
    fill = ('cname = "a",\n def = 1.0f,\ncname = "b",\n def = 0.0f,\ncname = "c",\n def = 0.0f,\n'
            'cname = "d",\n def = 0.0f,\n')
    inp = ("datatype InputId =\n    | InPressure\n    | InTiltDeclination\n    | InDirection\n"
           "typedef InputFrame = @{pressure = float, tiltdeclination = float, direction = float}\n")
    brush = ("fn r() = val_of(b, SetA(), bs) + base_of(b, SetC(), bs)\n"
             "fn w() = brush_set_base_value(b, SetD(), 0.0f, bs)\n"
             "val f = @{pressure = p, tiltdeclination = input_neutral(InTiltDeclination()),\n"
             "    direction = input_neutral(InDirection())}\n"
             "var inbuf = @[float][MAPPING_INPUTS](f.pressure, f.direction, f.tiltdeclination)\n")
    cat = ("    var tab = @[@{v = string}][1] (\n        @{v = \"x\"}\n    )\n"
           "    var items = @[Span(3)][1] (\n        @(0, 3)\n    )\n"
           "    var sids = @[SettingIx][3] (\n        0, 1, 3\n    )\n"
           "    var bases = @[float][3] (\n        1.0f, 0.5f, 0.0f\n    )\n"
           "    var curves = @[Span(1)][3] (\n        @(0, 0), @(0, 0), @(0, 1)\n    )\n"
           "    var inps = @[InputIx][1] (\n        1\n    )\n")
    side = ("    | SliderX() => @(TaX(), SetA(), @(FL_0(), FL_1()), u.val0)\n"
            "    | SliderY() => @(TaY(), SetD(), @(FL_0(), FL_1()), u.val1)\n")
    src = {SETTING_SATS: sats, FILL: fill, INPUT_SATS: inp, BRUSH: brush, "src/brushes/k.dats": cat, SIDEBAR: side,
           "__support__": {"a": ("okunur", ""), "b": ("yok", ""), "c": ("okunur", ""), "d": ("eksik", "neden"),
                           "zz": ("okunur", "")},
           "__slider_accepted__": {"SliderZ": "neden"},
           "__input_ok__": {"tiltdeclination": "neden", "barrelrotation": "neden"},
           "__input_gaps__": {}}
    errs = check(src)[0]
    want = [("S001", "zz"), ("S004", "firca x", " b "), ("S005", "SliderY"), ("S005", "SliderZ"),
            ("S006", "girdi dizisi"), ("S007", "direction"), ("S007", "barrelrotation")]
    ok = len(errs) == len(want)
    for e, w in zip(errs, want):
        ok = ok and e.startswith(w[0]) and all(x in e for x in w[1:])
    # S002 / S003 / S006 (kayit): c okunmaz yapilir, b okunur yapilir, kayit sirasi bozulur
    src2 = dict(src, **{BRUSH: brush.replace("base_of(b, SetC(), bs)", "SetB()")
                        .replace("f.direction, f.tiltdeclination", "f.tiltdeclination, f.direction"),
                        INPUT_SATS: inp.replace("tiltdeclination = float, direction", "direction = float, tiltdeclination"),
                        "__support__": dict(src["__support__"], zz=None)})
    del src2["__support__"]["zz"]
    e2 = check(src2)[0]
    kinds = sorted(e[:4] for e in e2)
    ok = ok and "S002" in kinds and "S003" in kinds and any(e.startswith("S006") and "InputFrame" in e for e in e2)
    print("check_settings selftest: %s (%d bulgu, %d bulgu)" % ("GECTI" if ok else "BASARISIZ", len(errs), len(e2)))
    if not ok:
        print("\n".join(errs + ["--"] + e2))
    return 0 if ok else 1


def main(argv):
    if "--selftest" in argv:
        return selftest()
    errs, read, sets, inps_used, names, want = check(load())
    if "--list" in argv:
        for i, c in enumerate(names):
            kind, why = SUPPORT.get(c, ("?", ""))
            print("%-30s %-7s firca=%-3d %s" % (c, kind, len(sets.get(i, [])), why))
        for k, inp in enumerate(want):
            print("girdi %-18s egri=%d" % (inp, len(inps_used.get(k, []))))
    for e in errs:
        print(e)
    print("check_settings: %d ihlal" % len(errs))
    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
