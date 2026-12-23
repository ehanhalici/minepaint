"""Sahte Wayland bilesimcisi: gercek minepaint ikilisini soketten surer (tests/wayland/e2e.py kullanir).

Protokolu resmi XML'den kendisi cozer (src/win_wl'deki sayilarla ve scripts/check_wayland.py ile ortak kod yoktur) ve istemcinin
HER istegini denetler; her aykirilik `errors` listesine yazilir ve senaryoyu dusurur:
  * nesne canli mi, islem numarasi ve surumu var mi, argumanlar mesaja tam oturuyor mu, nesne arayuzu dogru mu;
  * yeni numara bos mu ve sirada bosluk birakmiyor mu (libwayland bosluklu numarayi reddeder);
  * xdg-shell sirasi: ilk commit goruntusuz, goruntu ancak ack_configure'dan sonra, ack bilinen bir seriye;
  * havuz boyu dosyadan buyuk degil, tampon havuzun icinde;
  * bilesimcideki (birakilmamis) tampona yazilmiyor: birakma aninda icerik commit anindakiyle ayni;
  * hasar bolgesi degisen her pikseli kapsiyor: hasar disinda kalan pikseller onceki kareyle ayni.
"""
import array
import fcntl
import mmap
import os
import select
import socket
import struct
import tempfile
import time
import xml.etree.ElementTree as ET

XML_FILES = ("stable/linux-dmabuf/linux-dmabuf-v1.xml", "stable/xdg-shell/xdg-shell.xml", "stable/tablet/tablet-v2.xml", "stable/viewporter/viewporter.xml",
             "staging/fractional-scale/fractional-scale-v1.xml", "unstable/xdg-decoration/xdg-decoration-unstable-v1.xml")
SERVER_ID0 = 0xff000000
GLOBALS = {"wl_compositor": 6, "wl_shm": 1, "xdg_wm_base": 6, "wl_seat": 9, "wl_output": 4, "zxdg_decoration_manager_v1": 1,
           "wp_viewporter": 1, "wp_fractional_scale_manager_v1": 1, "zwp_tablet_manager_v2": 1}


DRM_XRGB8888, DRM_ARGB8888, MOD_INVALID, MOD_LINEAR = 0x34325258, 0x34325241, (1 << 56) - 1, 0
DMA_BUF_SYNC = 0x40086200          # DMA_BUF_IOCTL_SYNC (linux/dma-buf.h)
SYNC_READ, SYNC_END = 1, 4


def dma_sync(fd, flags):
    fcntl.ioctl(fd, DMA_BUF_SYNC, struct.pack("<Q", SYNC_READ | flags))


class Gone(Exception):
    """Istemci baglantiyi kapatti."""


class Timeout(Exception):
    pass


def load_xml():
    core, prot = os.environ["WAYLAND_XML"], os.environ["WAYLAND_PROTOCOLS"]
    out = {}
    for path in [core] + [os.path.join(prot, f) for f in XML_FILES]:
        for i in ET.parse(path).getroot().iter("interface"):
            msgs = {}
            for kind in ("request", "event"):
                msgs[kind] = [(m.get("name"), int(m.get("since", "1")), m.get("type") == "destructor",
                               [(a.get("name"), a.get("type"), a.get("interface"), a.get("allow-null") == "true")
                                for a in m.findall("arg")]) for m in i.findall(kind)]
            out[i.get("name")] = msgs
    return out


XML = load_xml()


class Obj:
    def __init__(self, oid, iface, ver):
        self.id, self.iface, self.ver, self.dead = oid, iface, ver, False
        self.d = {}


def pad(b):
    return b + b"\0" * (-len(b) % 4)


def fixed(v):
    return int(round(v * 256))


class Compositor:
    def __init__(self, path, globs=None, size=(1000, 600), scale120=0, output_scale=1, deco=2, release="next", configure=True,
                 answer=True, chunk=0, caps=3, node=None, mods=(MOD_LINEAR,), gpu_ver=5, gpu=None):
        self.globs = dict(GLOBALS if globs is None else globs)
        self.size, self.scale120, self.output_scale, self.deco = size, scale120, output_scale, deco
        self.release, self.configure, self.answer, self.chunk, self.caps = release, configure, answer, chunk, caps
        # Ekran karti: node verilirse linux-dmabuf duyurulur. mods: XRGB8888 icin kabul edilen duzenler. gpu: geri bildirimi degistiren
        # islev (senaryolar bozuk/eksik geri bildirim icin kullanir).
        self.node, self.layouts, self.gpu = node, tuple(mods), gpu
        if node and gpu_ver:
            self.globs["zwp_linux_dmabuf_v1"] = gpu_ver
        self.imports, self.import_fail = 0, None
        self.lst = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        # sun_path 108 bayttir; uzun gecici dizinde de baglanabilmek icin dizin taniticisi uzerinden.
        dfd = os.open(os.path.dirname(path), os.O_PATH | os.O_DIRECTORY)
        self.lst.bind("/proc/self/fd/%d/%s" % (dfd, os.path.basename(path)))
        os.close(dfd)
        self.lst.listen(1)
        self.c = None
        self.inb, self.fds, self.objs, self.errors = b"", [], {}, []
        self.high, self.serial, self.sid = 1, 100, SERVER_ID0
        self.free = set()
        self.one = {}          # arayuz -> son nesne (tek ornekli olanlar)
        self.main = None       # xdg_surface rolundeki wl_surface
        self.screen = None     # (w, h, baytlar): bilesimcinin gordugu goruntu
        self.commits, self.held, self.held_peak = 0, [], 0
        self.acks, self.configs = [], {}
        self.frames_while_held = 0
        self.pongs, self.cursors, self.title, self.min_size = [], 0, None, None
        self.t0 = time.monotonic()

    # --- Tel ---
    def err(self, text):
        self.errors.append(text)

    def accept(self, timeout=10):
        self.lst.settimeout(timeout)
        try:
            self.c, _ = self.lst.accept()
        except socket.timeout:
            raise Timeout("istemci baglanmadi")
        self.objs[1] = Obj(1, "wl_display", 1)

    def raw(self, data, fds=()):
        """Baytlari gonderir; chunk > 0 ise mesajlar en cok chunk baytlik parcalarla bolunur."""
        anc = [(socket.SOL_SOCKET, socket.SCM_RIGHTS, array.array("i", fds))] if fds else []
        step = self.chunk or len(data)
        try:
            self.c.setblocking(True)
            for i in range(0, len(data), step):
                part = data[i:i + step]
                n = self.c.sendmsg([part], anc if i == 0 else [])
                if n < len(part):
                    self.c.sendall(part[n:])
                if self.chunk:
                    time.sleep(0.0002)
        except (BrokenPipeError, ConnectionResetError):
            raise Gone()

    def pack(self, o, name, *args):
        k = [m[0] for m in XML[o.iface]["event"]].index(name)
        _, since, _, sig = XML[o.iface]["event"][k]
        assert o.ver >= since, "%s.%s surum %d ister" % (o.iface, name, since)
        body, args = b"", list(args)
        for (_, ty, _, _) in sig:
            if ty == "fd":
                continue
            v = args.pop(0)
            if ty in ("uint", "object", "new_id"):
                body += struct.pack("<I", v.id if isinstance(v, Obj) else v)
            elif ty == "int":
                body += struct.pack("<i", v)
            elif ty == "fixed":
                body += struct.pack("<i", fixed(v))
            elif ty == "string":
                s = v.encode() + b"\0"
                body += struct.pack("<I", len(s)) + pad(s)
            elif ty == "array":
                body += struct.pack("<I", len(v)) + pad(v)
        assert not args
        return struct.pack("<II", o.id, (len(body) + 8) << 16 | k) + body

    def ev(self, o, name, *args, fds=()):
        if o is not None:
            self.raw(self.pack(o, name, *args), fds)

    def next_serial(self):
        self.serial += 1
        return self.serial

    def ms(self):
        return int((time.monotonic() - self.t0) * 1000) + 1000

    def server_obj(self, iface, ver):
        o = Obj(self.sid, iface, ver)
        self.sid += 1
        self.objs[o.id] = o
        return o

    # --- Istekler ---
    def poll(self, timeout):
        """Gelen istekleri isler; istemci kapattiysa Gone."""
        r, _, _ = select.select([self.c], [], [], timeout)
        if not r:
            return
        try:
            data, anc, _, _ = self.c.recvmsg(1 << 16, socket.CMSG_SPACE(64 * 4))
        except ConnectionResetError:
            raise Gone()
        for lvl, ty, d in anc:
            if lvl == socket.SOL_SOCKET and ty == socket.SCM_RIGHTS:
                a = array.array("i")
                a.frombytes(d[:len(d) - len(d) % 4])
                self.fds += list(a)
        if not data:
            if self.inb:
                self.err("yarim istekle kapandi: %d bayt" % len(self.inb))
            raise Gone()
        self.inb += data
        while len(self.inb) >= 8:
            oid, w = struct.unpack_from("<II", self.inb)
            size = w >> 16
            if size < 8 or size % 4:
                self.err("istek boyu %d" % size)
                raise Gone()
            if len(self.inb) < size:
                break
            body, self.inb = self.inb[8:size], self.inb[size:]
            self.request(oid, w & 0xffff, body)

    def new_id(self, oid, iface, ver):
        if not 1 < oid < SERVER_ID0:
            self.err("yeni numara aralik disi: %d" % oid)
        if oid in self.objs:
            self.err("yeni numara %d canli bir nesnenin (%s)" % (oid, self.objs[oid].iface))
        elif oid > self.high + 1:
            self.err("numara boslugu: %d, son %d" % (oid, self.high))
        self.high = max(self.high, oid)
        o = Obj(oid, iface, ver)
        self.objs[oid] = o
        self.one[iface] = o
        return o

    def destroy(self, o):
        o.dead = True
        if self.objs.get(o.id) is o:
            del self.objs[o.id]
        if o.id < SERVER_ID0:
            self.ev(self.objs[1], "delete_id", o.id)

    def request(self, oid, opc, body):
        o = self.objs.get(oid)
        if o is None:
            self.err("olmayan nesneye istek: %d islem %d" % (oid, opc))
            return
        reqs = XML[o.iface]["request"]
        if opc >= len(reqs):
            self.err("%s islem %d yok" % (o.iface, opc))
            return
        name, since, destructor, sig = reqs[opc]
        if since > o.ver:
            self.err("%s.%s surum %d ister, baglanan %d" % (o.iface, name, since, o.ver))
        args, k = [], 0
        try:
            for (an, ty, iface, null) in sig:
                if ty == "fd":
                    args.append(self.fds.pop(0))
                    continue
                if ty == "new_id" and iface is None:
                    n, = struct.unpack_from("<I", body, k)
                    s = body[k + 4:k + 4 + n]
                    k += 4 + (n + 3 & ~3)
                    ver, nid = struct.unpack_from("<II", body, k)
                    k += 8
                    args.append((s[:-1].decode(), ver, nid))
                    continue
                v, = struct.unpack_from("<i" if ty in ("int", "fixed") else "<I", body, k)
                k += 4
                if ty == "string":
                    s = body[k:k + v]
                    if len(s) != v or v == 0 or s[-1] != 0 or 0 in s[:-1]:
                        self.err("%s.%s.%s dizgesi bozuk" % (o.iface, name, an))
                    k += v + 3 & ~3
                    v = s[:-1].decode()
                elif ty == "object":
                    if v == 0 and null:
                        v = None
                    else:
                        t = self.objs.get(v)
                        if t is None or (iface and t.iface != iface):
                            self.err("%s.%s.%s: %d bir %s degil" % (o.iface, name, an, v, iface))
                            return
                        v = t
                elif ty == "new_id":
                    v = self.new_id(v, iface, o.ver)
                args.append(v)
        except (struct.error, IndexError):
            self.err("%s.%s argumanlari eksik" % (o.iface, name))
            return
        if k != len(body):
            self.err("%s.%s boyu %d, argumanlar %d" % (o.iface, name, len(body), k))
        h = getattr(self, "on_%s_%s" % (o.iface, name), None)
        if h:
            h(o, *args)
        if destructor:
            self.destroy(o)

    # --- Cekirdek ---
    def on_wl_display_sync(self, o, cb):
        if self.answer:
            self.ev(cb, "done", self.next_serial())
            self.destroy(cb)

    def on_wl_display_get_registry(self, o, reg):
        if self.answer:
            for n, (iface, ver) in enumerate([("wl_fixes", 1)] + list(self.globs.items()), 1):
                self.ev(reg, "global", n, iface, ver)

    def on_wl_registry_bind(self, o, name, new):
        iface, ver, nid = new
        have = ([("wl_fixes", 1)] + list(self.globs.items()))
        if not (1 <= name <= len(have)) or have[name - 1][0] != iface or not 1 <= ver <= have[name - 1][1]:
            self.err("bind %s surum %d ad %d duyurulmadi" % (iface, ver, name))
        b = self.new_id(nid, iface, ver)
        if iface == "wl_shm":
            self.ev(b, "format", 0)
            self.ev(b, "format", 1)
        elif iface == "wl_seat":
            self.ev(b, "capabilities", self.caps)
            self.ev(b, "name", "seat0")
        elif iface == "wl_output":
            self.ev(b, "geometry", 0, 0, 300, 200, 0, "sahte", "ekran", 0)
            self.ev(b, "mode", 1, 1920, 1080, 60000)
            if ver >= 2:
                self.ev(b, "scale", self.output_scale)
                self.ev(b, "done")

    # --- Ekran karti tamponlari ---
    def table(self):
        """Bicim tablosu: aranan satirlar baska bicimlerin arasina serpilir. Donus: baytlar, kabul edilen satir numaralari."""
        rows, idx = [(DRM_ARGB8888, MOD_LINEAR), (0x20203852, 7)], []
        for m in self.layouts:
            idx.append(len(rows))
            rows += [(DRM_XRGB8888, m), (DRM_ARGB8888, m)]
        rows.append((DRM_XRGB8888, 0x0123456789abcdef))      # tabloda var, hicbir kademede yok: istemci kullanamaz
        return b"".join(struct.pack("<IIQ", f, 0, m) for f, m in rows), idx

    def feedback(self, fb):
        tab, idx = self.table()
        dev = struct.pack("<Q", os.stat(self.node).st_rdev)
        fd = memfile_raw(tab)
        self.ev(fb, "format_table", len(tab), fds=(fd,))
        os.close(fd)
        self.ev(fb, "main_device", dev)
        half = (len(idx) + 1) // 2           # iki kademe
        for part, flags in ((idx[:half], 1), (idx[half:], 0)):
            self.ev(fb, "tranche_target_device", dev)
            self.ev(fb, "tranche_flags", flags)
            self.ev(fb, "tranche_formats", struct.pack("<%dH" % len(part), *part))
            self.ev(fb, "tranche_done")
        self.ev(fb, "done")

    def on_zwp_linux_dmabuf_v1_get_default_feedback(self, o, fb):
        (self.gpu or Compositor.feedback)(self, fb)

    def on_zwp_linux_buffer_params_v1_add(self, o, fd, plane, off, stride, hi, lo):
        if plane != 0 or "fd" in o.d:
            self.err("duzlem %d" % plane)
        if (hi << 32 | lo) not in self.layouts:
            self.err("bildirilmeyen duzen %#x" % (hi << 32 | lo))
        o.d.update(fd=fd, off=off, stride=stride, mod=hi << 32 | lo)

    def on_zwp_linux_buffer_params_v1_create_immed(self, o, b, w, h, fmt, flags):
        fd, off, stride = o.d["fd"], o.d["off"], o.d["stride"]
        size = os.lseek(fd, 0, os.SEEK_END)
        if fmt != DRM_XRGB8888 or flags or w <= 0 or h <= 0 or stride < w * 4 or off + stride * h > size:
            self.err("dma tamponu: bicim %#x bayrak %d %dx%d adim %d yer %d boy %d" % (fmt, flags, w, h, stride, off, size))
        self.imports += 1
        if self.import_fail == self.imports:
            self.ev(o, "failed")
        # Yalniz dogrusal duzen islemciden okunabilir.
        mem = mmap.mmap(fd, size, mmap.MAP_SHARED, mmap.PROT_READ) if o.d["mod"] == MOD_LINEAR else None
        b.d.update(mem=mem, off=off, w=w, h=h, stride=stride, fmt=1, dma=fd)

    # --- Bellek ve yuzey ---
    def on_wl_shm_create_pool(self, o, pool, fd, size):
        have = os.fstat(fd).st_size
        if size <= 0 or have < size:
            self.err("havuz %d bayt, dosya %d" % (size, have))
            size = have
        pool.d["mem"] = mmap.mmap(fd, size, mmap.MAP_SHARED, mmap.PROT_READ) if size > 0 else b""
        os.close(fd)

    def on_wl_shm_pool_create_buffer(self, o, b, off, w, h, stride, fmt):
        if w <= 0 or h <= 0 or stride < w * 4 or off < 0 or off + stride * h > len(o.d["mem"]):
            self.err("tampon havuzun disinda: %d %dx%d adim %d" % (off, w, h, stride))
        if fmt not in (0, 1):
            self.err("duyurulmayan bicim %d" % fmt)
        b.d.update(mem=o.d["mem"], off=off, w=w, h=h, stride=stride, fmt=fmt)

    def on_wl_surface_attach(self, o, b, x, y):
        o.d["attach"] = (b,)
        if (x or y) and o.ver >= 5:
            self.err("attach konumu surum 5'te yasak")

    def on_wl_surface_damage_buffer(self, o, x, y, w, h):
        if w <= 0 or h <= 0:
            self.err("bos hasar %dx%d" % (w, h))
        o.d.setdefault("damage", []).append((x, y, w, h))

    def on_xdg_wm_base_get_xdg_surface(self, o, x, s):
        if s.d.get("role") or s.d.get("attach"):
            self.err("yuzeyin rolu ya da goruntusu zaten var")
        s.d["role"] = "xdg"
        x.d["surface"] = s
        self.main = s

    def on_xdg_wm_base_pong(self, o, serial):
        self.pongs.append(serial)

    def on_xdg_toplevel_set_title(self, o, t):
        self.title = t

    def on_xdg_toplevel_set_min_size(self, o, w, h):
        self.min_size = (w, h)

    def on_xdg_surface_ack_configure(self, o, serial):
        if serial not in self.configs:
            self.err("bilinmeyen configure onaylandi: %d" % serial)
        if self.acks and serial <= self.acks[-1]:
            self.err("eski configure yeniden onaylandi")
        self.acks.append(serial)

    def on_zxdg_toplevel_decoration_v1_set_mode(self, o, mode):
        if mode != 2:
            self.err("sunucu basligi istenmedi: %d" % mode)

    def on_wp_viewport_set_destination(self, o, w, h):
        o.d["dest"] = (w, h)

    def on_wp_viewporter_get_viewport(self, o, v, s):
        s.d["viewport"] = v

    def on_wl_pointer_set_cursor(self, o, serial, s, x, y):
        self.cursors += 1

    def on_zwp_tablet_tool_v2_set_cursor(self, o, serial, s, x, y):
        self.cursors += 1

    def send_configure(self, w, h, states=(4,)):
        """states: 4 = activated."""
        s = self.next_serial()
        self.configs[s] = (w, h)
        if self.deco and self.one.get("zxdg_toplevel_decoration_v1"):
            self.ev(self.one["zxdg_toplevel_decoration_v1"], "configure", self.deco)
        self.ev(self.one["xdg_toplevel"], "configure", w, h, struct.pack("<%dI" % len(states), *states))
        self.ev(self.one["xdg_surface"], "configure", s)
        return s

    def on_wl_surface_commit(self, o):
        att = o.d.pop("attach", None)
        dmg = o.d.pop("damage", [])
        if o is not self.main:
            return
        if not o.d.get("mapped") and att is None:
            if not o.d.get("asked"):
                o.d["asked"] = True
                if self.scale120 and self.one.get("wp_fractional_scale_v1"):
                    self.ev(self.one["wp_fractional_scale_v1"], "preferred_scale", self.scale120)
                if self.configure:
                    self.send_configure(*self.size)
            return
        if att is None or att[0] is None:
            return
        b = att[0]
        if not self.acks:
            self.err("configure onaylanmadan goruntu baglandi")
        if b in [x for x, _ in self.held]:
            self.err("bilesimcideki tampon yeniden baglandi")
        o.d["mapped"] = True
        self.show(b, dmg)
        self.commits += 1
        old, self.held = self.held, self.held + [(b, self.screen[2])]
        self.held_peak = max(self.held_peak, len(self.held))
        if self.release == "now":
            self.release_all()
        elif self.release == "next":
            for x in old:
                self.release_one(x)
            self.held = self.held[-1:]

    def pixels(self, b):
        d = b.d
        if d["mem"] is None:
            return b""
        if "dma" not in d:
            return bytes(d["mem"][d["off"]:d["off"] + d["stride"] * d["h"]])
        dma_sync(d["dma"], 0)
        rows = [d["mem"][d["off"] + j * d["stride"]:d["off"] + j * d["stride"] + d["w"] * 4] for j in range(d["h"])]
        dma_sync(d["dma"], SYNC_END)
        # Ust bayt (X) tanimsizdir: karsilastirma icin 0xff yapilir.
        out = bytearray(b"".join(rows))
        out[3::4] = b"\xff" * (len(out) // 4)
        return bytes(out)

    def show(self, b, dmg):
        w, h, now, st = b.d["w"], b.d["h"], self.pixels(b), b.d["w"] * 4 if "dma" in b.d else b.d["stride"]
        if self.screen and self.screen[:2] == (w, h):
            old = bytearray(self.screen[2])
            for (x, y, dw, dh) in dmg:
                x0, x1 = max(x, 0) * 4, min(x + dw, w) * 4
                for j in range(max(y, 0), min(y + dh, h)):
                    old[j * st + x0:j * st + x1] = now[j * st + x0:j * st + x1]
            if old != now:
                bad = next(j for j in range(h) if old[j * st:j * st + st] != now[j * st:j * st + st])
                self.err("hasar bolgesi eksik: kare %d satir %d, hasar %s" % (self.commits, bad, dmg))
        elif self.screen or not dmg:
            x, y, dw, dh = dmg[0] if dmg else (0, 0, 0, 0)
            if x > 0 or y > 0 or x + dw < w or y + dh < h:
                self.err("yeni boydaki ilk karenin hasari tam degil: %s" % (dmg,))
        self.screen = (w, h, now)

    def release_one(self, held):
        b, was = held
        if not b.dead:
            if self.pixels(b) != was:
                self.err("bilesimcideki tampona yazildi")
            self.ev(b, "release")

    def release_all(self):
        for x in self.held:
            self.release_one(x)
        self.held = []

    # --- Surus ---
    def until(self, cond, what, timeout=10):
        end = time.monotonic() + timeout
        while not cond():
            left = end - time.monotonic()
            if left <= 0:
                raise Timeout(what)
            self.poll(min(left, 0.05))

    def spin(self, sec):
        end = time.monotonic() + sec
        while time.monotonic() < end:
            self.poll(max(0, min(0.02, end - time.monotonic())))

    def settle(self, n=4):
        """Gonderilen olaylar islenip cizilene kadar: n kare."""
        k = self.commits + n
        self.until(lambda: self.commits >= k, "%d kare gelmedi" % n)

    def ready(self):
        self.accept()
        self.until(lambda: self.commits > 0, "ilk kare gelmedi")

    # --- Girdi ---
    def ptr(self, name, *args):
        self.ev(self.one["wl_pointer"], name, *args)

    def enter(self, x, y):
        self.ptr("enter", self.next_serial(), self.main, x, y)
        self.ptr("frame")

    def move(self, x, y):
        self.ptr("motion", self.ms(), x, y)
        self.ptr("frame")

    def button(self, down, code=0x110):
        self.ptr("button", self.next_serial(), self.ms(), code, 1 if down else 0)
        self.ptr("frame")

    def click(self, x, y):
        self.move(x, y)
        self.button(True)
        self.settle(2)
        self.button(False)
        self.settle(2)

    def stroke(self, x, y, dx, dy, n=10):
        self.move(x, y)
        self.button(True)
        for i in range(1, n + 1):
            self.move(x + dx * i, y + dy * i)
            self.spin(0.012)
        self.button(False)
        self.settle()

    def keymap(self, text, fmt=1, size=None):
        fd = text if isinstance(text, int) else memfile(text)
        n = size if size is not None else (0 if isinstance(text, int) else len(text) + 1)
        self.ev(self.one["wl_keyboard"], "keymap", fmt, n, fds=(fd,))
        os.close(fd)

    def kbd_enter(self):
        self.ev(self.one["wl_keyboard"], "enter", self.next_serial(), self.main, b"")
        self.mods(0)

    def mods(self, m, group=0):
        self.ev(self.one["wl_keyboard"], "modifiers", self.next_serial(), m, 0, 0, group)

    def key(self, code, down):
        self.ev(self.one["wl_keyboard"], "key", self.next_serial(), self.ms(), code, 1 if down else 0)

    def tap(self, code, mods=0):
        if mods:
            self.mods(mods)
        self.key(code, True)
        self.key(code, False)
        if mods:
            self.mods(0)
        self.settle()


def memfile(text):
    return memfile_raw(text.encode() + b"\0")


def memfile_raw(data):
    f = tempfile.TemporaryFile()
    f.write(data)
    f.flush()
    fd = os.dup(f.fileno())
    f.close()
    return fd
