#!/usr/bin/env python3
"""Kapi mutasyon taramasi (Faz 9 madde 1): her kapinin HER kural kimligi icin gercek bir kaynak dosyanin KOPYASINA
ihlal enjekte eder, ilgili kapiyi o kopyada kosar ve kapinin o kurali (kimlik + konum) raporladigini dogrular.
Ateslemeyen kural = kapi hatasi; tarama basarisiz olur.

Kullanim (nix-shell icinde; patsopt/clang gereken kapilar icin PATSHOME):
  python3 scripts/gate_mutation.py               tum kapilar
  python3 scripts/gate_mutation.py --gate check_rules [--gate ...]
  python3 scripts/gate_mutation.py --list        kapi basina kural kimlikleri ve vakalar (kosmadan)
  python3 scripts/gate_mutation.py --keep        gecici agaci silme (inceleme icin)

Yontem:
  * Calisma agacina DOKUNULMAZ. src, scripts, tests, cmake, CMakeLists.txt $TMPDIR altinda tek bir kopyaya alinir ve
    kopya bir git deposu yapilir (taban commit = bugunku icerik): G28 / PX39 / PX42 HEAD'e gore farki kopyanin kendi
    HEAD'inden okur. Kapilar kopyadaki betiklerle kosar (ROOT = kopya).
  * Kapi basina: taban kosu (mutasyonsuz cikti), sonra o kapinin TUM vakalari birlikte uygulanir ve kapi BIR kez
    kosar (toplu kosu; check_tailcall her birimi C'ye cevirip clang ile cozdugu icin pahalidir). Vaka, cikti tabanda
    olmayan ve kural kimligiyle baslayan (`[rapor] ` oneki atilir) bir satir icinde vakanin konum capasini (varsayilan
    `dosya:satir`, enjekte edilen satir) tasiyorsa ATES sayilir. Toplu kosuda ateslemeyen vaka tek basina yeniden
    denenir (vakalar arasi etkilesimi ayirmak icin); yine ateslemezse HATA. Kopya her kapidan once `git checkout` +
    `git clean` ile tabana doner.
  * Kapsam denetimi: kural kimlikleri kapi KAYNAGINDAN cikarilir (python ast: rapor cagrilarinin ilk iki
    argumanindaki ya da demetin ilk ogesindeki, `%` bicim dizesinin basindaki ve kural tablolarinin anahtarlarindaki
    kimlikler). Vakasi olmayan kimlik (yeni eklenmis kural) ya da kapida olmayan kimlige vaka HATA'dir.
  * Engelleyici kapilarin toplu kosusu sifirdan farkli cikmalidir (--strict varsayilan); check_paranoid tasarim geregi
    engelleyici degildir (cikis 0), orada yalniz bulgu satiri aranir.
Sure (olculen, MP_GATE_JOBS varsayilan 3): check_rules 14 s, check_modules 1 s, check_ast 32 s, check_c_bindings 3 s,
check_tailcall 138 s (taban + toplu; iki tam C uretimi + clang), check_paranoid 38 s, check_counters 31 s (C004 vakasi
erken ciktigi icin uc vaka tek basina yeniden kosar); toplam ~260 s, tepe RSS ~390 MB.
"""
import ast
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from collections import Counter

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
COPY_ITEMS = ("src", "scripts", "tests", "cmake", "CMakeLists.txt")
ID_RE = re.compile(r"^(?:PX\d+|[RGMBTECKSPWN]\d+[a-z]?)$")

# kapi -> (komut, PATSHOME/clang gerekir mi, engelleyici mi)
GATES = {
    "check_rules": (["python3", "scripts/check_rules.py", "--strict"], False, True),
    "check_modules": (["python3", "scripts/check_modules.py", "--strict"], False, True),
    "check_ast": (["python3", "scripts/check_ast.py", "--strict"], True, True),
    "check_c_bindings": (["python3", "scripts/check_c_bindings.py", "--strict"], True, True),
    "check_tailcall": (["python3", "scripts/check_tailcall.py"], True, True),
    "check_paranoid": (["python3", "scripts/check_paranoid.py", "--all"], True, False),
    "check_counters": (["python3", "scripts/check_counters.py", "--strict"], True, True),
    "check_proof_coverage": (["python3", "scripts/check_proof_coverage.py"], False, True),
    "check_posix": (["python3", "scripts/check_posix.py"], False, True),
    "check_win32": (["python3", "scripts/check_win32.py"], False, True),
    "check_settings": (["python3", "scripts/check_settings.py"], False, True),
    "check_wayland": (["python3", "scripts/check_wayland.py"], True, True),
}

# Vaka: (kapi, kural, duzenlemeler, capa). Duzenleme: ("a", yol, metin) dosya sonuna satir(lar) ekler; ("r", yol, eski,
# yeni) dosyadaki ilk `eski` metnini degistirir; ("n", yol, metin) yeni dosya. Capa None ise `yol:L` (ilk duzenlemenin
# satiri); capada {L} / {L1} / {L2} = ilk duzenlemenin satiri (+1, +2); `re:` oneki duzenli ifade.
U, C, D, B = "src/ui/", "src/canvas/", "src/draw_engine/", "src/brushes/"
WL = "src/win_wl/"
CASES = [
    # ---------------------------------------------------------------- check_rules (metin kapisi)
    ("check_rules", "R1", [("a", U + "layout.dats", 'val zz_r1: int = $extfcall(int, "abs", 1)')], None),
    ("check_rules", "R2", [("a", U + "palette.dats", "assume ZzR2 = int")], None),
    ("check_rules", "R3", [("a", U + "scene.dats", "praxi zz_r3(): void")], None),
    ("check_rules", "R4", [("a", U + "session.dats", "val zz_r4 = mp_id_ptr")], None),
    ("check_rules", "R5", [("a", U + "sidebar_state.dats", "fun zz_r5(x: int): int = zz_r5(x)")], None),
    ("check_rules", "R6", [("a", U + "slider_id.dats", "fn zz_r6(x: int): int = case- x of 0 => 1")], None),
    ("check_rules", "R7", [("a", U + "state.dats", "val zz_r7 = Some(1)")], None),
    ("check_rules", "R8", [("a", U + "widgets.dats", "val zz_r8 = airlock_alloc")], None),
    ("check_rules", "R9", [("a", C + "canvas.dats", "extern fun glZzR9(x: int): void")], None),
    ("check_rules", "R10", [("a", C + "dab_driver.dats", "val zz_r10 = malloc(8)")], None),
    ("check_rules", "R11", [("a", C + "dab_pure.dats", "extern fun XZzR11(x: int): int")], None),
    ("check_rules", "R13", [("a", C + "dab_surface.dats", "val zz_r13 = text_of(0)")], None),
    ("check_rules", "R14", [("a", C + "history_pure.dats", "val zz_r14 = XOpenDisplay(0)")], None),
    ("check_rules", "R15", [("a", C + "layer.dats", "fn zz_r15(x: int): int = case+ x of | 0 => 1 | _ => 2")], None),
    ("check_rules", "R16", [("n", C + "zz_r16.c", "int zz_r16(void) { for (;;) {} }")], None),
    ("check_rules", "R18", [("a", C + "stroke_pure.dats", "prval zz_r18 = EFF_CONN()")], None),
    ("check_rules", "R19", [("a", C + "stroke_queue.dats",
                             'extern fun zz_r19{n:int}(t: !Text(n)): int = "mac#zz_r19"')], None),
    ("check_rules", "G01", [("a", C + "tile_pure.dats", "val zz_g01 = $UN.cast{int}(0)")], None),
    ("check_rules", "G02", [("a", C + "view_pure.dats", "val zz_g02 = castvwtp0{int}(0)")], None),
    ("check_rules", "G03", [("a", D + "brush_settings.dats", "assume ZzG03 = int")], None),
    ("check_rules", "G03f", [("r", "src/sys/nzfloat.dats", "| FL_m1_8() => ~1.8f", "| FL_m1_8() => ~1.9f")], None),
    ("check_rules", "G03d", [("a", D + "color.dats", "val zz_g03d = 1.0f / 3.0f")], None),
    ("check_rules", "G04", [("a", D + "draw_engine.dats", "val zz_g04 = g1ofg0(0)")], None),
    ("check_rules", "G05", [("a", D + "helpers.dats", "fn zz_g05(x: int): int = case x of 0 => 1")], None),
    ("check_rules", "G05b", [("a", D + "input_id.dats",
                              "fn zz_g05b(x: zz): int = case+ x of\n    | A() => 1\n    | v => 2")], "{p}:{L2}"),
    ("check_rules", "G06", [("a", D + "mapping.dats", "val zz_g06 = $effmask_all(0)")], None),
    ("check_rules", "G06b", [("a", D + "rng.dats", 'val zz_g06b = $extval(int, "1")')], None),
    ("check_rules", "G08", [("a", D + "setting_id.dats", "datatype zz_g08 = ZZG08 of int")], None),
    ("check_rules", "G11", [("a", D + "state_id.dats",
                             "fun zz_g11a(x: int): int = zz_g11b(x)\nand zz_g11b(x: int): int = zz_g11a(x)")], None),
    ("check_rules", "G12", [("a", D + "brush.dats", "fun zz_g12 .<>. (x: int): int = 1 + zz_g12(x)")], None),
    ("check_rules", "G13", [("a", B + "catalog.dats", "val zz_g13 = airlock_below(0)")], None),
    ("check_rules", "G14b", [("a", B + "classic.dats", "val zz_g14b = imax(0, 1)")], None),
    ("check_rules", "G14c", [("a", B + "deevad.dats", 'val zz_g14c = "status=rejected x=1"')], None),
    ("check_rules", "G15", [("a", U + "palette.sats", "fun zz_g15(x: int): int")], None),
    ("check_rules", "G16", [("a", B + "dieterle.dats", 'extern fun zz_g16(x: int): int = "mac#zz_g16"')], None),
    ("check_rules", "G17", [("n", B + "zz_g17.h", "/* zz */")], None),
    ("check_rules", "G18f", [("a", B + "experimental.dats", 'fn zz_g18f(t: int): int = mp_snprintf_i(t, 8, "%f", 1)')],
     None),
    ("check_rules", "G26", [("a", B + "favorites.dats", "val _ = zz_g26(1)")], None),
    ("check_rules", "G31", [("a", B + "kaerhon.dats", "val zz_g31 = c_memcpy")], None),
    ("check_rules", "G32", [("a", "src/sys/fs_io.sats", 'fun zz_g32(n: int): ptr = "ext#text_new"')], None),
    ("check_rules", "G33", [("a", U + "scene.dats", 'val zz_g33 = "MERHABA"')], None),
    ("check_rules", "G35", [("a", C + "layer.dats", "val zz_g35 = glBlendFunc")], None),
    ("check_rules", "G34", [("a", U + "text_art.list", "label\tZzG34\t12\tZZ")], "src/ui/text_art.dats:5"),
    ("check_rules", "G28", [("r", "scripts/check_rules.py", '\nEXT_BOUNDARY = (\n',
                             '\nEXT_BOUNDARY = (\n    "src/zz/g28.dats",\n')], "re:EXT_BOUNDARY .*zz/g28\\.dats"),
    ("check_rules", "G28r", [("a", "scripts/rules.toml", "[ratchet.G14c]"),
                             ("a", B + "ramon.dats", 'val zz_g28r = "status=rejected y=2"')],
     "G28r src/brushes/ramon.dats: G14c"),
    ("check_rules", "G28s", [("r", "scripts/check_rules.py", '\nNONTERM_ALLOWED = (\n',
                              '\nNONTERM_ALLOWED = (\n    "src/zz/g28s.dats:zz",\n')], "g28s.dats:zz"),
    # ---------------------------------------------------------------- check_posix
    ("check_posix", "P001", [("a", "src/sys/libc.sats", 'fun zz_p001(s: ptr, t: ptr): ptr = "mac#strcasestr"')], None),
    ("check_posix", "P002", [("r", "scripts/check_posix.py", '\nPOSIX_API = {\n', '\nPOSIX_API = {\n    "zz_p002": "x",\n')],
     "zz_p002"),
    ("check_posix", "P005", [("a", "src/sys/libc.dats", 'extern fun zz_p005(x: int): int = "mac#fsync"')], None),
    ("check_posix", "P003", [("a", "cmake/c_sysflags.txt", "-D_GNU_SOURCE")], None),
    # ---------------------------------------------------------------- check_win32
    ("check_win32", "N001", [("a", "src/win_win32/win32.sats", 'fun zz_n001(x: int): int = "mac#NtDelayExecution"')], None),
    ("check_win32", "N002", [("r", "scripts/check_win32.py", '\nWIN32_API = {\n', '\nWIN32_API = {\n    "ZzN002": "x",\n')], "ZzN002"),
    # ---------------------------------------------------------------- check_modules
    ("check_modules", "M001", [("a", U + "palette.dats", 'staload "canvas/tile_pure.dats"')], None),
    ("check_modules", "M002", [("a", C + "view_pure.dats", "implement pal_get(i, c, u) = 0.0f")], None),
    ("check_modules", "M003", [("a", C + "tile_pure.dats", "extern fun pal_get(x: int): int")], None),
    ("check_modules", "M004", [("a", "tests/ui/layout_test.dats", 'staload "canvas/canvas.dats"')], None),
    ("check_modules", "M005", [("a", U + "layout.dats", 'staload "sys/fs_io.sats"')], None),
    ("check_modules", "M006", [("a", U + "scene.dats", "val zz_m006 = env_open()")], None),
    ("check_modules", "M007", [("a", D + "color.dats", 'staload "gfx/gfx.sats"')], None),
    ("check_modules", "M005", [("a", "src/sys/ret.dats", 'staload "os_posix/posix.sats"')], None),
    ("check_modules", "M008", [("a", C + "dab_pure.dats", 'staload "sys/log_io.sats"')], None),
    ("check_modules", "M008s", [("a", "src/sys/libc.dats", "fn zz_m008s(clk: !CLOCK_IO | x: int): int = x + 1")], None),
    ("check_modules", "M009", [("a", "src/window/effects.dats", "fn zz_m009(cio: !CONN_IO | r: int): void = if r = 0 then ()")],
     None),
    # ---------------------------------------------------------------- check_ast (patsopt --jsonize-2; ad cozumlenebilmeli)
    ("check_ast", "G01", [("a", U + "layout.dats", 'staload UNZZ = "prelude/SATS/unsafe.sats"')], None),
    ("check_ast", "G02", [("a", U + "palette.dats", "extern castfn zz_ag02(x: int): bool")], None),
    ("check_ast", "G03", [("a", U + "palette.dats", "assume NzF(s:int) = float")], None),
    ("check_ast", "G04", [("a", U + "session.dats", "val zz_ag04 = g1ofg0(0)")], None),
    ("check_ast", "G05", [("a", U + "sidebar_state.dats", "fn zz_ag05(x: int): int = case x of 0 => 1")], None),
    ("check_ast", "G06", [("a", U + "slider_id.dats", "exception ZzAG06 of ()")], None),
    ("check_ast", "G06b", [("a", U + "state.dats", 'val zz_ag06b: int = $extval(int, "1")')], None),
    ("check_ast", "G11", [("a", U + "widgets.dats", "fun zz_ag11(x: int): int = zz_ag11(x)")], None),
    ("check_ast", "G11x", [("a", C + "tile_pure.dats", "extern fun zz_ag11x(x: int): int\nimplement zz_ag11x(x) = zz_ag11x(x)")],
     "{p}:{L1}"),
    ("check_ast", "G19", [("a", C + "stroke_pure.dats", '#include "zz_ag19.inc"')], "src/canvas/stroke_pure.dats:1"),
    ("check_ast", "E01", [("a", D + "color.dats", "fn zz_ae01(x: int): int = x")], None),
    ("check_ast", "R1", [("a", C + "canvas.dats", "%{\nint zz_ar1;\n%}")], None),
    ("check_ast", "R3", [("a", C + "dab_driver.dats", "extern prfun zz_ar3(): void")], None),
    ("check_ast", "R4", [("a", C + "dab_pure.dats", "extern fun mp_id_ptr(): int")], None),
    ("check_ast", "R7", [("a", C + "dab_surface.dats", "val zz_ar7 = Some(1)")], None),
    ("check_ast", "R8", [("a", C + "history_pure.dats", "extern fun airlock_zz_n(): int")], None),
    ("check_ast", "R9", [("a", C + "layer.dats", "extern fun glZzAR9(): int")], None),
    ("check_ast", "R10", [("a", C + "stroke_queue.dats", "extern fun memset(): int")], None),
    ("check_ast", "R11", [("a", C + "view_pure.dats", "extern fun XZzAR11(): int")], None),
    ("check_ast", "R13", [("a", D + "brush.dats", "extern fun dpy_of(): int")], None),
    ("check_ast", "R14", [("a", D + "brush_settings.dats", "extern fun XCloseDisplay(): int")], None),
    ("check_ast", "R15", [("a", D + "draw_engine.dats", "fn zz_ar15(x: int): int = case+ x of | 0 => 1 | (_) => 2")], None),
    ("check_ast", "R18", [("a", D + "helpers.dats", "extern fun cap_burn(): int")], None),
    ("check_ast", "G05b", [("a", D + "input_id.dats",
                            "fn zz_ag05b(x: int, y: int): int = case+ (x, y) of | (0, q) => q | (p, q) => p")], None),
    ("check_ast", "G08", [("a", D + "mapping.dats", "datatype zz_ag08 = ZZAG08 of int")], None),
    ("check_ast", "G13", [("a", D + "rng.dats", "extern fun airlock_below(x: int): int\nval zz_ag13 = airlock_below(0)")],
     "{p}:{L1}"),
    ("check_ast", "G15", [("a", U + "palette.sats", "fun zz_ag15(x: int): int")], None),
    ("check_ast", "G16", [("a", D + "setting_id.dats", 'extern fun zz_ag16(x: int): int = "mac#zz_ag16"')], None),
    ("check_ast", "G26", [("a", D + "state_id.dats", "val _ = 1")], None),
    ("check_ast", "G31", [("a", B + "catalog.dats", "extern fun c_memcpy(): int")], None),
    # ---------------------------------------------------------------- check_c_bindings (clang sonda birimi)
    ("check_c_bindings", "B001", [("a", "src/sys/libc.sats", 'fun zz_b001(x: int): int = "mac#zz_b001_yok"')], None),
    ("check_c_bindings", "B002", [("a", "src/sys/fs_io.sats", 'fun zz_b002(x: double): int = "mac#isnan"')], None),
    ("check_c_bindings", "B003", [("a", "src/win_x11/x_io.sats", 'fun zz_b003(x: double, y: double): double = "mac#sqrt"')],
     None),
    ("check_c_bindings", "B004", [("a", "src/gfx_gl/gl_io.sats", 'fun zz_b004(x: ptr): double = "mac#sqrt"')], None),
    ("check_c_bindings", "B005", [("a", "src/surf_gl_x11/glx.sats", 'fun zz_b005(x: float): double = "mac#sqrt"')], None),
    ("check_c_bindings", "B006", [("a", "src/sys/airlock.sats", 'fun zz_b006(x: zz_tip_yok): double = "mac#sqrt"')], None),
    ("check_c_bindings", "B007", [("a", "src/sys/libc.dats", 'val zz_b007 = $extval(int(3), "4")')], None),
    ("check_c_bindings", "B008", [("a", "src/win_x11/x11_window.dats",
                                   'typedef zz_b008 = $extype_struct "struct timeval" of { tv_sec = float }')], None),
    ("check_c_bindings", "B009", [("a", "src/sys/fs_io.sats", 'fun zz_b009(x: double):<> double = "mac#sqrt"')], None),
    ("check_c_bindings", "B010", [("a", "src/sys/fs_io.sats", 'fun zz_b010(d: ptr, s: ptr, n: size_t): ptr = "mac#memcpy"')],
     None),
    # ---------------------------------------------------------------- check_tailcall (uretilen C; birim tip denetiminden gecmeli)
    ("check_tailcall", "T001", [("a", U + "layout.dats",
                                 "fun zz_t001(x: bool): bool = if x then ~zz_t001(~x) else true")],
     "re:T001 src/ui/layout\\.dats:\\S*zz_t001"),
    ("check_tailcall", "T002", [("a", U + "palette.dats", 'val zz_t002: int = "x"')], "T002 src/ui/palette.dats: C"),
    ("check_tailcall", "T003", [("a", U + "scene.dats", "fn zz_t003(x: int): int = g0int_add_int(x, 1)")], None),
    ("check_tailcall", "T003u", [("a", U + "scene.dats", "fn zz_t003u(x: uint): uint = g0uint_add_uint(x, 1u)")],
     "re:T003u src/ui/scene\\.dats"),
    ("check_tailcall", "T008", [("r", "scripts/check_tailcall.py", '"debug": 78592', '"debug": 1024')],
     "re:T008 src/main\\.dats:main \\[debug\\]"),
    ("check_tailcall", "T009", [("r", "scripts/check_tailcall.py", '    "src/sys/libc.dats:text_new":',
                                 '    "src/sys/libc.dats:text_yok":')], "re:T009 src/sys/libc\\.dats:text_new"),
    ("check_tailcall", "T010", [("a", "CMakeLists.txt", "target_link_libraries(minepaint Threads::Threads)")],
     "re:T010 CMakeLists\\.txt"),
    ("check_tailcall", "T011", [("a", "src/sys/libc.dats",
                                 'extern fun zz_alarm(s: uint): uint = "mac#alarm"\nfn zz_t011(): uint = zz_alarm(1u)')],
     "re:T011 .*alarm"),
    ("check_tailcall", "T012", [("a", "CMakeLists.txt", 'set(ZZ_T012 "-ffast-math")')], "re:T012 CMakeLists\\.txt"),
    ("check_tailcall", "T004", [("a", U + "session.dats",
                                 "fn zz_t004(x: float, y: float): float = g0float_div_float(x, y)")], None),
    ("check_tailcall", "T005", [("a", U + "palette.dats", "assume NzF(s:int) = float")], "re:T005 NzF:.*src/ui/palette\\.dats"),
    ("check_tailcall", "T006", [("r", "src/window/events.dats", "    val more = step_frame(mio, gio, clk, cio, logio | r)\n",
                                 "    val more = step_frame(mio, gio, clk, cio, logio | r) val zzref = ref_make_elt<int>(0)\n")],
     "src/window/events.dats:app_step: kok tahsis"),
    # ---------------------------------------------------------------- check_paranoid (--all; engelleyici degil)
    ("check_paranoid", "PX00", [("a", "src/window/events.dats", 'val zz_px00: int = $extval(int, "1")')], None),
    ("check_paranoid", "PX02", [("a", U + "layout.dats", "praxi zz_px02(): void")], None),
    ("check_paranoid", "PX03", [("a", U + "palette.dats", "assume ZzPX03 = int")], None),
    ("check_paranoid", "PX05", [("a", U + "scene.dats", "val zz_px05 = g0float2int_float_int(1.0f)")], None),
    ("check_paranoid", "PX13", [("a", U + "session.dats", "val zz_px13 = anth_require(1)")], None),
    ("check_paranoid", "PX14", [("a", U + "sidebar_state.dats", "val zz_px14 = imax(0, 1)")], None),
    ("check_paranoid", "PX17", [("a", U + "slider_id.dats", "val _ = zz_px17(1)")], None),
    ("check_paranoid", "PX21", [("a", U + "palette.sats", "fun zz_px21(x: int): bool")], None),
    ("check_paranoid", "PX24", [("a", U + "state.dats", "fn zz_px24(a: int, b: int): int = a / b")], None),
    ("check_paranoid", "PX27", [("a", U + "widgets.dats", "val zz_px27 = lam (x: int): int => x")], None),
    ("check_paranoid", "PX28", [("a", C + "canvas.dats", "val zz_px28 = ref<int>(0)")], None),
    ("check_paranoid", "PX30", [("a", C + "dab_driver.dats", "extern fun zz_px30(x: int): int")], None),
    ("check_paranoid", "PX33", [("n", C + "zz_px33.c", "int zz_px33(int *p) { return *(p + 1); }")], None),
    ("check_paranoid", "PX36", [("a", C + "dab_pure.dats", "val () = free@(zz_px36)")], None),
    ("check_paranoid", "PX37", [("a", C + "tile_pure.sats", "fun zz_px37(p: ptr): bool")], None),
    ("check_paranoid", "PX38", [("a", C + "history_pure.dats", "fn zz_px38(x: int): int = if x > 3 then x else 0")], None),
    ("check_paranoid", "PX39", [("a", C + "layer.dats", "val zz_px39 = imax(0, 1)")], "src/canvas/layer.dats:1 "),
    ("check_paranoid", "PX41", [("r", "tests/negative/app_forge.dats", "// beklenen:", "// beklendi:")],
     "tests/negative/app_forge.dats:1 "),
    ("check_paranoid", "PX42", [("a", "scripts/check_modules.py", "# zz_px42")], "scripts/check_modules.py:1 "),
    ("check_paranoid", "PX43", [("a", C + "stroke_pure.dats", "// TODO zz_px43")], None),
    ("check_paranoid", "PX46", [("a", C + "stroke_queue.dats",
                                 "fn zz_px46(a: int, b: int, c: int): int = "
                                 "if a > 0 then (if b > 0 then (if c > 0 then 1 else 2) else 3) else 4")], None),
    ("check_paranoid", "PX47", [("a", C + "view_pure.dats", "fn zz_px47(f: bool): int = if f then 1 else 2")], None),
    ("check_paranoid", "PX48", [("a", D + "brush.dats",
                                 "fn zz_px48(x: int): int = let\n" + "".join("    val v%d = x\n" % i for i in range(62))
                                 + "in x end")], None),
    # ---------------------------------------------------------------- check_counters (taban scripts/counters.toml)
    ("check_counters", "C001", [("a", U + "layout.dats", "fn zz_c001(f: bool): int = 1")], "C001 ui.bool_bayrak:"),
    ("check_counters", "C002", [("r", "scripts/counters.toml", "[sayac.app]\netki_cagrisi = 0",
                                 "[sayac.app]\netki_cagrisi = 1")], "C002 app.etki_cagrisi: 0 < taban 1"),
    # bolum basindan sabit: sonradan eklenen sayaclar (if_derinligi, kopya_pencere ...) vakayi bozmaz
    ("check_counters", "C003", [("r", "scripts/counters.toml", "[sayac.main]\netki_cagrisi = 0\nkanitsiz_aritmetik = 0\ncast_airlock = 0\nolamaz_dali = 0\nbool_bayrak = 0\nyakit = 0", "[sayac.main]\netki_cagrisi = 0\nkanitsiz_aritmetik = 0\ncast_airlock = 0\nolamaz_dali = 0\nbool_bayrak = 0\nyakit = 2")],
     "main.yakit: taban HEAD'e gore buyudu 0 -> 2"),
    ("check_counters", "C004", [("a", U + "palette.dats", 'val zz_c004: int = "x"')], "C004 src/ui/palette.dats: patsopt"),
    # ---------------------------------------------------------------- check_settings (ayar/girdi destek tablosu)
    ("check_settings", "S001", [("r", "scripts/check_settings.py", '    "opaque": ("okunur", ""),',
                                 '    "zz_s001": ("okunur", ""),\n    "opaque": ("okunur", ""),')],
     "re:S001 scripts/check_settings.py:\\d+: tablo satiri zz_s001"),
    ("check_settings", "S002", [("r", D + "brush.dats", "unitf_clamp(val_of(b, SetHardness(), bs))", "unitf_clamp(0.5f)")],
     "re:S002 .*hardness tabloda okunur"),
    ("check_settings", "S003", [("a", D + "brush.dats", "val zz_s003 = SetLockAlpha()")], None),
    ("check_settings", "S004", [("r", "scripts/check_settings.py", '    "tracking_noise": ("eksik", "E8: izleme gurultusu yok"),',
                                 '    "tracking_noise": ("yok", ""),')], "re:S004 src/brushes/.*tracking_noise"),
    ("check_settings", "S005", [("r", U + "sidebar_state.dats", "SetSlowTracking(), @(FL_0(), FL_10())",
                                 "SetLockAlpha(), @(FL_0(), FL_10())")], None),
    ("check_settings", "S006", [("r", D + "brush.dats", "f.speed1, f.speed2,", "f.speed2, f.speed1,")],
     "re:S006 src/draw_engine/brush.dats:\\d+: girdi dizisi"),
    ("check_settings", "S007", [("r", "scripts/check_settings.py", '    "attackangle": "E4: vurus yonune bagli",\n', "")],
     "re:S007 src/draw_engine/brush.dats:\\d+: notr girdi attackangle"),
    # ---------------------------------------------------------------- check_wayland (protokol sayilari resmi XML'e karsi)
    ("check_wayland", "W001", [("r", WL + "proto_pure.sats", "#define EV_wl_pointer_button 3", "#define EV_wl_pointer_button 4")], None),
    ("check_wayland", "W002", [("r", WL + "req_pure.dats", "implement wl_surface_commit(o, m, self) = put0(o, m, self.id, 6)",
                                "implement wl_surface_commit(o, m, self) = put0(o, m, self.id, 7)")], None),
    ("check_wayland", "W003", [("a", WL + "proto_pure.sats", "#define EV_wl_surface_enter 0")], None),
    ("check_wayland", "W004", [("r", WL + "open_pure.dats", "if k = G_SEAT then 8u", "if k = G_SEAT then 99u")],
     "re:W004 src/win_wl/open_pure.dats:\\d+: G_SEAT"),
    ("check_wayland", "W005", [("r", WL + "handler_pure.dats", "if opc = EV_wl_keyboard_keymap then with_act(n, m, WaDropFd())",
                                "if opc = 0 then with_act(n, m, WaDropFd())")], "re:W005 .*EV_wl_keyboard_keymap"),
    ("check_wayland", "W006", [("r", WL + "handler_pure.dats", "arg_fixed(r, s, z, ATF_wl_pointer_motion_surface_x)",
                                "arg_int(r, s, z, ATF_wl_pointer_motion_surface_x)")], None),
    # ---------------------------------------------------------------- check_proof_coverage (tip/ispat koprusu)
    ("check_proof_coverage", "K001", [("r", "tests/proofs/proofs.list", "|g_posf_lit|", "|g_posf_lit_yok|")],
     "K001 tests/proofs/proofs.list: posf_lit"),
    # uretilmis kosumda elle yanlis / eksik sinif: K002 ureticiden bagimsiz ayristiriciyla yakalar (K004 de ates eder)
    ("check_proof_coverage", "K002", [("r", "tests/proofs/gen_class_nzfloat.c", 'MP_CHECK(inv_unit(r), "unitf_clamp:',
                                       'MP_CHECK(inv_pos(r), "unitf_clamp:')],
     r"re:K002 tests/proofs/gen_class_nzfloat.c:\d+ g_unitf_clamp: .*yanlis sinif iddiasi"),
    ("check_proof_coverage", "K002", [("r", "tests/proofs/gen_class_nzfloat.c", 'MP_CHECK(inv_nn(r), "nnf_abs:',
                                       'MP_CHECK(!f_isnan(r) || 1, "nnf_abs:')],
     r"re:K002 tests/proofs/gen_class_nzfloat.c:\d+ g_nnf_abs: .*hic sinif iddiasi yok"),
    # tazelik: .sats imzasi degisti (arguman sinifi zayifladi), kosum yeniden uretilmedi (satir 2: kaynak sha256)
    ("check_proof_coverage", "K004", [("r", "src/sys/fmath.sats", "fun powf_unit(b: UnitF, e: UnitF):<> UnitF",
                                       "fun powf_unit(b: NnF, e: UnitF):<> UnitF")],
     "K004 tests/proofs/gen_class_fmath.c:2:"),
    # tazelik: uretilmis proofs.list satiri elle zayiflatildi (varsayilan denetim kaldirildi)
    ("check_proof_coverage", "K004", [("r", "tests/proofs/proofs.list", "|g_posf_cap|src/sys/fmath.dats||",
                                       "|g_posf_cap|src/sys/fmath.dats|-no:--float-div-by-zero-check|")], None),
    ("check_proof_coverage", "K003", [("r", "scripts/check_proof_coverage.py", "EXCEPTIONS = {}",
                                       'EXCEPTIONS = {"zz_k003": "gerekce"}')],
     "K003 scripts/check_proof_coverage.py: EXCEPTIONS bayat satir zz_k003"),
    ("check_paranoid", "PX49", [("a", "src/window/effects.dats", 'val () = log_info(zz | "serbest metin")')], None),
]


# ---------------------------------------------------------------- kural kimlikleri (kapsam denetimi)

def gate_ids(path):
    """Kapi kaynagindaki kural kimlikleri: rapor cagrilarinin ilk iki argumani (ya da demetin ilk ogesi), `%`
    bicim dizesinin ilk sozcugu, sozluk anahtarlari (RULE_MODE, EXPLAIN, ...)."""
    tree = ast.parse(open(path, encoding="utf-8").read())
    ids = set()

    def lead(node):
        if isinstance(node, ast.BinOp) and isinstance(node.op, ast.Mod):
            node = node.left
        if isinstance(node, ast.Constant) and isinstance(node.value, str):
            tok = node.value.split(" ")[0].rstrip(":")
            if ID_RE.match(tok):
                ids.add(tok)
        elif isinstance(node, ast.Tuple) and node.elts:
            lead(node.elts[0])
    for n in ast.walk(tree):
        if isinstance(n, ast.Call):
            for a in n.args[:2]:
                lead(a)
        elif isinstance(n, ast.Dict):
            for k in n.keys:
                if isinstance(k, ast.Constant) and isinstance(k.value, str) and ID_RE.match(k.value):
                    ids.add(k.value)
    return ids


# Kaynak agacinda mutasyonla sinanamayan kurallar (derlenmis ikili ister): kapinin kendi --selftest'i GERCEK bir ihlalli
# ikiliyle sinar (verify.sh her kosuda calistirir). Bayat satir KAPSAM hatasidir.
SELFTEST_RULES = {("check_posix", "P004"): "ikili sembol denetimi (--binary); check_posix.py --selftest clang ile derler",
                  ("check_win32", "N003"): ".exe'nin ice aktarmalari (--binary); check_win32.py --selftest iki yonu de sinar"}


def coverage(gates):
    errs = []
    for g in gates:
        want = gate_ids(os.path.join(ROOT, "scripts", g + ".py"))
        have = {c[1] for c in CASES if c[0] == g}
        exempt = {r for (gg, r) in SELFTEST_RULES if gg == g}
        for r in sorted(exempt - (want - have)):
            errs.append("KAPSAM %s %s: SELFTEST_RULES bayat satir" % (g, r))
        for r in sorted(want - have - exempt):
            errs.append("KAPSAM %s %s: kural kimligi icin mutasyon vakasi yok (yeni kurala vaka ekleyin)" % (g, r))
        for r in sorted(have - want):
            errs.append("KAPSAM %s %s: vaka var ama kapi bu kimligi uretmiyor" % (g, r))
    return errs


# ---------------------------------------------------------------- kopya agac

def sh(cmd, cwd, env=None, check=True):
    r = subprocess.run(cmd, cwd=cwd, env=env, capture_output=True, text=True)
    if check and r.returncode != 0:
        raise SystemExit("gate_mutation: %s basarisiz: %s" % (" ".join(cmd), (r.stdout + r.stderr)[-800:]))
    return r


def make_copy(work):
    tree = os.path.join(work, "tree")
    os.makedirs(tree)
    for it in COPY_ITEMS:
        src = os.path.join(ROOT, it)
        if os.path.isdir(src):
            shutil.copytree(src, os.path.join(tree, it), ignore=shutil.ignore_patterns("__pycache__"))
        elif os.path.exists(src):
            shutil.copy2(src, os.path.join(tree, it))
    git = ["git", "-c", "user.name=gate_mutation", "-c", "user.email=gate_mutation@localhost", "-c", "commit.gpgsign=false"]
    sh(git + ["init", "-q"], tree)
    sh(git + ["add", "-A", "-f"], tree)
    sh(git + ["commit", "-q", "-m", "taban"], tree)
    return tree


def reset(tree):
    sh(["git", "checkout", "-q", "--", "."], tree)
    sh(["git", "clean", "-fdqx"], tree)


def apply_case(tree, case):
    """Duzenlemeleri uygular; capayi (somut) doner."""
    _, rule, edits, anchor = case
    first = None
    for e in edits:
        path = os.path.join(tree, e[1])
        if e[0] == "n":
            with open(path, "w") as fh:
                fh.write(e[2] + "\n")
            line = 1
        else:
            with open(path, encoding="utf-8") as fh:
                text = fh.read()
            if e[0] == "a":
                if text and not text.endswith("\n"):
                    text += "\n"
                line = text.count("\n") + 1
                text += e[2] + "\n"
            else:
                k = text.find(e[2])
                if k < 0:
                    raise SystemExit("gate_mutation: %s %s: degistirilecek metin %r yok (kaynak degisti?)" % (rule, e[1], e[2]))
                line = text.count("\n", 0, k) + 1 + (1 if e[2].startswith("\n") else 0)
                text = text[:k] + e[3] + text[k + len(e[2]):]
            with open(path, "w", encoding="utf-8") as fh:
                fh.write(text)
        if first is None:
            first = (e[1], line)
    p, L = first
    a = anchor if anchor is not None else "{p}:{L}"
    return a.replace("{p}", p).replace("{L}", str(L)).replace("{L1}", str(L + 1)).replace("{L2}", str(L + 2))


def run_gate(tree, gate, env):
    cmd = GATES[gate][0]
    r = subprocess.run(cmd, cwd=tree, env=env, capture_output=True, text=True)
    return r.returncode, (r.stdout + r.stderr).splitlines()


def fired(rule, anchor, base, out):
    new = Counter(out) - Counter(base)
    rx = re.compile(anchor[3:]) if anchor.startswith("re:") else None
    for line in new:
        l = line[len("[rapor] "):] if line.startswith("[rapor] ") else line
        if not l.startswith(rule + " "):
            continue
        if (rx.search(l) if rx else anchor in l):
            return l
    return None


# ---------------------------------------------------------------- ana

def main(argv):
    gates = [argv[i + 1] for i, a in enumerate(argv) if a == "--gate"] or list(GATES)
    for g in gates:
        if g not in GATES:
            raise SystemExit("gate_mutation: bilinmeyen kapi %s" % g)
    errs = coverage(gates)
    if "--list" in argv:
        for g in gates:
            print("%s: %s" % (g, " ".join(sorted(gate_ids(os.path.join(ROOT, "scripts", g + ".py"))))))
        for e in errs:
            print(e)
        return 1 if errs else 0
    need_nix = [g for g in gates if GATES[g][1]]
    if need_nix and (not os.environ.get("PATSHOME") or not shutil.which("clang")):
        raise SystemExit("gate_mutation: %s icin PATSHOME/clang gerekir (nix-shell icinde calistirin)" % ", ".join(need_nix))
    t_all = time.time()
    work = tempfile.mkdtemp(prefix="gate_mutation_", dir=os.environ.get("TMPDIR"))
    env = dict(os.environ, TMPDIR=work)
    ok = not errs
    for e in errs:
        print(e)
    total = good = 0
    try:
        tree = make_copy(work)
        for g in gates:
            cases = [c for c in CASES if c[0] == g]
            t0 = time.time()
            reset(tree)
            rc0, base = run_gate(tree, g, env)
            if GATES[g][2] and rc0 != 0:
                print("HATA %s: taban kosusu (mutasyonsuz kopya) zaten basarisiz (rc=%d):" % (g, rc0))
                print("\n".join(base[-15:]))
                ok = False
                continue
            anchors = [apply_case(tree, c) for c in cases]
            rc, out = run_gate(tree, g, env)
            results = []
            for c, a in zip(cases, anchors):
                results.append((c, a, fired(c[1], a, base, out), "toplu"))
            if GATES[g][2] and rc == 0:
                print("HATA %s: toplu mutasyon kosusu sifir cikti (engelleyici kapi ihlali gecirdi)" % g)
                ok = False
            for i, (c, a, hit, how) in enumerate(results):
                if hit:
                    continue
                reset(tree)
                a1 = apply_case(tree, c)
                _, out1 = run_gate(tree, g, env)
                results[i] = (c, a1, fired(c[1], a1, base, out1), "tek")
            dt = time.time() - t0
            for c, a, hit, how in results:
                total += 1
                if hit:
                    good += 1
                    print("ATES %-16s %-5s [%s] %s" % (g, c[1], how, hit[:150]))
                else:
                    ok = False
                    print("ATESLEMEDI %-16s %-5s capa=%s (kapi bu ihlali raporlamadi)" % (g, c[1], a))
            print("kapi %s: %d/%d kural ates etti, %.1f s (taban rc=%d, toplu rc=%d)" % (
                g, sum(1 for r in results if r[2]), len(results), dt, rc0, rc))
            reset(tree)
    finally:
        if "--keep" in argv:
            print("gecici agac: %s" % work)
        else:
            shutil.rmtree(work, ignore_errors=True)
    print("gate_mutation: %d/%d kural ates etti, %d kapi, %.1f s: %s" % (
        good, total, len(gates), time.time() - t_all, "GECTI" if ok else "BASARISIZ"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
