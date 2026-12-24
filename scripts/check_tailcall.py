#!/usr/bin/env python3
"""Uretilen C'de kuyruk-ozyineleme kapisi (G12'nin C tarafi, T001).

G12 kaynak/AST duzeyinde "ozyineleme kuyruk ozyinelemesi ya da kanitli sinirli derinlik" der; bu kapi
patsopt'un URETTIGI C'de gercekten donguye donusup donusmedigini kanitlar. patsopt kuyruk cagrilarini
(oz ve `fnx` karsilikli) ATStailcal_beg/ATSINSmove_tlcal/ATSINSfgoto ile goto'ya cevirir; C'de kalan her
gercek CallExpr kenari yigin tuketir. Cagri cizgesinde dongu (oz kenar ya da birden cok dugumlu SCC)
varsa bu T001 ihlalidir.

Yontem:
  * her src/**/*.dats icin patsopt'u CMake (cmake/ATSCompile.cmake) ile ayni bayraklarla kosturur
    (`--debug --debug2`, ayni -IATS yollari, kok dizinden goreli yol); C ciktisi $TMPDIR altindaki gecici
    dizine yazilir, derleme dizinlerine dokunulmaz;
  * uretilen C'yi CMake ile ayni -I/-D/-include bayraklariyla `clang -fsyntax-only -Xclang
    -ast-dump=json` ile cozer (scripts/check_c_bindings.py yaklasimi); govdeli FunctionDecl ->
    CallExpr (dogrudan FunctionDecl'e giden) kenarlarindan cagri cizgesi kurar; Tarjan SCC;
  * src/ altinda elle yazilmis C yoktur (check_rules.py G17: her .c/.cats/.h ihlaldir); yalniz .dats birimleri
    cozulur. (tests/tailcall_fixtures/*.c oz-sinama fiksturleri ayni cozucudan gecer.)
  * kenarlar birimler arasi birlestirilir: `static` islevler (birim, ad), digerleri yalniz ad ile
    anahtarlanir; birimler arasi karsilikli ozyineleme de yakalanir.
Sinir: dolayli cagrilar (islev isaretcisi / ATS kapanislari / ATSfunclo) cizgede kenar degildir; onlar
G12'nin kaynak kapisina (metrik zorunlulugu) birakilir.

Kural:
  T002 birim icin C uretilemedi (patsopt/clang basarisiz); denetlenemeyen birim sessizce gecmez
  T001 C cagri cizgesinde ozyineleme (oz ya da karsilikli) ve BOUNDED_RECURSION'da degil;
       BOUNDED_RECURSION'da olup artik ozyinelemeli olmayan (bayat) satir da T001'dir.
  T003 src/ altindaki HER ATS biriminin (INT_PREFIXES: cekirdek, canvas/ui, kabuk, sys) C'sinde prelude isaretli
       tamsayi islemi (`+ - * / mod nmod neg abs succ pred`; int, sint, lint, llint, int8/16/32/64, ssize, intptr;
       `atspre_g0int_*` ve `atspre_g1int_*` adlari) yoktur. Tamsayi aritmetigi yalniz BOUNDED_INT_HATS islemleriyle
       yapilir: onlar sonucun [INT_MIN, INT_MAX] icinde oldugunu tipte ister (cozucu her cagri yerinde kanitlar) ve
       prelude'un int32 C islevlerine DOGRUDAN baglanir (`mac#atspre_g0int_{add,sub,mul,neg,div,nmod}_int32`; int32_t
       LP64'te `int`'tir: scripts/check_c_bindings.py sizeof(int) == 4'u derleme zamaninda denetler). Baglama kapisi
       (eski checked_int.cats'in tanimsiz simgeleri) YOKTUR: bu tarama tek kapidir. Muafiyet YALNIZ bu alti `_int32`
       adin ve bir 64 bit adin (`atspre_g0int_mul_llint`: wide_mul; sonuc tipte [-2^53, 2^53]), uretilen C'de KAYNAGI (patsopt'un `emit_instr: loc0 = <dosya>` yorumu, `--debug`) BOUNDED_INT_HATS olan
       cagrilaridir; baska yerde (ornegin elle yazilmis bir `mac#atspre_g0int_add_int32` baglamasi ya da
       indekssiz g0 aritmetigi) ayni ad da bayraklanir. Yer yoksa ("?") muaf sayilmaz.
  T004 kayan bolme (float/double/ldouble `/`, `g0float_div`) yalniz FLOAT_DIV_OWNER biriminin (src/sys/nzfloat.dats)
       C'sinde bulunur: bolenin sifir olmadigi NzF(s) tipinde ya da sahibin kendi karsilastirmasinda kurulur.
       Kaynak metinde float `/` (indekssiz, asiri yuklenmis) regex'le ayirt edilemez; uretilen C'de her kayan bolme
       `atspre_g0float_div_<tur>` cagrisidir. Sahip bu islevlere `mac#` ile dogrudan baglanir (baglama kapisi yoktur);
       baska birimde ayni cagri T004'tur (tests/tailcall_fixtures/intop_fdiv_*.dats, intop_unproved_float_div.dats).
  T005 G03'un arac zinciri ikizi: patsopt her `assume X`'i uretilen C'de `ATSassume(<sats yolu>__X)` yazar ve
       pats_ccomp_basics.h onu ilklendirilmis global tanima acar; ayni tipin ikinci assume'u ayni birimde derleme
       (redefinition), baska birimde baglama (multiple definition) hatasidir. Kural: src/ birimlerinin C'sindeki her
       ATSassume simgesi tam BIR birimde ve o birim check_rules.ASSUME_OWNERS'taki sahiptir; simge sayisi
       ASSUME_OWNERS boyuyla aynidir; denetimi kapatan _ATS_CCOMP_ASSUME_CHECK_NONE_ derleme duzeninde (CMakeLists.txt,
       cmake/, scripts/, tests/*/run.sh, src/) tanimlanmaz. Negatif testler: tests/link_fixtures/assume_*.dats.

  T003u T003'un isaretsiz ikizi (S5): src/ birimlerinin C'sinde prelude isaretsiz aritmetigi (UINT_OP: g0uint_{add,sub,
       mul,div,mod,nmod,succ,pred,lsl,lsr} ve sinirsiz g1uint_{add,mul,succ,lsl,lsr}; uint, usint, ulint, ullint, size,
       uint8..64, uintptr) yoktur. g1uint_{sub,pred,div,mod} prelude imzasinda kanitlidir (i >= j, i > 0, j > 0; sonuc
       [0, j)), eslesmez; sarma (mod 2^n) islemi YOKTUR (kullanici karari). Muafiyet: kaynagi BOUNDED_UINT_HATS olan
       PROVED_UINT adlari (`_uint32` = uint, `_uintptr` = size_t baglamalari) ve prelude ici yerler (asagida).
  T007 daraltan sayisal donusum (CONV_OP: g0/g1 int/uint/float arasi prelude donusumleri, int2uchar0 ...) yalniz
       NARROW_OWNERS sahibinde ve sahibe izinli sinifta (f2i, i2f, d2f, int ya da tam ad) bulunur. Kayipsiz ciftler
       (LOSSLESS; g1int2uint icin LOSSLESS_G1: prelude imzasi kaynagin dogal oldugunu ister) eslesmez.
       T003u/T007 ortak: prelude sablon orneklerindeki yerler (emit yeri `{$PATSPRE}/DATS/...`) PRELUDE_UNSIGNED'daki
       TAM (dosya, satir, islem) listesiyle muaftir, kullanilmayan satir ihlaldir; baska her yer ihlaldir (gecis
       donemi borc tablosu Faz 6 S6'da silindi). Fiksturler: tests/tailcall_fixtures/uintop_*.dats, narrow_*.dats.
  T006 "baslangictan sonra tahsis yok" kaniti (eski MINEPAINT_MEMCHECK=3 sayac testinin yerini tutar): NOALLOC_ROOTS
       tablosundaki her kokten (kare adimi `app_step`, oturum yukleme/kaydetme `session_load`/`session_save`) uretilen C
       cagri cizgesinde TAHSIS EDEN bir cagriya (ALLOC_SINKS: ATS_MALLOC/CALLOC/REALLOC'un acildigi
       atsruntime_*_libc_exn, prelude tahsisleri, malloc/calloc/realloc/strdup/asprintf ...) giden YOL yoktur. Cizge,
       T001'in kurdugu cizgenin ustune BASLIK islevlerinin (pats_ccomp_*.h, prelude CATS, sistem basliklari: govdeli
       static inline) kenarlariyla genisletilir; boylece `atspre_array_ptr_alloc` gibi sarmalayicilar adlari sayilmadan
       da bulunur (govdelerindeki malloc cagrisi yoldur). Ihlal satiri yolu yazar: kok -> ... -> tahsis eden. Kok adi
       tablodaki `dosya:islev` ile eslesir (uretilen C adinin ATS adi, `..._056_dats__<ad>` ya da `ext#` adi);
       artik bulunmayan kok da ihlaldir (kapi sessizce bos kalmaz). --ozet satiri kokten erisilen islev sayisini ve
       DOLAYLI cagri sayisini yazar.
       SINIRLAR: (1) islev isaretcisi / kapanis (ATSfunclo) cagrilari cizgede kenar DEGILDIR (ozet satirindaki
       "dolayli" sayisi kokten erisilen islevlerdeki bu cagrilarin sayisidir; sifir degilse kanit o kadar eksiktir);
       (2) Xlib/GL/libc ve Mesa'nin kendi tahsisleri iddianin disindadir (yalniz bu cagri cizgesindeki ada gore
       bakilir; ornegin fopen icinde malloc vardir ve burada sayilmaz); (3) bu BIR ADA DAYALI cagri cizgesi
       kanitidir, calisma zamani olcumu degildir.
  T008 yigin ust siniri (Faz 7): cagri cizgesi cevrimsiz (T001) oldugundan STACK_ROOT'tan (`main`) en agir yol
       hesaplanabilir. Her birim CMakeLists.txt'teki CMAKE_C_FLAGS_DEBUG ve CMAKE_C_FLAGS_RELEASE bayraklariyla (-flto
       ve -g atilir) `clang -c -fstack-usage` ile ayrica derlenir (uygulama derlemesine dokunulmaz); islev cercevesi
       .su dosyasindan okunur (push + sub rsp; donus adresi haric). Dugum maliyeti = cerceve + RET_ADDR (8) satir disi
       derlenmis islevde, 0 satir ici acilmis/elenmis govdede (yerel alani cagiraninin cercevesindedir, kenarlari
       cizgede kalir). Sinir = en agir yol + RED_ZONE (128; yalniz en icteki islev rsp altini kullanabilir).
       Ihlal: sinir > STACK_BOUND[yapilandirma]; sinir < STACK_BOUND * STACK_STALE (sinir bayat, pay sessizce
       buyumez); kokten erisilen `dynamic` cerceve (alloca/VLA); kokten erisilen dolayli cagri (cizge eksik); cevrim;
       kok yok. --yigin-ozet en agir yolu cercevelerle ve cercevesi sayilmayan dis islevleri yazar.
       SINIRLAR: (1) dis islevlerin (Xlib, GL/Mesa, libc, Win32, Direct3D'nin COM yontemleri: com_method; --yigin-ozet
       listesi) yigini sayilmaz; (2) Release sayisi
       birim basina derlemedir: ThinLTO'nun birimler arasi satir ici acmasi modellenmez (birlesen cerceve pratikte
       ayri cerceveler toplamini asmaz, ama bu bir derleyici garantisi degildir); -march=native olcen makineye
       baglidir; (3) surec baslangici (_start, __libc_start_main, argv/ortam) sayilmaz.
  T009 tahsis siteleri olumlu tablo (Faz 7; T006'nin tersi): tahsis sitesi = bizim, prelude sablon ornegi olmayan bir
       islevin dogrudan cagirdigi ve (baslik/prelude islevleri ve bizim birimlerdeki prelude sablon ornekleri
       uzerinden) ALLOC_SINKS'e ulasan cagri. Site kumesi ALLOC_SITES ile TAM esit olmali: tablo disi site ve site
       olmayan (bayat) satir ihlaldir. Tablodaki her satir adli bir baslangic kurucusudur (gerekce satirda); kare
       adiminin ve oturum G/C'nin tahsis etmedigi T006'dir.
  T010 tek is parcacigi: bizim islevlerden cagri cizgesinde THREAD_CALLS'a (pthread_create, thrd_create, clone, fork,
       vfork, posix_spawn, system, popen, syscall ...) giden yol yoktur; derleme duzeninde (CMakeLists.txt, cmake/)
       pthread/Threads/OpenMP baglanmaz (LINK_THREAD). Sinir: Mesa'nin kendi is parcaciklari (llvmpipe) iddia disidir.
  T011 sinyal yok: bizim islevlerden SIGNAL_CALLS'a (signal, sigaction, sigprocmask, pthread_sigmask, sigaltstack,
       raise, kill, alarm, setitimer, timer_create ...) giden yol yoktur; uygulama sinyal isleyicisi kurmaz ve
       sinyal uretmez.
  T012 kayan nokta ortami sabit: bizim islevlerden FENV_CALLS'a (fesetround, fesetenv, feupdateenv, _mm_setcsr ...)
       giden yol yoktur; derleme duzeninde deger degistiren kayan nokta bayragi (FLOAT_FLAG_BAD: -ffast-math, -Ofast,
       -ffinite-math-only, -ffp-contract=fast ...) yoktur; cmake/c_sysflags.txt -ffp-contract=off ve -fno-math-errno
       icerir. Calisma zamaninda FPU kipi okunmaz (yeni log satiri gerekirdi); iddia statiktir.

Kullanim: python3 scripts/check_tailcall.py [--selftest] [--ozet] [--tahsis-ozet] [--yigin-ozet] [-j N]   (nix-shell icinde: PATSHOME)
Cikis kodu: ihlal varsa 1.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ProcessPoolExecutor

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cflags import ats_flags, backend, cc as target_cc, in_build, os_name, sysflags, window  # noqa: E402  (cmake/c_sysflags.txt: tek bayrak listesi)

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SRC = os.path.join(ROOT, "src")
FIXDIR = os.path.join(ROOT, "tests", "tailcall_fixtures")

# Kanitli sinirli derinlikte bilincli ozyineleme: "dosya:ATS_ad" -> gerekce. Dosya, `src` kokludur
# (ATS birimleri icin .dats yolu; elle yazilmis C icin kendi yolu). ATS adi, uretilen C adindan
# sayisal son ek (`_12`) atilmis halidir. Gerekce: sinirli derinlikli bir veri tipi uzerinde yapisal
# ozyineleme ve tip denetiminden gecen bir metrik. Bayat satir (artik ozyinelemeli degil) hatadir.
BOUNDED_RECURSION = {
}

# T003: tasmasi tipte kanitlanan tamsayi aritmetigi kapisi (bkz. ust aciklama).
INT_PREFIXES = ("src/",)
BOUNDED_INT_HATS = "src/sys/bounded_int.hats"
INT_OP = re.compile(r"atspre_g[01]int_(?:add|sub|mul|div|mod|nmod|neg|abs|succ|pred)_"
                    r"(?:int|sint|lint|llint|int8|int16|int32|int64|ssize|intptr)\(")
# T003 muafiyeti: yalniz kaynagi BOUNDED_INT_HATS olan bu alti kanitli int32 ilkeli ve kanitli 64 bit carpim (wide_mul:
# sonuc tipte [-2^53, 2^53]).
PROVED_INT32 = frozenset(["atspre_g0int_%s_int32" % o for o in ("add", "sub", "mul", "neg", "div", "nmod")]
                         + ["atspre_g0int_mul_llint"])
# Eski baglama-reddi testlerinin (tests/runtime/int_*_unproved, float_div_unproved) T003/T004 fiksturleri:
# fikstur -> bayraklanmasi gereken tam kume. "unproved bir islem reddedilir" ozelligi artik tarama ile sinanir.
UNPROVED_FIXTURES = {
    # (kaynaktaki `+ - * ~` ve literal islemleri g1int_* olarak cikar; her fiksturun asil islemi ilk siradadir)
    "intop_unproved_add.dats": {"atspre_g1int_add_int"},
    "intop_unproved_sub.dats": {"atspre_g1int_sub_int", "atspre_g1int_neg_int"},
    "intop_unproved_mul.dats": {"atspre_g1int_mul_int", "atspre_g1int_add_int"},
    "intop_unproved_neg.dats": {"atspre_g1int_neg_int", "atspre_g1int_sub_int"},
    "intop_unproved_div_zero.dats": {"atspre_g0int_div_int", "atspre_g1int_sub_int"},
    "intop_unproved_div_min.dats": {"atspre_g0int_div_int", "atspre_g1int_neg_int", "atspre_g1int_sub_int"},
    "intop_unproved_abs.dats": {"atspre_g1int_abs_int", "atspre_g1int_neg_int", "atspre_g1int_sub_int"},
    "intop_unproved_float_div.dats": {"T004:atspre_g0float_div_float"},
}
# T004: kayan bolme yalniz sahipte (bkz. ust aciklama).
FLOAT_DIV_OWNER = "src/sys/nzfloat.dats"
FLOAT_DIV_OP = re.compile(r"atspre_g[01]float_div_(?:float|double|ldouble)\(")
# T003u: tasmasi/sarmasi tipte kanitlanmayan isaretsiz aritmetik (bkz. ust aciklama). g0 adlarin hepsi ve g1'in
# sinirsiz uclu (add, mul, succ, kaydirma); g1uint_{sub,pred,div,mod} prelude imzasinda kanitlidir (i >= j, i > 0,
# j > 0) ve eslesmez. Karsilastirma ve bit islemleri (eq, lt, land, lor, lxor, lnot) tasmaz, eslesmez.
UINT_TYPES = r"(?:uint|usint|ulint|ullint|size|uint8|uint16|uint32|uint64|uintptr)"
UINT_OP = re.compile(r"atspre_(?:g0uint_(?:add|sub|mul|div|mod|nmod|succ|pred|lsl|lsr)|"
                     r"g1uint_(?:add|mul|succ|lsl|lsr))_" + UINT_TYPES + r"\(")
# T003u muafiyeti: yalniz kaynagi BOUNDED_UINT_HATS olan kanitli ilkeller (uint32_t = uint, uintptr_t = size_t).
BOUNDED_UINT_HATS = "src/sys/bounded_uint.hats"
PROVED_UINT = frozenset(["atspre_g0uint_%s_uint32" % o for o in ("add", "mul", "lsl")] + ["atspre_g0uint_succ_uintptr"])
# T007: daraltan donusum yalniz sahibinde (bkz. ust aciklama). Uretilen C'de her sayisal donusum prelude adidir.
CONV_OP = re.compile(r"atspre_(g[01](?:u?int|float)2(?:u?int|float)_[a-z0-9]+_[a-z0-9]+|"
                     r"(?:u?int|u?char)2u?char0|uchar2u?int0)\(")
# Deger koruyan (kayipsiz) donusumler, LP64: (kaynak, hedef) tur cifti. g1int2uint_* ayrica kayipsizdir: prelude
# imzasi kaynagin dogal oldugunu ister ve hedef kaynak kadar genistir (LOSSLESS_G1).
LOSSLESS = frozenset([
    ("int", "int"), ("int", "lint"), ("int", "llint"), ("lint", "llint"), ("int", "double"),
    ("uint", "uint"), ("uint", "ulint"), ("uint", "ullint"), ("uint", "size"), ("uint", "lint"), ("uint", "llint"),
    ("uint", "double"), ("size", "size"), ("ulint", "size"), ("size", "ulint"), ("ulint", "ulint"),
    ("float", "float"), ("float", "double"), ("double", "double"),
    ("uchar", "int"), ("uchar", "uint"),
])
LOSSLESS_G1 = frozenset([("int", "uint"), ("int", "ulint"), ("int", "ullint"), ("int", "size"),
                         ("lint", "ulint"), ("lint", "size"), ("llint", "ullint")])
FLOAT_T = ("float", "double", "ldouble")
# Sahipler: dosya -> izinli donusum siniflari (conv_class). Sinif: f2i (kayan -> tamsayi), i2f (tamsayi -> kayan,
# 2^24 / 2^53 ustunde yuvarlar), d2f (double -> float, yuvarlar), int (tamsayi daraltma / isaret yorumu), ya da tek
# tam prelude adi.
NARROW_OWNERS = {
    "src/sys/nzfloat.dats": frozenset(["f2i", "i2f", "d2f"]),
    "src/sys/fmath.dats": frozenset(["d2f"]),
    "src/sys/narrow.hats": frozenset(["int", "i2f", "d2f"]),   # S4: double2float_round (indeksli double yok)
}
# T003u/T007 prelude ici muafiyeti: prelude sablon orneklerinin (emit yeri {$PATSPRE}/DATS/...) TAM (dosya, satir,
# islem) listesi (ATS2 0.4.2 sabit). Kullanilmayan (bayat) satir ihlaldir.
#   array.dats:234   array_ptr_alloc: malloc(asz * sizeof<a>)   (asz = i2sz(CAP) sabitleri)
#   array.dats:874   array_initize dongusu: pred(nz) (nz > 0 tipte), succ(i0) (i0 < asz)
#   array.dats:891   array_initize: g0int2uint(0)
#   pointer.dats:81  ptr0_add_gint: g0int2uint(i) * sizeof<a> (i dizi tipiyle kanitli indeks; kullanici karari)
#   pointer.dats:90  ptr0_add_guint: g0uint2uint(i) * sizeof<a>
PRELUDE_UNSIGNED = frozenset([
    ("{$PATSPRE}/DATS/array.dats", 234, "T003u:atspre_g1uint_mul_size"),
    ("{$PATSPRE}/DATS/array.dats", 874, "T003u:atspre_g0uint_succ_size"),
    ("{$PATSPRE}/DATS/array.dats", 891, "T007:atspre_g0int2uint_int_size"),
    ("{$PATSPRE}/DATS/pointer.dats", 81, "T007:atspre_g0int2uint_int_size"),
    ("{$PATSPRE}/DATS/pointer.dats", 81, "T003u:atspre_g0uint_mul_size"),
    ("{$PATSPRE}/DATS/pointer.dats", 90, "T003u:atspre_g0uint_mul_size"),
])
# T003u/T007 fiksturleri: fikstur -> prelude disi bayrak kumesi (tam).
UOP_FIXTURES = {
    "uintop_bad.dats": {"T003u:atspre_g0uint_add_uint", "T003u:atspre_g0uint_mul_ulint", "T003u:atspre_g0uint_lsl_uint",
                        "T003u:atspre_g1uint_succ_size"},
    "uintop_good.dats": set(),
    "uintop_wide_bad.dats": {"T003u:atspre_g0uint_add_uint32", "T003u:atspre_g0uint_sub_size",
                             "T003u:atspre_g0uint_div_ulint"},
    "uintop_prelude.dats": set(),
    "narrow_bad.dats": {"T007:atspre_g0uint2int_size_int", "T007:atspre_g0float2float_double_float",
                        "T007:atspre_g0int2float_int_float", "T007:atspre_int2uchar0",
                        "T007:atspre_g0int2uint_lint_ulint", "T007:atspre_g0uint2uint_ulint_uint",
                        "T007:atspre_g0float2int_float_int"},
    "narrow_good.dats": set(),
}
PRELUDE_LOC = re.compile(r"\((\{\$PATSPRE\}/[^)]*)\)$")
# T005: assume <-> ATSassume (bkz. ust aciklama).
ATSASSUME_RE = re.compile(r"^ATSassume\((\w+)\)", re.M)
ASSUME_GUARD = "_ATS_CCOMP_ASSUME_CHECK_NONE_"
# T006: tahsis yok kokleri ("dosya:islev"; dosya ROOT'a gore, islev ATS adidir) ve tahsis eden cagrilar.
NOALLOC_ROOTS = (
    "src/window/events.dats:app_step",        # kare adimi (app_drive donguye cevrilir: tek adim yeterli)
    "src/window/effects.dats:session_load",   # oturum yukleme (cagiran sahipli tamponlar: SessionBufs)
    "src/window/effects.dats:session_save",   # oturum kaydetme (ayni tamponlar)
)
# T006 adli istisnalar: kosarken bellek ISTEYEN islevler ("dosya:islev" -> gerekce). Yalniz bu islevlerin NOALLOC_RUNTIME
# adli cagriya DOGRUDAN kenari ihlal degildir; baska her yol (baska islevden calloc, bu islevlerden *_exn ya da malloc)
# ihlaldir. Hepsi `!MEM_IO` ister ve NULL sonucu tiptedir (sys/mem_io.sats MemGot): basarisiz istek sureci durdurmaz.
# Arka ucta derlenip istisnasini kullanmayan satir bayattir (ihlal).
NOALLOC_ALLOWED = {
    "src/gfx_cpu/cpu_store.dats:tiles_fill": "odagin halkasindaki eksik tile'lar kadar yedek (olmazsa kamera durur) ve geri al "
                                             "havuzunun parcasi (olmazsa halka basa sarar)",
    "src/sys/libc.dats:uint_try": "geri al parcasinin isaret sayfasi (tek cagiran canvas/dab_surface.dats undo_page, iki arka "
                                  "uc); olmazsa halka basa sarar",
    "src/gfx_cpu/cpu_store.dats:surf_fit": "pencere boyutunda goruntu ve dock yedegi; olmazsa eski boyut kalir",
    "src/win_wl/shm.dats:sized": "pencere boyutunda ekran tamponu (surf_cpu_wl slot_make; acilista bir kez imlec); olmazsa eski "
                                 "goruntu ekranda kalir",
}
# posix_fallocate (Wayland): paylasilan bellegin yerini ayiran cagri; mmap yalniz ayrilmis yeri (ya da dosyayi) esler.
NOALLOC_RUNTIME = frozenset(["calloc", "posix_fallocate"])
# Tahsis eden son dugumler (ad regex'i, tam eslesme). Uretilen C'de gercekten gorulen adlar (--tahsis-ozet):
#   ATS_MALLOC/ATS_CALLOC/ATS_REALLOC makrolari -DATS_MEMALLOC_LIBC ile atsruntime_{malloc,calloc,realloc}_libc_exn
#   (pats_ccomp_memalloc_libc.h; govdeleri atsruntime_*_libc -> malloc/calloc/realloc), prelude CATS sarmalayicilari
#   (atspre_array_ptr_alloc, atspre_arrayptr_make_*, atspre_malloc_gc ...) ve libc.
ALLOC_SINKS = re.compile(
    r"(?:posix_fallocate|malloc|calloc|realloc|reallocarray|strdup|strndup|asprintf|vasprintf|posix_memalign|aligned_alloc|memalign|"
    r"valloc|pvalloc|__builtin_malloc|__builtin_calloc|__builtin_realloc|__builtin_strdup|"
    r"ATS_MALLOC|ATS_CALLOC|ATS_REALLOC|"
    r"atsruntime_(?:malloc|calloc|realloc)_\w+|"
    r"atspre_malloc_gc|atspre_malloc_libc|atspre_calloc_gc|atspre_array_ptr_alloc|atspre_arrayptr_alloc|"
    r"atspre_matrix_ptr_alloc)")
EMIT_LOC = re.compile(r"emit_instr: loc0 = (\S+?): \d+\(line=(\d+), offs=(\d+)\)")

# T008: yigin ust siniri (bkz. ust aciklama). Kok ve yapilandirma basina sabitlenen sinir (bayt). Olculen deger
# sinirdan BUYUKSE ihlal; STACK_STALE ile carpilmis siniri gecemeyecek kadar KUCUKSE de ihlal (sinir bayat: dusurun;
# boylece pay sessizce buyumez). Sinir = olculen + ~%3 pay, 256'ya yukari yuvarlanmis (olcum: 2026-12-14, f0d16ca +
# bu degisiklik; Ryzen 9 7900X3D, -march=native = znver4, clang 21.1.8).
STACK_ROOT = "src/main.dats:main"
STACK_INFO_ROOTS = ("src/window/events.dats:app_step",)     # yalniz --ozet (main'in alt agaci)
# Windows ayri olculur: x64 cagri kurali her cagrida 32 bayt golge alan ayirir (.exe'nin yigini 1 MB: PE SizeOfStackReserve).
STACK_BOUNDS = {
    "posix": {"debug": 78592, "release": 49920},      # olculen 76160 / 48264
    "win": {"debug": 82432, "release": 51712},        # olculen 79944 / 49992 (cpu, x86-64-v3)
}
STACK_BOUND = STACK_BOUNDS[os_name()]
STACK_STALE = 0.90
RET_ADDR = 8        # cagri basina donus adresi (clang -fstack-usage saymaz: yalniz push + sub rsp)
RED_ZONE = 128      # en icteki (yaprak) islevin rsp altinda kullanabildigi alan (LLVM bunu cerceveden dusurur)
# T009: tahsis siteleri (bkz. ust aciklama): "dosya:islev" -> gerekce. TAM tablo: tablo disi site ve site olmayan
# (bayat) satir ihlaldir.
ALLOC_SITES = {
    # Cagri zinciri (--yigin-ozet "cagiranlar"): main -> ui_init -> {brush_arena_new, canvas_arena_new} ->
    # run_window -> {ui_state_new (pal_new), window_create_and_run -> app_create ... app_with_cfg, run_app}. Hepsi olay dongusu
    # (app_drive -> app_step, T006) baslamadan once BIR kez; serbest birakma kapanista (*_free / ~ / app_destroy).
    "src/draw_engine/brush.dats:brush_arena_new": "firca arenasi kutusu ve dizileri; ui_init, bir kez",
    "src/draw_engine/mapping.dats:mapping_arena_new": "egri (mapping) arenasi dizisi; yalniz brush_arena_new",
    "src/draw_engine/rng.dats:rng_arena_new": "rng arenasi dizisi; yalniz brush_arena_new",
    "src/canvas/canvas.dats:canvas_arena_new": "canvas arenasi kutusu ve dizileri; ui_init, bir kez",
    "src/canvas/layer.dats:layer_arena_new": "katman/tile arenasi; yalniz canvas_arena_new",
    "src/canvas/past.dats:past_new": "Past kutusu (defter + pikselleri); yalniz canvas_arena_new",
    "src/canvas/history_pure.dats:hist_new": "geri al defteri kutusu ve dizileri; yalniz past_new",
    "src/canvas/mark_pure.dats:mark_new": "isaret sayfalarinin yer dizisi; yalniz hist_new",
    "src/canvas/mark_pure.dats:page_new": "ilk isaret sayfasi (16 KB); yalniz mark_new",
    "src/ui/state.dats:pal_new": "UiState paleti ve dock onbellegi palet kopyasi (36 float); yalniz ui_state_new "
                                 "(run_window, bir kez)",
    "src/sys/libc.dats:text_new": "Text(n) tamponu (array_ptr_alloc); cagiranlar yalniz ui_state_new, xi2_state_new, "
                                  "session_bufs_new (bu tablodaki kuruculardan ya da run_app'ten bir kez) ve "
                                  "read_ui_scale (win_window_open'da pencereden once bir kez; gecici, hemen birakilir)",
    "src/effect/need.dats:reject_buf_new": "oturum ret tamponu; yalniz session_bufs_new (run_app basinda bir kez)",
    "src/win_x11/x11_window.dats:win_link_open": "Some_vt(Display) kutusu; conn_open, bir kez",
    "src/window/window.dats:conn_open": "Some_vt(WinLink) kutusu (kanitla birlikte); app_create, bir kez",
    "src/win_x11/x11_window.dats:win_start": "WIN_X11 (WinConn) kutusu; app_with_cfg, bir kez",
    "src/gfx_gl/gl_store.dats:gfx_new": "Gfx kutusu ve tile basina GL adi dizileri; run_app, dongu oncesi bir kez",
    "src/win_x11/visual_box.dats:vis_opt": "Some_vt(Vis) kutusu; gfx_win_config (app_create), bir kez",
    "src/win_wl/shm.dats:sized": "ekran tamponunun yeri; kare basinda, boyut degisince (ve acilista imlec)",
    "src/win_wl/wl_pure.dats:arr_new": "WlRec dizileri (nesne tablosu, olay kuyrugu, okuma ve yazma tamponu); win_link_open, bir kez",
    "src/win_wl/sock.dats:wl_fdq_new": "tanitici kuyrugu dizisi; win_link_open, bir kez",
    "src/win_wl/sock.dats:wl_sock_open": "Some_vt(FdAt) kutusu; win_link_open, bir kez",
    "src/win_wl/wl_link.dats:win_link_open": "Some_vt(WL_LINK) kutulari; conn_open, bir kez",
    "src/win_win32/w32_pure.dats:w32_rec_new": "W32Rec olay kuyrugu dizisi; win_start, bir kez",
    "src/win_win32/win32_window.dats:win_link_open": "Some_vt(W32_LINK) kutulari; conn_open, bir kez",
    "src/win_win32/win32_window.dats:win_start": "W32_CONN kutusu ve kalem gecmisi dizisi (64 ornek); app_with_cfg, bir kez",
    "src/win_win32/win32_window.dats:win_stop": "W32_LINK kutusu geri kurulur; kapanista bir kez",
    "src/surf_cpu_wl/surf_cpu_wl.dats:gfx_win_config": "Some_vt(WinCfg) kutusu; app_create, bir kez",
    "src/surf_cpu_wl/surf_cpu_wl.dats:gfx_win_open": "Some_vt(GfxWin) kutusu; gfx_start, bir kez",
    "src/surf_cpu_wl/surf_cpu_wl.dats:slots_new": "ekran tamponu yerlerinin dizisi; yalniz gfx_win_open",
    "src/surf_cpu_wl/surf_cpu_wl.dats:slots_fill": "yer kutulari (SLOT); yalniz slots_new",
    "src/surf_gl_wl/surf_gl_wl.dats:gfx_win_config": "Some_vt(WinCfg) kutusu; app_create, bir kez",
    "src/surf_gl_wl/surf_gl_wl.dats:open_screen": "Some_vt(GL_SURF) kutusu ve duzen listesi (64 oge); yalniz gfx_win_open, bir kez",
    "src/surf_gl_x11/surf_gl_x11.dats:gfx_win_config": "Some_vt(Vis) kutusu; app_create, bir kez",
    "src/surf_gl_x11/surf_gl_x11.dats:context_activate": "Some_vt(GfxWin) kutusu; yalniz gfx_win_open",
    "src/gfx_cpu/cpu_store.dats:gfx_new": "Gfx kutusu ve muhasebe dizileri; run_app, dongu oncesi bir kez",
    "src/gfx_cpu/cpu_store.dats:gfx_undo_new": "geri al havuzunun ilk parcasi (4 MB); yalniz past_new",
    "src/gfx_cpu/cpu_store.dats:surf_new": "ilk goruntu (1 x 1); yalniz gfx_new",
    "src/gfx_cpu/spare_pure.dats:tiles_new": "tile yigininin kutusu ve isaretci dizisi; yalniz gfx_new ve gfx_undo_new",
    "src/surf_dx_win32/surf_dx_win32.dats:gfx_win_config": "Some_vt(WinCfg) kutusu; app_create, bir kez",
    "src/surf_dx_win32/surf_dx_win32.dats:open_kit": "Some_vt(DX_SURF) kutusu; yalniz gfx_win_open, bir kez",
    "src/gfx_dx/gpu.dats:dx_gpu_build": "GPU_ON kutusu (aygit, sabit nesneler, geri al atlaslari); yalniz gfx_win_open, bir kez",
    "src/gfx_dx/tiles.dats:dx_tileset_new": "tile yigininin kutusu ve dizisi (TILE_ARR yer); yalniz gpu_build",
    "src/gfx_dx/dx_store.dats:gfx_new": "Gfx kutusu ve tile basina yigin yeri dizisi; run_app, dongu oncesi bir kez",
    "src/gfx_dx/vert_pure.dats:dx_verts_new": "kose dizisi (96 KB); yalniz gfx_new",
    # Kosarken (T006 NOALLOC_ALLOWED: MEM_IO ile, NULL sonucu tipte).
    "src/gfx_cpu/cpu_store.dats:tiles_fill": "4 MB'lik bos tile'lar (layer_focus, create_tile) ve geri al parcasi (claim_block)",
    "src/sys/libc.dats:uint_try": "16 KB'lik isaret sayfasi; yalniz dab_surface undo_page",
    "src/gfx_cpu/cpu_store.dats:surf_fit": "pencere boyutunda goruntu ve dock yedegi; kare basinda, boyut degisince",
    "src/surf_cpu_x11/surf_cpu_x11.dats:gfx_win_config": "Some_vt(Vis) kutusu; app_create, bir kez",
    "src/surf_cpu_x11/surf_cpu_x11.dats:gfx_win_open": "Some_vt(GfxWin) kutusu; gfx_start, bir kez",
    "src/surf_cpu_win32/surf_cpu_win32.dats:gfx_win_config": "Some_vt(W32_CFG) kutusu; app_create, bir kez",
    "src/surf_cpu_win32/surf_cpu_win32.dats:gfx_win_open": "Some_vt(GfxWin) ve GDI_SURF kutulari; gfx_start, bir kez",
    "src/win_x11/image.dats:gc_open": "Some_vt(GcBox) kutusu; yalniz gfx_win_open (gfx_cpu)",
    "src/window/window.dats:gfx_start": "Some_vt(GfxWin) kutusu (kanitla birlikte); app_with_cfg, bir kez",
    "src/window/window.dats:app_with_cfg": "APP_BOX (MpApp) kutusu; app_create, bir kez",
    "src/win_x11/xi2.dats:xi2_state_new": "Xi2State kutusu ve dizileri; yalniz win_start",
    "src/window/input.dats:input_state_new": "InputState kutusu; run_app, dongu oncesi bir kez",
    "src/window/events.dats:run_app": "WORLD kutusu (datavtype kurucusu); window_create_and_run, dongu oncesi bir kez",
}
# T010/T011: tek is parcacigi ve sinyal yok (bkz. ust aciklama). Ad regex'i, tam eslesme.
THREAD_CALLS = re.compile(
    r"(?:pthread_create|thrd_create|clone|clone3|__clone|__clone2|fork|vfork|_Fork|__fork|posix_spawnp?|system|popen|"
    r"daemon|syscall)")
SIGNAL_CALLS = re.compile(
    r"(?:signal|sigaction|__sigaction|__sysv_signal|sysv_signal|bsd_signal|ssignal|sigset|sigvec|sigprocmask|"
    r"pthread_sigmask|sigsuspend|sigwait|sigwaitinfo|sigtimedwait|signalfd|sigaltstack|sigqueue|raise|gsignal|kill|"
    r"killpg|tgkill|pthread_kill|alarm|ualarm|setitimer|timer_create)")
# T012: kayan nokta ortami sabit (IEEE en yakina yuvarlama, varsayilan MXCSR, istisna bayraklari okunmaz). Cagri
# cizgesinde ortami degistiren cagri yok; derleme duzeninde deger degistiren bayrak yok, deger koruyan iki bayrak var.
FENV_CALLS = re.compile(
    r"(?:fesetround|fesetenv|feupdateenv|feholdexcept|fesetexceptflag|feclearexcept|feraiseexcept|feenableexcept|"
    r"fedisableexcept|_mm_setcsr|__builtin_ia32_ldmxcsr|_FPU_SETCW|__fpu_control)")
FLOAT_FLAG_BAD = re.compile(
    r"-ffast-math|-Ofast|-ffinite-math-only|-funsafe-math-optimizations|-fassociative-math|-freciprocal-math|"
    r"-fno-signed-zeros|-fno-trapping-math|-ffp-contract=(?:fast|on)\b|-ffp-model=(?:fast|aggressive)|-fapprox-func|"
    r"-fcx-limited-range|-mdaz-ftz|-ffp-eval-method|-mfpmath")
FLOAT_FLAG_REQUIRED = ("-ffp-contract=off", "-fno-math-errno")
# T010 baglama: derleme duzeninde is parcacigi kutuphanesi/bayragi yok.
LINK_THREAD = re.compile(r"pthread|Threads::|find_package\s*\(\s*Threads|-fopenmp|openmp|\bgomp\b|-lrt\b", re.I)


def is_core(rel):
    return rel.startswith(INT_PREFIXES) or os.path.basename(rel).startswith(("intop_", "uintop_", "narrow_"))


def scan_intops(cfile, pattern=INT_OP):
    """Uretilen C'de prelude isaretli int islemleri: [(kaynak:satir, islem)]. Kaynagi BOUNDED_INT_HATS olan alti
    kanitli int32 ilkeli (PROVED_INT32) harictir; baska her prelude int islemi (ve baska yerdeki ayni adlar) doner.
    pattern=FLOAT_DIV_OP ile T004 kayan bolmeleri (muafiyetsiz)."""
    out, loc = [], None
    with open(cfile, errors="replace") as fh:
        for line in fh:
            m = EMIT_LOC.search(line)
            if m:
                loc = (m.group(1), m.group(2))
            for op in pattern.findall(line):
                src = loc[0] if loc else "?"
                if pattern is INT_OP and op.rstrip("(") in PROVED_INT32 and loc and \
                        os.path.relpath(src, ROOT) == BOUNDED_INT_HATS:
                    continue
                where = "%s:%s" % (os.path.relpath(src, ROOT) if os.path.isabs(src) else src, loc[1] if loc else "?")
                out.append((where, op.rstrip("(")))
    return sorted(set(out))


def conv_class(name):
    """T007: prelude donusum adinin sinifi; kayipsizsa None. name: `atspre_...` (parantezsiz)."""
    n = name[len("atspre_"):]
    if n in ("uchar2int0", "uchar2uint0"):
        return None
    if n.endswith("2uchar0"):
        return "int"
    m = re.match(r"(g[01])(?:u?int|float)2(?:u?int|float)_([a-z0-9]+)_([a-z0-9]+)$", n)
    if not m:
        return "int"
    g, a, b = m.groups()
    if (a, b) in LOSSLESS or (g == "g1" and (a, b) in LOSSLESS_G1):
        return None
    if a in FLOAT_T and b in FLOAT_T:
        return "d2f"
    if a in FLOAT_T:
        return "f2i"
    if b in FLOAT_T:
        return "i2f"
    return "int"


def loc_key(src):
    """Emit yeri dosyasi: src/... (ROOT'a goreli) ya da prelude icin `{$PATSPRE}/DATS/x.dats`."""
    m = PRELUDE_LOC.search(src)
    if m:
        return m.group(1)
    return os.path.relpath(src, ROOT) if os.path.isabs(src) else src


def scan_uops(cfile):
    """T003u/T007: uretilen C'de isaretsiz aritmetik ve daraltan donusumler: [(dosya, satir, 'T003u:op'|'T007:op')].
    Yerde muaf olanlar (BOUNDED_UINT_HATS'taki kanitli ilkeller, sahibinde izinli sinif) harictir; prelude ici yerler
    DONER (PRELUDE_UNSIGNED kumesi check_uops'ta global olarak, bayatlik denetimiyle uygulanir)."""
    out, loc = set(), None
    with open(cfile, errors="replace") as fh:
        for line in fh:
            m = EMIT_LOC.search(line)
            if m:
                loc = (loc_key(m.group(1)), int(m.group(2)))
            if line.lstrip().startswith("/*"):
                continue
            f, ln = loc if loc else ("?", 0)
            for op in UINT_OP.findall(line):
                op = op.rstrip("(")
                if op in PROVED_UINT and f == BOUNDED_UINT_HATS:
                    continue
                out.add((f, ln, "T003u:" + op))
            for full in CONV_OP.finditer(line):
                op = "atspre_" + full.group(1)
                c = conv_class(op)
                if c is None:
                    continue
                own = NARROW_OWNERS.get(f, ())
                if c in own or op in own:
                    continue
                out.add((f, ln, "T007:" + op))
    return sorted(out)


def check_uops(hits, prelude_allow, stale_prelude=True):
    """T003u/T007 karari. hits: [(dosya, satir, etiket:op)] (birimler arasi tekrarlar olabilir). Dondurur: ihlal
    metinleri. Prelude satirlari prelude_allow'da tam eslesmeli (kullanilmayan satir, stale_prelude ise ihlal);
    kalan her yer ihlaldir."""
    msgs, used, sites = [], set(), {}
    for f, ln, op in sorted(set(hits)):
        if f.startswith("{$PATSPRE}"):
            if (f, ln, op) in prelude_allow:
                used.add((f, ln, op))
            else:
                msgs.append("%s %s:%d: %s prelude ici yer PRELUDE_UNSIGNED listesinde yok" % (op.split(":")[0], f, ln,
                                                                                            op.split(":", 1)[1]))
            continue
        sites.setdefault((f, op), []).append(ln)
    if stale_prelude:
        for f, ln, op in sorted(prelude_allow - used):
            msgs.append("%s PRELUDE_UNSIGNED bayat satir: %s:%d %s artik uretilmiyor" % (op.split(":")[0], f, ln,
                                                                                       op.split(":", 1)[1]))
    for f, op in sorted(sites):
        tag, name = op.split(":", 1)
        why = ("tasmasi tipte kanitlanmamis isaretsiz islem; %s ya da prelude g1uint_{sub,pred,div,mod}" % BOUNDED_UINT_HATS
               if tag == "T003u" else "daraltan donusum NARROW_OWNERS sahipleri disinda")
        msgs.append("%s %s:%s: %s %s" % (tag, f, ",".join(str(x) for x in sites[(f, op)]), name, why))
    return msgs


# ---------------------------------------------------------------- ortam / bayraklar

def patshome():
    ph = os.environ.get("PATSHOME", "")
    if not ph:
        raise SystemExit("check_tailcall: PATSHOME tanimli degil (nix-shell icinde calistirin)")
    return ph


def clang_flags():
    ph = patshome()
    return (["-std=gnu99", "-w", "-I", SRC, "-I", os.path.join(SRC, "draw_engine")] + sysflags() +
            ["-I", ph, "-I", os.path.join(ph, "ccomp", "runtime")])


def stack_cfgs():
    """T008 yapilandirmalari: [(ad, bayraklar)]. Bayraklar CMakeLists.txt'teki CMAKE_C_FLAGS_{DEBUG,RELEASE}'den
    okunur (tek kaynak; -march=native yerine MINEPAINT_MARCH ortam degiskeni, cmake/march.cmake gibi), -flto* ve -g atilir (birim basina derleme; -g cerceveyi degistirmez). Taban CMAKE_C_FLAGS'in
    -U/-D bayraklari eklenir (-I ve sistem bayraklari clang_flags()'tadir). Okunamazsa bos liste (T008 ihlali)."""
    try:
        with open(os.path.join(ROOT, "CMakeLists.txt"), encoding="utf-8") as fh:
            txt = fh.read()
    except OSError:
        return []
    base = re.search(r'set\(CMAKE_C_FLAGS "([^"]*)"', txt)
    extra = [t for t in (base.group(1).split() if base else []) if t.startswith(("-U", "-D")) and "${" not in t]
    # Windows ikilisi baska makineye verilir: compile.sh ile ayni taban islemci.
    march = os.environ.get("MINEPAINT_MARCH") or ("x86-64-v3" if os_name() == "win" else "native")
    out = []
    for name in ("debug", "release"):
        m = re.search(r'set\(CMAKE_C_FLAGS_%s "([^"]*)"' % name.upper(), txt)
        if not m:
            return []
        out.append((name, extra + ["-march=" + march if t == "-march=native" else t for t in m.group(1).split()
                                   if not t.startswith("-flto") and t != "-g"]))
    return out


def parse_su(path, own_file):
    """clang -fstack-usage satiri `dosya:satir:islev<TAB>bayt<TAB>nitelik` -> [(bizim_mi, islev, bayt, nitelik)].
    bizim_mi: tanim derlenen C dosyasinin kendisinde (baslik/prelude degil)."""
    out = []
    own = os.path.basename(own_file)
    with open(path, errors="replace") as fh:
        for line in fh:
            parts = line.rstrip("\n").split("\t")
            if len(parts) < 3:
                continue
            loc, name = parts[0].rsplit(":", 1)
            f = loc.rsplit(":", 1)[0]
            # clang .su yolu goreli yazabilir (calisma dizinine gore kisaltilmis): ad karsilastirilir; ad birim basina
            # tekildir (work1: dosya:yol -> `src_x_y_dats.c`), baslik/prelude adlari .c ile bitmez
            out.append((os.path.basename(f) == own, name, int(parts[1]), parts[2]))
    return out


def stack_usage(cfile, tmp, base):
    """T008: cfile'i her yapilandirmada -fstack-usage ile derler. Dondurur {yapilandirma: parse_su ciktisi}."""
    res = {}
    cfgs = stack_cfgs()
    if not cfgs:
        raise RuntimeError("T008: CMakeLists.txt CMAKE_C_FLAGS_{DEBUG,RELEASE} okunamadi")
    for name, flags in cfgs:
        obj = os.path.join(tmp, "%s.%s.o" % (base, name))
        p = subprocess.run([target_cc()] + clang_flags() + flags + ["-c", "-fstack-usage", "-o", obj, cfile],
                           stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        su = obj[:-2] + ".su"
        if p.returncode != 0:
            sys.stderr.write(p.stderr.decode(errors="replace")[-3000:])
            raise RuntimeError("clang -fstack-usage (%s) %s basarisiz" % (name, cfile))
        # govdeli islevi olmayan birimde (yalniz bildirim, ornegin src/surf_gl_x11/glx.dats) clang .su yazmaz
        res[name] = parse_su(su, cfile) if os.path.exists(su) else []
        for f in (obj, su):
            try:
                os.remove(f)
            except OSError:
                pass
    return res


def patsopt_flags():
    return ats_flags(root=ROOT)


def ats_name(cname):
    """Uretilen C adindan ATS kaynak adi: ATSLIB_056_prelude__gte_g1int_int__3__1 -> prelude:gte_g1int_int,
    ix_try_2 -> ix_try."""
    m = re.match(r"ATSLIB_056_(\w+?)__(\w+?)(?:__\d+)+$", cname)
    if m:
        return "%s:%s" % (m.group(1), m.group(2))
    return re.sub(r"_\d+$", "", cname)


# ---------------------------------------------------------------- tek birim: C -> kenarlar

# Direct3D/DXGI COM yontemi: basligin satir ici sarmalayicisi `Arayuz_Yontem(This, ...) { This->lpVtbl->Yontem(This, ...); }`.
# Hedef Windows'un kendi kodudur (libX11 ya da libGL gibi dis islev): cizgeye adli dis kenar olarak girer, "dolayli" sayilmaz.
# Yalniz bu basliklar, yalniz bu kalip: kendi C'mizdeki ya da adi yontemiyle uyusmayan her gosterici cagrisi yine dolaylidir.
COM_HEADERS = frozenset(("d3d11.h", "d3dcommon.h", "dxgi.h", "dxgi1_2.h", "unknwnbase.h"))


def com_method(cal, func, path):
    """cal: donusumlerinden soyulmus cagrilan ifade. COM yontemiyse dis dugum adi, degilse None."""
    if os.path.basename(path) not in COM_HEADERS or cal.get("kind") != "MemberExpr" or not cal.get("inner"):
        return None
    base = cal["inner"][0]
    while base.get("kind") in ("ImplicitCastExpr", "ParenExpr") and base.get("inner"):
        base = base["inner"][0]
    ok = base.get("kind") == "MemberExpr" and base.get("name") == "lpVtbl" and func.endswith("_" + cal.get("name", "?"))
    return "COM " + func if ok else None


def analyze_c(cfile, ours_suffix, label):
    """cfile'i clang ile cozer. Dondurur (govdeli_islevler, kenarlar, ekstra):
    govdeli_islevler: {ad: 'static'|'global'} (yalniz ours_suffix ile biten dosyada tanimli olanlar)
    kenarlar: {ad: set(callee_ad)}
    ekstra: {"ind": {ad: dolayli cagri sayisi} (bizim islevler), "hdr": {ad: (set(callee_ad), dolayli sayi)}
             (baska dosyalarda: baslik/prelude/sistem; govdeli static inline)} -- T006 icin"""
    p = subprocess.run([target_cc()] + clang_flags() + ["-fsyntax-only", "-Xclang", "-ast-dump=json", cfile],
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if p.returncode != 0:
        sys.stderr.write(p.stderr.decode(errors="replace")[-3000:])
        raise RuntimeError("clang %s cozemedi" % label)
    cur = [None]

    def hook(pairs):
        d = dict(pairs)
        if "offset" in d:           # yaprak konum; clang `file`i yalniz degisince yazar
            if "file" in d:
                cur[0] = d["file"]
            d["_f"] = cur[0]
        return d

    tu = json.loads(p.stdout, object_pairs_hook=hook)
    del p
    defs = {}
    edges = {}
    ind = {}
    hdr = {}
    for d in tu.get("inner", []):
        if d.get("kind") != "FunctionDecl" or "name" not in d:
            continue
        body = None
        for c in d.get("inner", ()):
            if c.get("kind") == "CompoundStmt":
                body = c
        if body is None:
            continue
        loc = d.get("loc", {})
        loc = loc.get("expansionLoc", loc)
        f = loc.get("_f") or ""
        name = d["name"]
        ours = f.endswith(ours_suffix)
        if ours:
            defs[name] = "static" if d.get("storageClass") == "static" else "global"
            out = edges.setdefault(name, set())
        else:
            out = set()
        nind = 0
        stack = [body]
        while stack:
            n = stack.pop()
            if n.get("kind") == "CallExpr" and n.get("inner"):
                cal = n["inner"][0]
                while cal.get("kind") in ("ImplicitCastExpr", "ParenExpr") and cal.get("inner"):
                    cal = cal["inner"][0]
                rd = cal.get("referencedDecl", {}) if cal.get("kind") == "DeclRefExpr" else {}
                com = None if ours else com_method(cal, name, f)
                if rd.get("kind") == "FunctionDecl":
                    out.add(rd["name"])
                elif com is not None:
                    out.add(com)
                else:
                    nind += 1       # islev isaretcisi / kapanis / ifade: kenar degil (T006 siniri)
            for c in n.get("inner", ()):
                stack.append(c)
        if ours:
            ind[name] = nind
        else:
            h = hdr.setdefault(name, [set(), 0])
            h[0] |= out
            h[1] = max(h[1], nind)
    return defs, edges, {"ind": ind, "hdr": {k: (v[0], v[1]) for k, v in hdr.items()}}


def work(job):
    """Havuz isi: (kind, rel, tmp) -> (rel, defs, edges, saniye, hata). Birim uretilemezse ya da
    cozulemezse hata metni doner (kapi o birim icin T002 verir, digerlerine devam eder)."""
    try:
        return work1(job)
    except Exception as e:  # noqa: BLE001
        return job[1], {}, {}, 0.0, str(e).splitlines()[-1][:300] if str(e) else repr(e), [], {}


def work1(job):
    kind, rel, tmp = job
    t0 = time.time()
    intops = []
    base = re.sub(r"[^A-Za-z0-9]", "_", rel)
    if kind == "ats":
        cfile = os.path.join(tmp, base + ".c")
        src = rel if not os.path.isabs(rel) else rel
        p = subprocess.run(["patsopt", "--debug", "--debug2"] + patsopt_flags() + ["-o", cfile, "-d", src],
                           cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        if p.returncode != 0 or not os.path.exists(cfile):
            sys.stderr.write((p.stdout + p.stderr).decode(errors="replace")[-3000:])
            raise RuntimeError("patsopt %s basarisiz" % rel)
        suffix = cfile
        intops = scan_intops(cfile) if is_core(rel) else []
        if is_core(rel) and rel != FLOAT_DIV_OWNER:
            intops += [(w, "T004:" + op) for w, op in scan_intops(cfile, FLOAT_DIV_OP)]
        if is_core(rel):
            intops += [("%s:%d" % (f, ln), op) for f, ln, op in scan_uops(cfile)]
        if rel.startswith("src/"):
            with open(cfile, errors="replace") as fh:
                intops += [(rel, "T005:" + m) for m in ATSASSUME_RE.findall(fh.read())]
    else:  # "c": yalniz tests/tailcall_fixtures/*.c oz-sinama fiksturleri
        cfile = os.path.join(ROOT, rel) if not os.path.isabs(rel) else rel
        suffix = os.path.basename(cfile)
    defs, edges, extra = analyze_c(cfile, suffix, rel)
    extra["su"] = stack_usage(cfile, tmp, base)
    return rel, defs, edges, time.time() - t0, None, intops, extra


# ---------------------------------------------------------------- cizge + SCC

def tarjan(nodes, succ):
    index, low, onst, st, res, idx = {}, {}, set(), [], [], [0]
    for root in nodes:
        if root in index:
            continue
        work_stack = [(root, iter(succ.get(root, ())))]
        index[root] = low[root] = idx[0]
        idx[0] += 1
        st.append(root)
        onst.add(root)
        while work_stack:
            v, it = work_stack[-1]
            adv = False
            for w in it:
                if w not in index:
                    index[w] = low[w] = idx[0]
                    idx[0] += 1
                    st.append(w)
                    onst.add(w)
                    work_stack.append((w, iter(succ.get(w, ()))))
                    adv = True
                    break
                elif w in onst:
                    low[v] = min(low[v], index[w])
            if adv:
                continue
            work_stack.pop()
            if work_stack:
                u = work_stack[-1][0]
                low[u] = min(low[u], low[v])
            if low[v] == index[v]:
                comp = []
                while True:
                    w = st.pop()
                    onst.discard(w)
                    comp.append(w)
                    if w == v:
                        break
                res.append(comp)
    return res


def key_of(rel, defs, name):
    """Cizge dugum anahtari: birim-ici static -> (birim, ad); baska her sey (global, baslik, libc) -> (None, ad)."""
    return (rel, name) if defs.get(name) == "static" else (None, name)


def build_and_find(results, allow):
    """results: [(rel, defs, edges)]. Dondurur (ihlaller[(rel, cname, atsname, cevrim)], bayat[str])."""
    key = key_of

    succ = {}
    for rel, defs, edges in results:
        for f, outs in edges.items():
            k = key(rel, defs, f)
            s = succ.setdefault(k, set())
            for c in outs:
                s.add(key(rel, defs, c) if c in defs else (None, c))
    comps = tarjan(list(succ), succ)
    cyc = []
    for comp in comps:
        if len(comp) > 1 or comp[0] in succ.get(comp[0], ()):
            cyc.append(comp)
    viol, used = [], set()
    # birim yolu: statik -> kendi birimi; global -> tanimlandigi ilk birim
    owner = {}
    for rel, defs, _ in results:
        for n, kind in defs.items():
            if kind == "global":
                owner.setdefault(n, rel)
    for comp in cyc:
        names = sorted(n for _, n in comp)
        for (r, n) in sorted(comp, key=lambda x: (str(x[0]), x[1])):
            rel = r if r is not None else owner.get(n, "?")
            a = ats_name(n)
            ak = "%s:%s" % (rel, a)
            if ak in allow:
                used.add(ak)
                continue
            viol.append((rel, n, a, names))
    stale = ["%s" % k for k in allow if k not in used]
    return viol, stale, len(cyc)


def collect_units():
    units = []
    for d, _, fs in os.walk(SRC):
        for f in sorted(fs):
            p = os.path.relpath(os.path.join(d, f), ROOT)
            if f.endswith(".dats") and in_build(p, backend(), window()):
                units.append(("ats", p))
    units.sort(key=lambda u: u[1])
    return units


def run_units(units, jobs, allow):
    tmp = tempfile.mkdtemp(prefix="check_tailcall_")
    try:
        results, errors, intops, extras = [], [], [], {}
        with ProcessPoolExecutor(max_workers=jobs) as ex:
            for rel, defs, edges, dt, err, ops, extra in ex.map(work, [(k, r, tmp) for k, r in units]):
                if err:
                    errors.append((rel, err))
                else:
                    results.append((rel, defs, edges))
                    extras[rel] = extra
                intops += [(rel, w, op) for w, op in ops]
        return results, errors, intops, extras
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def relsrc(rel):
    """Rapor/izin anahtari icin dosya: ROOT'a gore goreli (src/... ya da tests/...)."""
    return rel



# ---------------------------------------------------------------- T006: baslangictan sonra tahsis yok

def short_name(cname):
    """Rapor icin kisa ad: `_057_home_..._056_dats__app_step` -> app_step; ATSLIB_056_prelude__x__3__1 -> prelude:x."""
    m = re.search(r"_056_dats__(\w+)$", cname)
    # Birim ici sablonun ornegi (fn{a} arr_new -> arr_new_42__42_): sayilar patsopt damgasidir, ada ait degildir.
    return re.sub(r"_\d+__\d+_$", "", m.group(1) if m else ats_name(cname))


def root_matches(cname, fn):
    """NOALLOC_ROOTS islev adi uretilen C adiyla eslesir: `ext#` adi, sayisal son eki atilmis ATS adi ya da patsopt'un
    yol-bozulmus `<yol>_056_dats__<ad>` adi."""
    return fn in (cname, ats_name(cname), short_name(cname))


def build_full_graph(results, extras):
    """T006 cizgesi: bizim islevler + baslik/prelude/sistem basliklarindaki govdeli islevler.
    Dondurur (succ {anahtar: set(anahtar)}, ind {anahtar: dolayli cagri sayisi}, ours {anahtar})."""
    succ, ind, ours = {}, {}, set()
    for rel, defs, edges in results:
        for f, outs in edges.items():
            k = key_of(rel, defs, f)
            ours.add(k)
            succ.setdefault(k, set()).update(key_of(rel, defs, c) for c in outs)
            ind[k] = max(ind.get(k, 0), extras[rel]["ind"].get(f, 0))
    for rel, defs, edges in results:
        for name, (outs, n) in extras[rel]["hdr"].items():
            k = (None, name)
            if k in ours:
                continue
            succ.setdefault(k, set()).update(key_of(rel, defs, c) for c in outs)
            ind[k] = max(ind.get(k, 0), n)
    return succ, ind, ours


def check_noalloc(results, extras, roots, allowed=()):
    """roots: ("dosya:islev", ...); allowed: NOALLOC_RUNTIME'a dogrudan kenari serbest islevler ("dosya:islev"); hicbir
    kokten kullanilmayan satir hatadir. Dondurur (ihlaller[(kok, yol[ad...] )], hatalar[str], istatistik{kok: (erisilen, dolayli_bizim, dolayli_baslik)})."""
    succ, ind, ours = build_full_graph(results, extras)
    viol, errs, stats = [], [], {}
    unit_defs = {rel: defs for rel, defs, _ in results}
    owner = unit_of(results)
    used = set()
    for root in roots:
        rel, _, fn = root.rpartition(":")
        defs = unit_defs.get(rel)
        starts = [key_of(rel, defs, n) for n in (defs or {}) if root_matches(n, fn)]
        if not starts:
            errs.append("%s: kok bulunamadi (birim %s, islev %s); NOALLOC_ROOTS bayat ya da birim uretilemedi" %
                        (root, rel, fn))
            continue
        parent = {k: None for k in starts}
        queue = list(starts)
        sinks = []
        qi = 0
        while qi < len(queue):
            u = queue[qi]
            qi += 1
            if ALLOC_SINKS.fullmatch(u[1]):
                sinks.append(u)
                continue
            uname = "%s:%s" % (u[0] if u[0] is not None else owner.get(u[1], "?"), short_name(u[1]))
            for v in sorted(succ.get(u, ()), key=lambda x: (str(x[0]), x[1])):
                if v[1] in NOALLOC_RUNTIME and uname in allowed:
                    used.add(uname)
                    continue
                if v not in parent:
                    parent[v] = u
                    queue.append(v)
        for sk in sinks:
            path, u = [], sk
            while u is not None:
                path.append(short_name(u[1]))
                u = parent[u]
            viol.append((root, list(reversed(path))))
        stats[root] = (len(parent), sum(ind.get(k, 0) for k in parent if k in ours),
                       sum(ind.get(k, 0) for k in parent if k not in ours))
    for name in sorted(set(allowed) - used):
        errs.append("NOALLOC_ALLOWED bayat satir: %s kosarken bellek istemiyor" % name)
    return viol, errs, stats


def alloc_closure(succ, rev):
    """Tahsis eden son dugumler (ALLOC_SINKS) ve ters kenarlar (rev) boyunca onlara ulasan her dugum."""
    nodes = set(succ) | {v for vs in succ.values() for v in vs}
    alloc = {n for n in nodes if ALLOC_SINKS.fullmatch(n[1])}
    queue = list(alloc)
    while queue:
        v = queue.pop()
        for u in rev.get(v, ()):
            if u not in alloc:
                alloc.add(u)
                queue.append(u)
    return alloc


def alloc_survey(results, extras):
    """--tahsis-ozet: bizim islevlerin dogrudan cagirdigi, (baslik islevleri uzerinden) bir TAHSIS EDEN cagriya ulasan
    her ad ve onu iceren islevler. Dondurur {callee: [(birim, islev)]}."""
    succ, _, ours = build_full_graph(results, extras)
    rev = {}
    for u, vs in succ.items():
        if u in ours:
            continue
        for v in vs:
            rev.setdefault(v, set()).add(u)
    alloc = alloc_closure(succ, rev)
    found = {}
    for rel, defs, edges in results:
        for f, outs in edges.items():
            for c in outs:
                if key_of(rel, defs, c) in alloc:
                    found.setdefault(c, []).append((rel, short_name(f)))
    return found


# ---------------------------------------------------------------- T008: yigin ust siniri

def find_starts(results, root):
    """"dosya:islev" -> cizge anahtarlari (bos: kok yok)."""
    rel, _, fn = root.rpartition(":")
    defs = {r: d for r, d, _ in results}.get(rel)
    return [key_of(rel, defs, n) for n in (defs or {}) if root_matches(n, fn)]


def stack_frames(results, extras, cfg):
    """Yapilandirma cfg icin {anahtar: cerceve bayti} ve {anahtar: nitelik} (yalniz `static` olmayanlar: dynamic ...).
    Ayni baslik islevi birden cok birimde satir disi derlenmisse en buyugu."""
    fr, dyn = {}, {}
    for rel, defs, _ in results:
        for own, name, nb, qual in extras[rel].get("su", {}).get(cfg, ()):
            k = key_of(rel, defs, name) if own else (None, name)
            fr[k] = max(fr.get(k, 0), nb)
            if qual != "static":
                dyn[k] = qual
    return fr, dyn


def stack_bound(succ, fr, starts):
    """Cevrimsiz cizgede kokten en agir yol. Dugum maliyeti: cercevesi olan (satir disi derlenmis) islev icin
    fr + RET_ADDR; cercevesiz dugum (satir ici acilmis / elenmis govde ya da dis islev) 0. Satir ici acilan islevin
    yerel alani cagiraninin cercevesindedir; kenarlari yine cizgededir (yol ust siniri bozulmaz).
    Dondurur (sinir = en agir yol + RED_ZONE, yol[anahtar], erisilen kume, cevrim kenarlari)."""
    best, nxt, state, cyc = {}, {}, {}, []

    def order(u):
        return iter(sorted(succ.get(u, ()), key=lambda x: (str(x[0]), x[1])))
    for s in starts:
        if s in state:
            continue
        state[s] = 1
        st = [(s, order(s))]
        while st:
            u, it = st[-1]
            pushed = False
            for v in it:
                if v not in state:
                    state[v] = 1
                    st.append((v, order(v)))
                    pushed = True
                    break
                if state[v] == 1:
                    cyc.append((u, v))
            if pushed:
                continue
            st.pop()
            state[u] = 2
            cost = fr[u] + RET_ADDR if u in fr else 0
            b, n = 0, None
            for v in succ.get(u, ()):
                if state.get(v) == 2 and best[v] > b:
                    b, n = best[v], v
            best[u], nxt[u] = cost + b, n
    top = max(starts, key=lambda k: best.get(k, 0))
    path, u = [], top
    while u is not None:
        path.append(u)
        u = nxt.get(u)
    return best.get(top, 0) + RED_ZONE, path, set(state), cyc


def check_stack(results, extras, root, pins, stale=STACK_STALE):
    """T008: root icin her yapilandirmada sinir. pins: {yapilandirma: N} (None: yalniz olc). Dondurur
    (ihlal metinleri, {yapilandirma: (sinir, yol[(ad, cerceve)], dis islevler[ad])})."""
    succ, ind, ours = build_full_graph(results, extras)
    starts = find_starts(results, root)
    if not starts:
        return ["T008 %s: kok bulunamadi (STACK_ROOT bayat ya da birim uretilemedi)" % root], {}
    msgs, info = [], {}
    cfgs = sorted({c for r, _, _ in results for c in extras[r].get("su", {})})
    if pins is not None and set(cfgs) != set(pins):
        msgs.append("T008 %s: yapilandirmalar %s, STACK_BOUND %s" % (root, cfgs, sorted(pins)))
    for cfg in cfgs:
        fr, dyn = stack_frames(results, extras, cfg)
        bound, path, reach, cyc = stack_bound(succ, fr, starts)
        for u, v in sorted(set(cyc), key=str)[:5]:
            msgs.append("T008 %s [%s]: cevrim kenari %s -> %s; sinir tanimsiz" % (root, cfg, short_name(u[1]),
                                                                                short_name(v[1])))
        for k in sorted((k for k in reach if k in dyn), key=str):
            msgs.append("T008 %s [%s]: %s cercevesi %s (alloca/VLA); sinir hesaplanamaz" % (root, cfg, short_name(k[1]),
                                                                                         dyn[k]))
        nind = sum(ind.get(k, 0) for k in reach)
        if nind:
            msgs.append("T008 %s [%s]: kokten erisilen %d dolayli cagri (islev isaretcisi); cizge eksik, sinir gecersiz"
                        % (root, cfg, nind))
        dis = sorted(k[1] for k in reach if k not in succ)
        info[cfg] = (bound, [(short_name(k[1]), fr[k] + RET_ADDR if k in fr else 0) for k in path], dis)
        if pins is None:
            continue
        n = pins.get(cfg)
        if n is None:
            continue
        if bound > n:
            msgs.append("T008 %s [%s]: yigin ust siniri %d bayt > STACK_BOUND %d (en agir yol: %s)" % (
                root, cfg, bound, n, " -> ".join(a for a, _ in info[cfg][1][:12])))
        elif bound < n * stale:
            msgs.append("T008 %s [%s]: yigin ust siniri %d bayt, STACK_BOUND %d (%%%d altinda: sinir bayat, dusurun)" % (
                root, cfg, bound, n, int(round(stale * 100))))
    return msgs, info


# ---------------------------------------------------------------- T009: tahsis siteleri

def unit_of(results):
    """Global islev adi -> tanimlandigi birim."""
    owner = {}
    for rel, defs, _ in results:
        for n, kind in defs.items():
            if kind == "global":
                owner.setdefault(n, rel)
    return owner


def alloc_sites(results, extras):
    """T009: tahsis sitesi = bizim (prelude sablon ornegi olmayan) bir islev ve dogrudan cagirdigi, tahsis eden bir
    cagriya ulasan ad. Seffaf ara dugumler: baslik/prelude/sistem islevleri ve bizim birimlerde orneklenen prelude
    sablonlari (`prelude:array_ptr_alloc` ...): onlarin cagirani sitedir. Dondurur {"dosya:islev": set(cagri)}."""
    succ, _, ours = build_full_graph(results, extras)
    owner = unit_of(results)

    def transparent(k):
        return k not in ours or short_name(k[1]).startswith("prelude:")
    rev = {}
    for u, vs in succ.items():
        if transparent(u):
            for v in vs:
                rev.setdefault(v, set()).add(u)
    alloc = alloc_closure(succ, rev)
    sites = {}
    for u in ours:
        if transparent(u):
            continue
        hits = {short_name(v[1]) for v in succ.get(u, ()) if v in alloc}
        if hits:
            rel = u[0] if u[0] is not None else owner.get(u[1], "?")
            sites.setdefault("%s:%s" % (rel, short_name(u[1])), set()).update(hits)
    return sites


def site_callers(results, extras, sites):
    """--yigin-ozet: site -> dogrudan cagiran bizim islevler ("birim:islev")."""
    succ, _, ours = build_full_graph(results, extras)
    owner = unit_of(results)
    out = {}
    for u in ours:
        ru = u[0] if u[0] is not None else owner.get(u[1], "?")
        for v in succ.get(u, ()):
            if v in ours:
                rv = v[0] if v[0] is not None else owner.get(v[1], "?")
                k = "%s:%s" % (rv, short_name(v[1]))
                if k in sites:
                    out.setdefault(k, []).append("%s:%s" % (ru, short_name(u[1])))
    return {k: sorted(set(v)) for k, v in out.items()}


def check_alloc_sites(sites, table):
    """T009 karari: tablo disi site ve bayat satir ihlal. Dondurur ihlal metinleri."""
    msgs = []
    for s in sorted(set(sites) - set(table)):
        msgs.append("T009 %s: ALLOC_SITES disinda tahsis sitesi (cagri: %s); yalniz adli baslangic kuruculari "
                    "tahsis eder" % (s, ", ".join(sorted(sites[s]))))
    for s in sorted(set(table) - set(sites)):
        msgs.append("T009 ALLOC_SITES bayat satir: %s artik tahsis etmiyor" % s)
    return msgs


# Satirin islevine kosarken ulasan tek birim: o birim bu derlemede yoksa satir aranmaz (imlecin acilistaki cagrisi kosma degildir).
NOALLOC_USER = {"src/win_wl/shm.dats:sized": "src/surf_cpu_wl/surf_cpu_wl.dats"}


def noalloc_allowed():
    b, w = backend(), window()
    return {s: why for s, why in backend_sites(NOALLOC_ALLOWED).items() if in_build(NOALLOC_USER.get(s, s.split(":")[0]), b, w)}


def backend_sites(table):
    """ALLOC_SITES'in bu kosunun arka ucunda (MINEPAINT_BACKEND) derlenen birimlerine ait satirlari."""
    b, w = backend(), window()
    return {s: why for s, why in table.items() if in_build(s.split(":")[0], b, w)}


# ---------------------------------------------------------------- T010/T011: is parcacigi ve sinyal yok

def check_forbidden(results, extras, units=None):
    """T010/T011: bizim islevlerden (units verilirse yalniz o birimlerinkinden) erisilen, THREAD_CALLS ya da
    SIGNAL_CALLS ile eslesen her ad yolla ihlaldir. Dondurur ihlal metinleri."""
    succ, _, ours = build_full_graph(results, extras)
    owner = unit_of(results)
    starts = sorted((k for k in ours if units is None or (k[0] or owner.get(k[1])) in units),
                    key=lambda x: (str(x[0]), x[1]))
    parent = {k: None for k in starts}
    queue, qi, msgs = list(starts), 0, []
    while qi < len(queue):
        u = queue[qi]
        qi += 1
        tag = "T010" if THREAD_CALLS.fullmatch(u[1]) else "T011" if SIGNAL_CALLS.fullmatch(u[1]) else \
            "T012" if FENV_CALLS.fullmatch(u[1]) else None
        if tag:
            path, w = [], u
            while w is not None:
                path.append(w)
                w = parent[w]
            path.reverse()
            r = path[0][0] or owner.get(path[0][1], "?")
            what = {"T010": "is parcacigi/surec olusturma", "T011": "sinyal isleyicisi/sinyal",
                    "T012": "kayan nokta ortamini degistirir"}[tag]
            msgs.append("%s %s: %s cagrisi (%s): %s" % (tag, r, u[1], what, " -> ".join(short_name(k[1]) for k in path)))
            continue
        for v in sorted(succ.get(u, ()), key=lambda x: (str(x[0]), x[1])):
            if v not in parent:
                parent[v] = u
                queue.append(v)
    return msgs


def check_link_threads(texts):
    """T010 baglama: texts = [(yol, metin)] derleme duzeni dosyalari. Yorum satirlari (`#`) atlanir."""
    msgs = []
    for path, txt in texts:
        for i, line in enumerate(txt.splitlines(), 1):
            code = line.split("#", 1)[0]
            if LINK_THREAD.search(code):
                msgs.append("T010 %s:%d: is parcacigi kutuphanesi/bayragi baglaniyor: %s" % (path, i, code.strip()[:100]))
    return msgs


def check_float_flags(texts, sysflags):
    """T012 derleme duzeni: texts icinde deger degistiren kayan nokta bayragi yok (yorum `#` atlanir); sysflags
    (cmake/c_sysflags.txt metni, her derlemenin ortak listesi) FLOAT_FLAG_REQUIRED bayraklarini satir olarak icerir."""
    msgs = []
    for path, txt in texts:
        for i, line in enumerate(txt.splitlines(), 1):
            m = FLOAT_FLAG_BAD.search(line.split("#", 1)[0])
            if m:
                msgs.append("T012 %s:%d: deger degistiren kayan nokta bayragi %s" % (path, i, m.group(0)))
    have = {ln.strip() for ln in sysflags.splitlines()}
    for f in FLOAT_FLAG_REQUIRED:
        if f not in have:
            msgs.append("T012 cmake/c_sysflags.txt: zorunlu kayan nokta bayragi %s yok" % f)
    return msgs


def sysflags_text():
    with open(os.path.join(ROOT, "cmake", "c_sysflags.txt"), errors="replace") as fh:
        return fh.read()


def build_texts():
    """T010 baglama taramasi: CMakeLists.txt ve cmake/*.cmake, cmake/*.txt."""
    out = []
    paths = [os.path.join(ROOT, "CMakeLists.txt")]
    cdir = os.path.join(ROOT, "cmake")
    paths += [os.path.join(cdir, f) for f in sorted(os.listdir(cdir)) if f.endswith((".cmake", ".txt"))]
    for p in paths:
        with open(p, errors="replace") as fh:
            out.append((os.path.relpath(p, ROOT), fh.read()))
    return out

# ---------------------------------------------------------------- oz-sinama

def selftest(jobs):
    units = [("ats", os.path.join("tests", "tailcall_fixtures", "bad_nontail.dats")),
             ("ats", os.path.join("tests", "tailcall_fixtures", "good_tail.dats")),
             ("c", os.path.join("tests", "tailcall_fixtures", "bad_rec.c")),
             ("c", os.path.join("tests", "tailcall_fixtures", "good_loop.c")),
             ("ats", os.path.join("tests", "tailcall_fixtures", "intop_bad.dats")),
             ("ats", os.path.join("tests", "tailcall_fixtures", "intop_good.dats")),
             ("ats", os.path.join("tests", "tailcall_fixtures", "intop_fdiv_bad.dats")),
             ("ats", os.path.join("tests", "tailcall_fixtures", "intop_fdiv_good.dats")),
             ("ats", os.path.join("tests", "tailcall_fixtures", "intop_wide_bad.dats")),
             ("ats", os.path.join("tests", "tailcall_fixtures", "noalloc_bad.dats")),
             ("ats", os.path.join("tests", "tailcall_fixtures", "noalloc_good.dats")),
             ("ats", os.path.join("tests", "tailcall_fixtures", "noalloc_named.dats")),
             ("c", os.path.join("tests", "tailcall_fixtures", "noalloc_indirect.c")),
             ("c", os.path.join("tests", "tailcall_fixtures", "com_vtbl.c"))]
    # T008-T011 (Faz 7) fiksturleri
    units += [("c", os.path.join("tests", "tailcall_fixtures", f))
              for f in ("stack_ok.c", "stack_dyn.c", "alloc_sites.c", "runtime_bad.c")]
    # eski tests/runtime/*_unproved baglama-reddi testlerinin T003/T004 karsiliklari (UNPROVED_FIXTURES)
    units += [("ats", os.path.join("tests", "tailcall_fixtures", f)) for f in sorted(UNPROVED_FIXTURES)]
    units += [("ats", os.path.join("tests", "tailcall_fixtures", f)) for f in sorted(UOP_FIXTURES)]
    # Sonlanmayan ama kuyruk konumunda ozyineleme (src/window/events.dats app_drive kalibi) uretilen C'de goto'dur:
    # cagri cizgesinde cevrim ve T001 yoktur.
    # (tests/ast_fixtures/g11_nonterm.dats: drive_ok / drive_bad, check_ast.py selftest ile ortak fikstur)
    units += [("ats", os.path.join("tests", "ast_fixtures", "g11_nonterm.dats"))]
    results, errors, intops, extras = run_units(units, jobs, {})
    if errors:
        print('selftest: fikstur uretilemedi: %s' % errors)
        return 1
    viol, _, _ = build_and_find(results, {})
    got = {}
    for rel, n, a, _ in viol:
        got.setdefault(os.path.basename(rel), set()).add(a)
    want = {"bad_nontail.dats": {"fact_nt", "ev_nt", "od_nt"},
            "bad_rec.c": {"c_fact", "c_even", "c_odd"}}
    ok = True
    for f, w in want.items():
        g = got.get(f, set())
        st = "ok" if g == w else "HATA"
        if g != w:
            ok = False
        print("selftest %-18s bayrakli=%s beklenen=%s %s" % (f, sorted(g), sorted(w), st))
    # temiz fiksturler bos gecmemeli: beklenen islevler gercekten cozulup grafa girmis olmali
    seen = {}
    for rel, defs, _ in results:
        seen[os.path.basename(rel)] = {ats_name(n) for n in defs}
    must = {"good_tail.dats": {"fact_acc", "ev_t"}, "good_loop.c": {"c_fact_loop"}, "g11_nonterm.dats": {"drive_ok", "drive_bad"}}
    for f in ("good_tail.dats", "good_loop.c", "g11_nonterm.dats"):
        g = got.get(f, set())
        miss = must[f] - seen.get(f, set())
        st = "ok" if not g and not miss else "HATA" + (" (islev cozulmedi: %s)" % sorted(miss) if miss else "")
        if g or miss:
            ok = False
        print("selftest %-18s bayrakli=%s beklenen=[] %s" % (f, sorted(g), st))
    # T003: kotu fikstur iki kanitsiz islem (g0 toplama, dogrudan g1int_sub) bayraklanmali; iyi fikstur hic.
    gi = {}
    for rel, w, op in intops:
        if not op.startswith(("T003u:", "T007:")):     # T003u/T007 asagida ayri sinanir
            gi.setdefault(os.path.basename(rel), set()).add(op)
    for f, w in (("intop_bad.dats", {"atspre_g0int_add_int", "atspre_g1int_sub_int"}), ("intop_good.dats", set()),
                 ("intop_fdiv_bad.dats", {"T004:atspre_g0float_div_float", "T004:atspre_g0float_div_double"}),
                 ("intop_fdiv_good.dats", set()),
                 ("intop_wide_bad.dats", {"atspre_g0int_add_int32", "atspre_g0int_add_lint", "atspre_g0int_mul_lint", "atspre_g0int_mul_llint",
                                          "atspre_g0int_sub_ssize", "atspre_g0int_succ_int", "atspre_g0int_pred_int"})
                 ) + tuple(UNPROVED_FIXTURES.items()):
        g = gi.get(f, set())
        st = "ok" if g == w else "HATA"
        if g != w:
            ok = False
        print("selftest %-20s T003/T004=%s beklenen=%s %s" % (f, sorted(g), sorted(w), st))
    # T003u/T007: fikstur basina prelude disi bayrak kumesi; prelude fiksturu alti PRELUDE_UNSIGNED satirini da
    # kullanmali (bayat denetimi acik check_uops temiz donmeli).
    gu, hits_by = {}, {}
    for rel, w, op in intops:
        if op.startswith(("T003u:", "T007:")):
            b = os.path.basename(rel)
            f, ln = w.rsplit(":", 1)
            hits_by.setdefault(b, []).append((f, int(ln), op))
            if not f.startswith("{$PATSPRE}"):
                gu.setdefault(b, set()).add(op)
    for f, w in UOP_FIXTURES.items():
        g = gu.get(f, set())
        st = "ok" if g == w else "HATA"
        if g != w:
            ok = False
        print("selftest %-20s T003u/T007=%s beklenen=%s %s" % (f, sorted(g), sorted(w), st))
    pm = check_uops(hits_by.get("uintop_prelude.dats", []), PRELUDE_UNSIGNED)
    st = "ok" if not pm else "HATA %s" % pm
    if pm:
        ok = False
    print("selftest %-20s PRELUDE_UNSIGNED alti satir kullanildi, ihlal=[] %s" % ("uintop_prelude.dats", st))
    # check_uops karari (sentetik): prelude disi yer, listede olmayan prelude yeri ve bayat prelude satiri birer ihlal.
    a2 = [("src/a.dats", 1, "T007:x"), ("src/a.dats", 2, "T007:x"), ("src/a.dats", 2, "T007:x")]
    pre = ("{$PATSPRE}/DATS/p.dats", 9, "T003u:y")
    cases = (("prelude disi yer", a2, frozenset(), 1),
             ("yer yok", [], frozenset(), 0),
             ("prelude listede", [pre], frozenset([pre]), 0),
             ("prelude listede yok", [pre], frozenset(), 1),
             ("prelude bayat", [], frozenset([pre]), 1))
    for lbl, hs, pa, want in cases:
        got_n = len(check_uops(hs, pa))
        if got_n != want:
            ok = False
        print("selftest T003u/T007 %-22s ihlal=%d beklenen=%d %s" % (lbl, got_n, want, "ok" if got_n == want else "HATA"))
    # T005: dogru sahip kumesi sessiz; ikinci birimdeki ATSassume ve sahip disi birim ates eder.
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import check_rules as cr
    good = [(owner, "x_057_sats__" + name) for name, owner in cr.ASSUME_OWNERS.items()]
    g0 = check_assumes(good, True)
    g1 = check_assumes(good + [("src/ui/layout.dats", "x_057_sats__NzF")], True)
    st = "ok" if (g0, g1) == (0, 1) else "HATA"
    if st != "ok":
        ok = False
    print("selftest T005 dogru=%d ikinci_assume=%d beklenen=(0, 1) %s" % (g0, g1, st))
    # T006: kok iki cagri seviyesi asagida tahsis eden bir islev cagirir -> yolla bayraklanmali; temiz kok sessiz;
    # olmayan kok hata.
    fx = "tests/tailcall_fixtures/"
    bad_root, good_root = fx + "noalloc_bad.dats:na_root_bad", fx + "noalloc_good.dats:na_root_good"
    viol6, errs6, st6 = check_noalloc(results, extras, (bad_root, good_root, fx + "noalloc_bad.dats:na_yok"))
    by_root = {}
    for r, path in viol6:
        by_root.setdefault(r, []).append(path)
    bp = by_root.get(bad_root, [])
    bad_ok = bool(bp) and all(p[:3] == ["na_root_bad", "na_mid_bad", "na_leaf_bad"] for p in bp) and \
        all(ALLOC_SINKS.fullmatch(p[-1]) or any(ALLOC_SINKS.fullmatch(x) for x in p) for p in bp)
    good_ok = good_root not in by_root and st6.get(good_root, (0,))[0] >= 3
    missing_ok = len(errs6) == 1 and "na_yok" in errs6[0]
    for lbl, good in (("noalloc_bad (kok -> mid -> leaf -> tahsis)", bad_ok), ("noalloc_good (temiz)", good_ok),
                      ("olmayan kok (hata)", missing_ok)):
        if not good:
            ok = False
        print("selftest T006 %-44s %s" % (lbl, "ok" if good else "HATA"))
    # Adli istisna: tabloda olan islevin dogrudan calloc'u sessiz; tablosuz ayni kok ihlal; *_exn yolu tabloyla da ihlal;
    # kullanilmayan satir bayat.
    named_root, named = fx + "noalloc_named.dats:nn_root", fx + "noalloc_named.dats:nn_ask"
    v_named, e_named, _ = check_noalloc(results, extras, (named_root,), {named: ""})
    v_plain, _, _ = check_noalloc(results, extras, (named_root,))
    v_exn, e_exn, _ = check_noalloc(results, extras, (bad_root,), {fx + "noalloc_bad.dats:na_leaf_bad": ""})
    for lbl, good in (("adli istisna (dogrudan calloc sessiz)", not v_named and not e_named),
                      ("istisnasiz ayni kok (ihlal)", [p for _, p in v_plain] == [["nn_root", "nn_ask", "calloc"]]),
                      ("istisna *_exn'i kapsamaz (ihlal + bayat)", bool(v_exn) and len(e_exn) == 1)):
        if not good:
            ok = False
        print("selftest T006 %-44s %s" % (lbl, "ok" if good else "HATA"))
    ind_fx = extras.get(fx + "noalloc_indirect.c", {}).get("ind", {})
    ind_ok = ind_fx.get("ind_call") == 1 and ind_fx.get("ind_direct") == 0
    if not ind_ok:
        ok = False
    print("selftest T006 %-44s %s" % ("dolayli cagri sayaci (ind_call=1, ind_direct=0)", "ok" if ind_ok else "HATA %s" % ind_fx))
    if bp:
        print("selftest T006 ornek yol: %s" % " -> ".join(bp[0]))
    ok = selftest_runtime(results, extras) and ok
    print("check_tailcall --selftest: %s" % ("OK" if ok else "BASARISIZ"))
    return 0 if ok else 1


def selftest_runtime(results, extras):
    """T008-T011 oz-sinamasi (Faz 7). Dondurur: hepsi gecti mi."""
    ok = [True]

    def rep(lbl, good, more=""):
        if not good:
            ok[0] = False
        print("selftest %-58s %s%s" % (lbl, "ok" if good else "HATA", (" " + more) if more else ""))
    fx = "tests/tailcall_fixtures/"
    # T008: en agir yol ve sinir; sabitleme karari (sinir esit/ustunde/bayat); dynamic; dolayli; olmayan kok.
    m0, inf = check_stack(results, extras, fx + "stack_ok.c:st_root", None)
    floor = 4096 + 1024 + RED_ZONE + 3 * RET_ADDR
    for cfg in ("debug", "release"):
        b, path, _ = inf.get(cfg, (0, [], []))
        names = [a for a, _ in path]
        rep("T008 stack_ok [%s] yol st_root -> st_mid -> st_leaf, sinir >= %d" % (cfg, floor),
            not m0 and names[:3] == ["st_root", "st_mid", "st_leaf"] and b >= floor, "sinir=%d yol=%s" % (b, names))
    pins = {c: inf[c][0] for c in inf}
    for lbl, pk, want in (("sinir == STACK_BOUND sessiz", 1.0, 0), ("sinir > STACK_BOUND ihlal", 0.5, 2),
                          ("sinir < STACK_BOUND * STACK_STALE (bayat) ihlal", 2.0, 2)):
        mm, _ = check_stack(results, extras, fx + "stack_ok.c:st_root", {c: int(n * pk) for c, n in pins.items()})
        rep("T008 %s" % lbl, len(mm) == want, "ihlal=%d beklenen=%d" % (len(mm), want))
    mm, _ = check_stack(results, extras, fx + "stack_ok.c:st_root", {"debug": pins.get("debug", 0)})
    rep("T008 STACK_BOUND yapilandirma eksik ihlal", len(mm) == 1, "%s" % mm)
    md, _ = check_stack(results, extras, fx + "stack_dyn.c:sd_root", None)
    rep("T008 stack_dyn (VLA, iki yapilandirma) ihlal", len(md) == 2 and all("sd_vla" in m and "dynamic" in m for m in md),
        "%s" % md)
    mi, _ = check_stack(results, extras, fx + "noalloc_indirect.c:ind_call", None)
    rep("T008 dolayli cagri (ind_call) ihlal", len(mi) == 2 and all("dolayli" in m for m in mi), "%s" % mi)
    for f, want in (("com_ok", 0), ("com_bad_name", 2), ("com_bad_raw", 2), ("com_bad_ours", 2)):
        mc, ci = check_stack(results, extras, fx + "com_vtbl.c:" + f, None)
        rep("T008 COM yontemi (%s)" % f, len(mc) == want and all("dolayli" in m for m in mc)
            and (want or all("COM Dev_Draw" in v[2] for v in ci.values())), "%s" % mc)
    mn, _ = check_stack(results, extras, fx + "stack_ok.c:st_yok", None)
    rep("T008 olmayan kok ihlal", len(mn) == 1 and "kok bulunamadi" in mn[0])
    # T008 cevrim: sentetik cizge (a -> b -> a) kenari bildirir.
    _, _, _, cyc = stack_bound({("u", "a"): {("u", "b")}, ("u", "b"): {("u", "a")}}, {}, [("u", "a")])
    rep("T008 cevrim kenari bulunur (sentetik a -> b -> a)", len(cyc) == 1)
    # T009: tablo {as_ctor_new, as_stale}: as_rogue tablo disi, as_stale bayat; as_caller ve prelude ornegi site degil.
    sites = {k: v for k, v in alloc_sites(results, extras).items() if k.startswith(fx + "alloc_sites.c:")}
    want_sites = {fx + "alloc_sites.c:as_ctor_new", fx + "alloc_sites.c:as_rogue"}
    rep("T009 alloc_sites site kumesi {as_ctor_new, as_rogue}", set(sites) == want_sites, "%s" % sorted(sites))
    m9 = check_alloc_sites(sites, {fx + "alloc_sites.c:as_ctor_new": "", fx + "alloc_sites.c:as_stale": ""})
    rep("T009 tablo disi (as_rogue) ve bayat (as_stale) ihlal",
        len(m9) == 2 and "as_rogue" in m9[0] and "as_stale" in m9[1], "%s" % m9)
    rep("T009 tam tablo sessiz", not check_alloc_sites(sites, dict.fromkeys(want_sites, "")))
    # T010/T011: kotu fikstur dort cagri; temiz fikstur (good_loop.c, stack_ok.c) sessiz.
    mf = check_forbidden(results, extras, {fx + "runtime_bad.c"})
    got = sorted((m.split()[0], m.split()[2]) for m in mf)
    want = [("T010", "fork"), ("T010", "pthread_create"), ("T011", "sigaction"), ("T011", "signal"),
            ("T012", "_mm_setcsr"), ("T012", "fesetround")]
    rep("T010/T011/T012 runtime_bad (pthread_create, fork, signal, sigaction, fesetround, _mm_setcsr)", got == want,
        "%s" % got)
    mg = check_forbidden(results, extras, {fx + "good_loop.c", fx + "stack_ok.c"})
    rep("T010/T011 temiz fiksturler sessiz", not mg, "%s" % mg)
    ml = check_link_threads([("x.cmake", "target_link_libraries(x Threads::Threads)\n# -pthread yorum\n"),
                             ("y.cmake", "target_link_libraries(y m)\n")])
    rep("T010 baglama (Threads::Threads ihlal, yorum ve -lm sessiz)", len(ml) == 1 and "x.cmake:1" in ml[0], "%s" % ml)
    rep("T010 baglama: depo derleme duzeni temiz", not check_link_threads(build_texts()))
    mt = check_float_flags([("x.cmake", "set(F \"-O2 -ffast-math\")\n# -Ofast yorum\n"), ("y.cmake", "-ffp-contract=fast\n")],
                           "-ffp-contract=off\n")
    rep("T012 bayrak (-ffast-math, contract=fast, eksik -fno-math-errno ihlal; yorum sessiz)",
        len(mt) == 3 and "x.cmake:1" in mt[0] and "y.cmake:1" in mt[1] and "-fno-math-errno" in mt[2], "%s" % mt)
    rep("T012 bayrak: depo derleme duzeni temiz", not check_float_flags(build_texts(), sysflags_text()))
    return ok[0]


def uop_hits(intops):
    """intops'taki T003u/T007 satirlari -> check_uops girdisi [(dosya, satir, etiket:op)]."""
    out = []
    for _, where, op in intops:
        if op.startswith(("T003u:", "T007:")):
            f, ln = where.rsplit(":", 1)
            out.append((f, int(ln), op))
    return out


def check_assumes(found, owners_all=False):
    """T005: found = [(birim, ATSassume simgesi)]. Beklenen kume bu birlesimde derlenen sahiplerdir (owners_all: hepsi).
    Ihlal sayisini dondurur (satirlari yazar)."""
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import check_rules as cr
    n = 0
    by_sym = {}
    for rel, sym in found:
        by_sym.setdefault(sym, set()).add(rel)
    for sym, rels in sorted(by_sym.items()):
        name = sym.rsplit("__", 1)[-1]
        owner = cr.ASSUME_OWNERS.get(name)
        if len(rels) != 1 or owner not in rels:
            n += 1
            print("T005 %s: ATSassume %s birimlerde %s (beklenen tek sahip %s)" % (name, sym[-60:], sorted(rels), owner))
    want = [o for o in cr.ASSUME_OWNERS.values() if owners_all or in_build(o, backend(), window())]
    if len(by_sym) != len(want):
        n += 1
        print("T005 ATSassume simge sayisi %d, ASSUME_OWNERS %d (uretilen C'de eksik/fazla assume)" % (len(by_sym), len(want)))
    scan = [os.path.join(ROOT, "CMakeLists.txt")]
    for d in ("cmake", "scripts", "src", "tests"):
        for dp, _, fs in os.walk(os.path.join(ROOT, d)):
            scan += [os.path.join(dp, f) for f in fs if f.endswith((".cmake", ".sh", ".txt", ".h", ".c", ".cats"))]
    for p in scan:
        try:
            with open(p, errors="replace") as fh:
                if ASSUME_GUARD in fh.read():
                    n += 1
                    print("T005 %s: %s assume denetimini kapatir" % (os.path.relpath(p, ROOT), ASSUME_GUARD))
        except OSError:
            pass
    return n


def main(argv):
    # Bellek: her isci birim basina ~114 MB clang JSON AST'sini butun olarak ayristirir (isci basina GB'lar).
    jobs = min(int(os.environ.get("MP_GATE_JOBS", "3")), os.cpu_count() or 2)
    if "-j" in argv:
        jobs = int(argv[argv.index("-j") + 1])
    if "--selftest" in argv:
        return selftest(jobs)
    t0 = time.time()
    units = collect_units()
    results, errors, intops, extras = run_units(units, jobs, BOUNDED_RECURSION)
    viol, stale, ncyc = build_and_find(results, BOUNDED_RECURSION)
    n = 0
    for rel, err in errors:
        n += 1
        print("T002 %s: C uretilemedi/cozulemedi, ozyineleme denetlenemedi (%s)" % (rel, err))
    for rel, cname, a, comp in viol:
        n += 1
        others = [x for x in comp if x != cname]
        how = "oz" if not others else "karsilikli: " + ", ".join(others[:6])
        print("T001 %s:%s (ATS: %s) [%s]" % (rel, cname, a, how))
    for s in stale:
        n += 1
        print("T001 BOUNDED_RECURSION bayat satir: %s artik ozyinelemeli degil" % s)
    n += check_assumes([(rel, op[5:]) for rel, _, op in intops if op.startswith("T005:")])
    umsgs = check_uops(uop_hits(intops), PRELUDE_UNSIGNED)
    for m in umsgs:
        print(m)
    n += len(umsgs)
    for rel, where, op in intops:
        if op.startswith(("T005:", "T003u:", "T007:")):
            continue
        n += 1
        if op.startswith("T004:"):
            print("T004 %s: %s (%s) kayan bolme %s disinda; bolen NzF(s) ile sys/nzfloat.sats nzf_div / posf_* "
                  "kurucularindan gecmeli" % (rel, where, op[5:], FLOAT_DIV_OWNER))
            continue
        print("T003 %s: %s (%s) tasmasi tipte kanitlanmamis int islemi; %s islemlerini kullanin" % (rel, where, op, BOUNDED_INT_HATS))
    viol6, errs6, stats6 = check_noalloc(results, extras, NOALLOC_ROOTS, noalloc_allowed())
    for e in errs6:
        n += 1
        print("T006 %s" % e)
    for root, path in viol6:
        n += 1
        print("T006 %s: kok tahsis eden bir cagriya ulasiyor: %s" % (root, " -> ".join(path)))
    msgs8, info8 = check_stack(results, extras, STACK_ROOT, STACK_BOUND)
    sites9 = alloc_sites(results, extras)
    rest = msgs8 + check_alloc_sites(sites9, backend_sites(ALLOC_SITES)) + check_forbidden(results, extras) + \
        check_link_threads(build_texts()) + check_float_flags(build_texts(), sysflags_text())
    for m in rest:
        print(m)
    n += len(rest)
    if "--yigin-ozet" in argv:
        for root in (STACK_ROOT,) + STACK_INFO_ROOTS:
            _, inf = (msgs8, info8) if root == STACK_ROOT else check_stack(results, extras, root, None)
            for cfg, (b, path, dis) in sorted(inf.items()):
                print("T008 ozet %s [%s]: sinir %d bayt (yol %d dugum, dis islev %d); en agir yol:" % (
                    root, cfg, b, len(path), len(dis)))
                for a, c in path:
                    if c:
                        print("    %6d  %s" % (c, a))
                print("T008 ozet %s [%s]: cercevesi sayilmayan dis islevler: %s" % (root, cfg, " ".join(dis)))
        callers = site_callers(results, extras, sites9)
        for s, cs in sorted(sites9.items()):
            print("T009 site %s: %s; cagiranlar: %s" % (s, ", ".join(sorted(cs)), ", ".join(callers.get(s, [])) or "-"))
    if "--tahsis-ozet" in argv:
        for c, who in sorted(alloc_survey(results, extras).items()):
            cs = sorted({"%s:%s" % (r, f) for r, f in who})
            print("tahsis eden cagri %s: %d yerde; dogrudan iceren islevler: %s" % (short_name(c), len(who), ", ".join(cs)))
    if "--ozet" in argv:
        for root, (nr, ni, nh) in sorted(stats6.items()):
            print("T006 ozet %s: erisilen islev %d, dolayli cagri (bizim) %d, dolayli cagri (baslik) %d" % (root, nr, ni, nh))
    if "--ozet" in argv:
        nf = sum(len(d) for _, d, _ in results)
        ne = sum(len(o) for _, _, e in results for o in e.values())
        print("ozet: %d islev, %d cagri kenari, %d cevrim (SCC), %.1fs, -j %d" % (nf, ne, ncyc, time.time() - t0, jobs))
    print("check_tailcall: %d birim, %d ihlal" % (len(units), n))
    return 1 if n else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
