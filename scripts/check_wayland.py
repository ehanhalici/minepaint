#!/usr/bin/env python3
"""Wayland protokol kapisi: src/win_wl'deki elle yazilmis her protokol sayisi resmi XML'e karsi denetlenir. Sayi XML'den
uretilmez, XML ile KARSILASTIRILIR: kaynak okunur kalir, yanlis numara derlemeye giremez.

  W001 proto_pure.sats sabiti (EV_ numara, LEN_ en kisa boy, AT_/ATI_/ATF_ yer ve tur, EN_ deger, BTN_ Linux numarasi, DRM_ cekirdek bicimi) XML /
       linux/input-event-codes.h / drm/drm_fourcc.h ile ayni degil ya da orada yok.
  W002 istek: req_pure.sats imzasi (argumanlarin adi, sirasi, turu, NULL izni; boy m + N) ya da req_pure.dats govdesi (islem
       numarasi, argumanlarin sirasi ve donusumu) XML ile ayni degil.
  W003 bayat ya da eksik satir: kullanilmayan sabit/istek, K_ <-> IF_ kurucu eslesmesi, sirasiz K_ numarasi.
  W004 surum: bagladigimiz surum tavani (open_pure.dats glob_max) XML surumunu asiyor; kullanilan istek/olay/deger bu tavandan
       sonra eklenmis; glob_name adi XML'de global degil ya da G_ sirasiyla uyusmuyor.
  W005 dosya tanitici tasiyan olay: tavan surumde gelebilen her fd'li olay hem canli (wl_dispatch) hem yok edilmis (wl_zombie)
       nesne icin islenmelidir; yoksa taniticilar mesajlarla kayar.
  W006 arguman okuyucusu: AT_ yalniz arg(, ATI_ yalniz arg_int(, ATF_ yalniz arg_fixed( icinde.

XML yeri: WAYLAND_XML (wayland.xml) ve WAYLAND_PROTOCOLS (wayland-protocols veri dizini); shell.nix ikisini de verir. Bulunamazsa
kapi DUSER (sessiz gecis yok). BTN_ degerleri derleyicinin gordugu linux/input-event-codes.h'den okunur (clang -E -dM).
Kullanim: python3 scripts/check_wayland.py [--selftest]
"""
import os
import re
import subprocess
import sys
import xml.etree.ElementTree as ET

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
DIR = "src/win_wl/"
PROTO, REQ_S, REQ_D = DIR + "proto_pure.sats", DIR + "req_pure.sats", DIR + "req_pure.dats"
PURE_S = DIR + "wl_pure.sats"
HANDLER, OPEN, PRESENT, STEP = [DIR + f + "_pure.dats" for f in ("handler", "open", "present", "wl")]
GPU = DIR + "gpu_pure.dats"
BODIES = (HANDLER, OPEN, PRESENT, STEP, GPU)   # protokol sabitlerini ve istekleri kullanan birimler
XML_FILES = ("stable/linux-dmabuf/linux-dmabuf-v1.xml", "stable/xdg-shell/xdg-shell.xml", "stable/tablet/tablet-v2.xml", "stable/viewporter/viewporter.xml",
             "staging/fractional-scale/fractional-scale-v1.xml",
             "unstable/xdg-decoration/xdg-decoration-unstable-v1.xml")
WORD_TYPES = {"uint": "AT_", "object": "AT_", "new_id": "AT_", "int": "ATI_", "fixed": "ATF_"}
READERS = {"AT_": "arg", "ATI_": "arg_int", "ATF_": "arg_fixed"}
HEAD = 8


def load_protocols():
    core, prot = os.environ.get("WAYLAND_XML"), os.environ.get("WAYLAND_PROTOCOLS")
    if not core or not prot:
        sys.exit("check_wayland: WAYLAND_XML / WAYLAND_PROTOCOLS tanimli degil (nix-shell icinde calistirin)")
    out = {}
    for path in [core] + [os.path.join(prot, f) for f in XML_FILES]:
        for i in ET.parse(path).getroot().iter("interface"):
            out[i.get("name")] = {
                "version": int(i.get("version")),
                "request": [message(m) for m in i.findall("request")],
                "event": [message(m) for m in i.findall("event")],
                "enum": {e.get("name"): {x.get("name"): (int(x.get("value"), 0), int(x.get("since", "1")))
                                         for x in e.findall("entry")} for e in i.findall("enum")},
            }
    return out


def message(m):
    return {"name": m.get("name"), "since": int(m.get("since", "1")),
            "args": [{"name": a.get("name"), "type": a.get("type"), "iface": a.get("interface"),
                      "null": a.get("allow-null") == "true"} for a in m.findall("arg")]}


def load_buttons():
    r = subprocess.run(["clang", "-E", "-dM", "-x", "c", "-include", "linux/input-event-codes.h", "/dev/null"],
                       capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit("check_wayland: linux/input-event-codes.h okunamadi: " + r.stderr.strip()[:200])
    out = {m.group(1): int(m.group(2), 0) for m in re.finditer(r"#define (BTN_\w+) (0x[0-9a-f]+|\d+)\s", r.stdout)}
    out.update(load_formats())
    return out


def load_formats():
    """DRM_ sabitleri drm/drm_fourcc.h'de ifadedir: deger derleyiciye hesaplatilir (enum sabiti -> LLVM metni)."""
    exprs = {"DRM_FORMAT_XRGB8888": "DRM_FORMAT_XRGB8888", "DRM_FORMAT_MOD_INVALID_HI": "DRM_FORMAT_MOD_INVALID >> 32",
             "DRM_FORMAT_MOD_INVALID_LO": "DRM_FORMAT_MOD_INVALID & 0xffffffff"}
    c = "#include <drm/drm_fourcc.h>\n" + "".join("unsigned long long v_%s = %s;\n" % e for e in exprs.items())
    r = subprocess.run(["clang", "-x", "c", "-S", "-emit-llvm", "-o", "-", "-"], input=c, capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit("check_wayland: drm/drm_fourcc.h okunamadi: " + r.stderr.strip()[-200:])
    return {m.group(1): int(m.group(2)) for m in re.finditer(r"@v_(\w+) = .*?global i64 (\d+)", r.stdout)}


def fixed_len(args):
    """En kisa mesaj boyu: dizge ve dizi yalniz uzunluk sozcugu sayilir, fd telde yer tutmaz."""
    n = HEAD
    for a in args:
        if a["type"] != "fd":
            n += 4
    return n


def offsets(args):
    """Sabit yerli argumanlar: ilk dizge/diziye kadar (kendisi dahil)."""
    at, out = HEAD, {}
    for a in args:
        if a["type"] == "fd":
            continue
        out[a["name"]] = (at, a["type"])
        if a["type"] in ("string", "array"):
            break
        at += 4
    return out


def split_name(protos, s):
    """`<arayuz>_<geri kalan>`: en uzun arayuz adi."""
    best = [i for i in protos if s.startswith(i + "_")]
    return (max(best, key=len), s[len(max(best, key=len)) + 1:]) if best else (None, s)


def code_lines(text):
    return [re.sub(r"//.*", "", ln) for ln in text.splitlines()]


class Gate:
    def __init__(self, src, protos, buttons):
        self.src, self.p, self.btn, self.errs = src, protos, buttons, []
        self.code = {f: "\n".join(code_lines(t)) for f, t in src.items()}
        self.body = "\n".join(self.code[f] for f in BODIES)

    def err(self, rule, f, pos_text, msg):
        lines = self.src[f].splitlines()
        no = next((n for n, ln in enumerate(lines, 1) if pos_text in ln), 1)
        self.errs.append("%s %s:%d: %s" % (rule, f, no, msg))

    def run(self):
        self.defines()
        self.interfaces()
        self.globals()
        self.requests()
        self.events()
        self.readers()
        return self.errs

    # ---- sabitler
    def defines(self):
        self.defs = {m.group(1): m.group(2) for m in
                     re.finditer(r"^#define (\w+) (\d+u?)\s*$", self.code[PROTO], re.M)}
        self.used_events = {}
        body = self.body
        for name, raw in self.defs.items():
            val, line = int(raw.rstrip("u")), "#define %s " % name
            kind = name.split("_", 1)[0]
            if kind == "K":
                continue
            if kind in ("BTN", "DRM"):
                if self.btn.get(name) != val:
                    self.err("W001", PROTO, line, "%s = %d, cekirdek basligi %s" % (name, val, self.btn.get(name)))
            else:
                self.proto_define(kind, name, name.split("_", 1)[1], val, line)
            if not re.search(r"\b%s\b" % name, body):
                self.err("W003", PROTO, line, "%s kullanilmiyor" % name)

    def proto_define(self, kind, name, rest, val, line):
        iface, tail = split_name(self.p, rest)
        if iface is None or kind not in ("EV", "LEN", "AT", "ATI", "ATF", "EN"):
            self.err("W001", PROTO, line, "%s: XML'de boyle bir arayuz ya da onek yok" % name)
            return
        if kind == "EN":
            want = [v[tail[len(e) + 1:]] for e, v in self.p[iface]["enum"].items()
                    if tail.startswith(e + "_") and tail[len(e) + 1:] in v]
            if [w[0] for w in want] != [val]:
                self.err("W001", PROTO, line, "%s = %d, XML %s" % (name, val, [w[0] for w in want]))
            return
        evs = self.p[iface]["event"]
        if kind in ("EV", "LEN"):
            hit = [(n, e) for n, e in enumerate(evs) if e["name"] == tail]
            want = None if not hit else hit[0][0] if kind == "EV" else fixed_len(hit[0][1]["args"])
            if want != val:
                self.err("W001", PROTO, line, "%s = %d, XML %s" % (name, val, want))
            elif kind == "EV":
                self.used_events[(iface, tail)] = hit[0][1]
            return
        hit = [e for e in evs if tail.startswith(e["name"] + "_") and tail[len(e["name"]) + 1:] in offsets(e["args"])]
        if not hit:
            self.err("W001", PROTO, line, "%s: XML'de sabit yerli boyle bir arguman yok" % name)
            return
        e = max(hit, key=lambda x: len(x["name"]))
        at, typ = offsets(e["args"])[tail[len(e["name"]) + 1:]]
        if at != val or WORD_TYPES.get(typ, "AT_") != kind + "_":
            self.err("W001", PROTO, line, "%s = %d, XML %s%d (%s)" % (name, val, WORD_TYPES.get(typ, "AT_"), at, typ))

    # ---- arayuz dizini
    def interfaces(self):
        ks = [(m.group(1), int(m.group(2))) for m in re.finditer(r"^#define K_(\w+) (\d+)\s*$", self.code[PROTO], re.M)]
        cons = re.findall(r"^\s*\| IF_(\w+)\(K_(\w+)\)", self.code[PROTO], re.M)
        for n, (k, v) in enumerate(ks, 1):
            if v != n:
                self.err("W003", PROTO, "#define K_%s " % k, "K_%s = %d, sirasi %d" % (k, v, n))
            if k not in self.p:
                self.err("W001", PROTO, "#define K_%s " % k, "XML'de %s arayuzu yok" % k)
            if (k, k) not in cons:
                self.err("W003", PROTO, "#define K_%s " % k, "IF_%s(K_%s) kurucusu yok" % (k, k))
        for a, b in cons:
            if a != b or a not in dict(ks):
                self.err("W003", PROTO, "| IF_%s(" % a, "IF_%s(K_%s): ad uyusmuyor" % (a, b))
        self.ifaces = [k for k, _ in ks if k in self.p]

    # ---- global surumleri
    def globals(self):
        g = {m.group(1): int(m.group(2)) for m in re.finditer(r"^#define (G_\w+) (\d+)\s*$", self.code[PURE_S], re.M)}
        body = self.code[OPEN]
        self.max = {"wl_display": 1, "wl_registry": 1}
        names, caps = self.table(body, "glob_name", r'"(\w+)"', g), self.table(body, "glob_max", r"(\d+)u", g)
        for gname in g:
            iface, cap = names.get(gname), int(caps.get(gname, "0"))
            if iface not in self.p:
                self.err("W004", OPEN, "implement glob_name", "%s: `%s` XML'de yok" % (gname, iface))
                continue
            if cap < 1 or cap > self.p[iface]["version"]:
                self.err("W004", OPEN, "implement glob_max",
                         "%s (%s) surum tavani %d, XML %d" % (gname, iface, cap, self.p[iface]["version"]))
            self.max[iface] = cap
            if not re.search(r"\b%s, IF_%s\(\)" % (gname, iface), body):
                self.err("W004", OPEN, "fn bind_all", "%s, IF_%s() ile baglanmiyor" % (gname, iface))
        # Turemis nesnenin surumu onu acan nesneninkidir.
        for _ in self.ifaces:
            for i in self.ifaces:
                for m in self.p[i]["request"] + self.p[i]["event"]:
                    for a in m["args"]:
                        if a["type"] == "new_id" and a["iface"] in self.ifaces and i in self.max:
                            self.max[a["iface"]] = max(self.max.get(a["iface"], 0), self.max[i])

    @staticmethod
    def table(body, fn, val, g):
        """`if i = G_X then v else ... else v`: son kol, adi gecmeyen tek G_'dir; ortak son kol adi gecmeyenlerin hepsidir."""
        m = re.search(r"^implement %s\(\w+\) =\n((?:    .*\n)+)" % fn, body, re.M)
        out = {}
        if not m:
            return out
        for k, v in re.findall(r"if \w+ = (G_\w+) then %s" % val, m.group(1)):
            out[k] = v
        last = re.findall(r"else %s\s*$" % val, m.group(1))
        for k in g:
            if k not in out and last:
                out[k] = last[-1]
        return out

    # ---- istekler
    def requests(self):
        sigs = re.finditer(r"^fun (\w+)((?:\{[^}]*\})+)\(([^)]*(?:\([^)]*\)[^)]*)*)\):<!wrt> (.*?) = \"ext#(\w+)\"",
                           self.code[REQ_S], re.M | re.S)
        seen, body = {}, self.body
        for m in sigs:
            name, args, ret, cname = m.group(1), m.group(3), m.group(4), m.group(5)
            line = "fun %s{" % name
            iface, tail = split_name(self.p, name)
            hit = [(n, r) for n, r in enumerate(self.p[iface]["request"]) if r["name"] == tail] if iface else []
            if not hit:
                self.err("W002", REQ_S, line, "%s: XML'de boyle bir istek yok" % name)
                continue
            opc, req = hit[0]
            seen[name] = req
            got = [tuple(x.strip() for x in a.split(":", 1)) for a in re.split(r",(?![^()]*\))", args)]
            want = [("o", "!Bytes(OUT_CAP)"), ("m", "int(m)"), ("self", "ObjId(K_%s)" % iface)] + self.want_args(req)
            if got != want:
                self.err("W002", REQ_S, line, "%s argumanlari %s, XML %s" % (name, got[2:], want[2:]))
            if cname != "mp_" + name:
                self.err("W002", REQ_S, line, "%s: C adi %s" % (name, cname))
            text = any(a["type"] == "string" or (a["type"] == "new_id" and not a["iface"]) for a in req["args"])
            size = "Grown(m)" if text else "int(m + %d)" % fixed_len(req["args"])
            if ret.strip() != size:
                self.err("W002", REQ_S, line, "%s donusu %s, XML %s" % (name, ret.strip(), size))
            self.request_body(name, opc, req, text)
            if req["since"] > self.max.get(iface, 0):
                self.err("W004", REQ_S, line, "%s surum %d'de eklendi, tavan %d" % (name, req["since"], self.max.get(iface, 0)))
            if not re.search(r"\b%s\(" % name, body):
                self.err("W003", REQ_S, line, "%s kullanilmiyor" % name)
        for name in re.findall(r"^fun (\w+)", self.code[REQ_S], re.M):
            if name not in seen and split_name(self.p, name)[0]:
                self.err("W002", REQ_S, "fun %s" % name, "%s imzasi okunamadi" % name)

    def want_args(self, req):
        out = []
        for a in req["args"]:
            t = a["type"]
            if t == "fd":
                continue
            if t == "new_id" and not a["iface"]:   # turu telde yazilan yeni nesne (wl_registry.bind)
                out += [("interface", "WireStr"), ("version", "Word"), (a["name"], "ObjId(k)")]
            elif t in ("new_id", "object"):
                out.append((a["name"], "%s(K_%s)" % ("OptId" if a["null"] else "ObjId", a["iface"])))
            else:
                out.append((a["name"], {"uint": "Word", "int": "Int32", "string": "WireStr"}.get(t, "?" + t)))
        return out

    def request_body(self, name, opc, req, text):
        d, line = self.code[REQ_D], "implement %s(" % name
        args = self.want_args(req)
        head = "implement %s(%s) =" % (name, ", ".join(["o", "m", "self"] + [a for a, _ in args]))
        m = re.search(re.escape(head) + r"(.*?)(?=^implement |^fn |^fun |\Z)", d, re.M | re.S)
        if not m:
            self.err("W002", REQ_D, line, "%s: `%s` govdesi yok" % (name, head))
            return
        body = re.sub(r"\s+", " ", m.group(1)).strip()
        words = [{"Int32": "word_of_int(%s)", "Word": "%s", "WireStr": "%s"}.get(t, "%s.id") % a for a, t in args]
        if not text:
            want = "put%d(%s)" % (len(words), ", ".join(["o", "m", "self.id", str(opc)] + words))
        else:   # dizge: sabit yerli onek, dizge, kalan sozcukler, en son baslik
            pre = [t for _, t in args].index("WireStr")
            steps = ["val () = wire_put(o, m + %d, %s)" % (HEAD + 4 * i, words[i]) for i in range(pre)]
            steps.append("val e = put_str(o, m + %d, %s)" % (HEAD + 4 * pre, words[pre]))
            rest = words[pre + 1:]
            at = ["e"] + ["e + %d" % (4 * (i + 1)) for i in range(len(rest))]
            steps += ["val () = wire_put(o, %s, %s)" % (at[i], w) for i, w in enumerate(rest)]
            end = at[len(rest)]
            steps.append("val () = put_head(o, m, self.id, %d, %s - m)" % (opc, end))
            want = "let %s in %s end" % (" ".join(steps), end)
        if body != want:
            self.err("W002", REQ_D, line, "%s govdesi `%s`, beklenen `%s`" % (name, body, want))

    # ---- olaylar
    def events(self):
        body = self.code[HANDLER]
        zombie = re.search(r"^implement wl_zombie.*?(?=^implement |^fn |\Z)", body, re.M | re.S)
        for (iface, ev), e in self.used_events.items():
            if e["since"] > self.max.get(iface, 0):
                self.err("W004", PROTO, "#define EV_%s_%s " % (iface, ev),
                         "%s.%s surum %d'de eklendi, tavan %d" % (iface, ev, e["since"], self.max.get(iface, 0)))
        for i in self.ifaces:
            for e in self.p[i]["event"]:
                if e["since"] <= self.max.get(i, 0) and any(a["type"] == "fd" for a in e["args"]):
                    name = "EV_%s_%s" % (i, e["name"])
                    if not (zombie and name in zombie.group(0) and len(re.findall(r"\b%s\b" % name, body)) >= 2):
                        self.err("W005", HANDLER, "implement wl_zombie", "%s dosya tanitici tasir; canli ve yok edilmis nesne icin islenmeli" % name)

    def readers(self):
        for f in BODIES:
            for no, ln in enumerate(code_lines(self.src[f]), 1):
                for m in re.finditer(r"\b(ATI_|ATF_|AT_)\w+", ln):
                    before = ln[:m.start()]   # `s + AT_..._interface`: dizgenin yeri (arg_span)
                    if not before.endswith("%s(r, s, z, " % READERS[m.group(1)]) and not before.endswith("val at = s + "):
                        self.errs.append("W006 %s:%d: %s yalniz %s ile okunur" % (f, no, m.group(0), READERS[m.group(1)]))


def read_sources():
    return {f: open(os.path.join(ROOT, f), encoding="utf-8").read() for f in (PROTO, REQ_S, REQ_D, PURE_S) + BODIES}


SELFTEST = [   # (beklenen kural, dosya, eski, yeni)
    ("W001", PROTO, "#define EV_wl_pointer_button 3", "#define EV_wl_pointer_button 4"),
    ("W001", PROTO, "#define LEN_wl_keyboard_key 24", "#define LEN_wl_keyboard_key 20"),
    ("W001", PROTO, "#define ATF_wl_pointer_motion_surface_x 12", "#define ATI_wl_pointer_motion_surface_x 12"),
    ("W001", PROTO, "#define EN_wl_shm_format_xrgb8888 1u", "#define EN_wl_shm_format_xrgb8888 2u"),
    ("W001", PROTO, "#define BTN_RIGHT 273u", "#define BTN_RIGHT 274u"),
    ("W001", PROTO, "#define DRM_FORMAT_XRGB8888 875713112u", "#define DRM_FORMAT_XRGB8888 875713113u"),
    ("W005", HANDLER, "if opc = EV_zwp_linux_dmabuf_feedback_v1_format_table then with_act(n, m, WaDropFd())",
     "if opc = 0 then with_act(n, m, WaDropFd())"),
    ("W002", REQ_S, "    hotspot_x: Int32,\n    hotspot_y: Int32", "    hotspot_y: Int32,\n    hotspot_x: Int32"),
    ("W002", REQ_D, "= put0(o, m, self.id, 6)", "= put0(o, m, self.id, 7)"),
    ("W002", REQ_D, "    val () = wire_put(o, e, version)\n", "    val () = wire_put(o, e, name)\n"),
    ("W003", PROTO, "#define K_wl_shm 5", "#define K_wl_shm 6"),
    ("W003", PROTO, "#define EV_wl_buffer_release 0", "#define EV_wl_buffer_release 0\n#define EV_wl_surface_enter 0"),
    ("W004", OPEN, "if k = G_SEAT then 8u", "if k = G_SEAT then 99u"),
    ("W004", OPEN, "if k = G_COMPOSITOR then 4u else if k = G_SEAT", "if k = G_COMPOSITOR then 3u else if k = G_SEAT"),
    ("W005", HANDLER, "if opc = EV_wl_keyboard_keymap then with_act(n, m, WaDropFd())", "if opc = 0 then with_act(n, m, WaDropFd())"),
    ("W006", HANDLER, "arg_fixed(r, s, z, ATF_wl_pointer_motion_surface_x)", "arg_int(r, s, z, ATF_wl_pointer_motion_surface_x)"),
]


def selftest(protos, buttons):
    bad = 0
    for rule, f, old, new in SELFTEST:
        src = read_sources()
        if old not in src[f]:
            print("check_wayland selftest: metin yok: %s: %s" % (f, old)); bad += 1
            continue
        src[f] = src[f].replace(old, new, 1)
        if not any(e.startswith(rule) for e in Gate(src, protos, buttons).run()):
            print("check_wayland selftest: ATESLEMEDI %s (%s -> %s)" % (rule, old, new)); bad += 1
    print("check_wayland selftest: %s (%d vaka)" % ("GECTI" if not bad else "BASARISIZ", len(SELFTEST)))
    return bad


def main():
    protos, buttons = load_protocols(), load_buttons()
    if "--selftest" in sys.argv[1:]:
        return 1 if selftest(protos, buttons) else 0
    gate = Gate(read_sources(), protos, buttons)
    errs = gate.run()
    for e in errs:
        print(e)
    print("check_wayland: %d ihlal (%d arayuz, %d sabit)" % (len(errs), len(gate.ifaces), len(gate.defs)))
    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main())
