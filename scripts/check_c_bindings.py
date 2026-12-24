#!/usr/bin/env python3
"""C baglama imzasi kapisi (G18): her `= "mac#..."` (ve ATS'te gerceklenmeyen `ext#`) bildiriminin parametre
sayisi, tip sinifi (tamsayi / kayan / isaretci / yapi / void) ve tamsayi/kayan genisligi clang'in gordugu C
bildirimiyle ayni olmalidir.

Yontem: cmake/c_sysflags.txt bayraklarini (sistem basliklari ve -DATS_MEMALLOC_LIBC; CMake ile ayni liste; src/ altinda
elle yazilmis C yoktur) ve uretilen birimlerin onekini
(ATS calisma zamani + prelude CATS; kanitli int/kayan ilkeller prelude'un kendi atspre_g0int_*_int32 / atspre_g0float_div_*
islevleridir) iceren bir sonda birimi
`clang -Xclang -ast-dump=json -fsyntax-only` ile cozulur; ust duzey FunctionDecl dugumlerinin parametre
tipleri (desugaredQualType) ATS imzasiyla karsilastirilir. Makrolar `clang -E -dM` ile okunur.
ATS tarafi: `|` oncesi kanit parametreleri silinir; `!T`, `T >> U` -> T; `&T` -> isaretci; int/bool/uint ->
tamsayi 32, char/uchar/byte -> 8, lint/ulint/llint/size_t/ssize_t -> 64, float/double -> kayan 32/64,
ptr/string/soyut kutulu tipler (abstype/absvtype/datatype/datavtype) -> isaretci, @(...)/@{...} -> yapi.

Kurallar:
  B001 cozulemeyen sembol (C'de bildirim yok); derleyici yerlesigi (`__builtin_*`) yalniz C_BUILTINS tablosundan, imzasi
       tablodaki libm ikizinin bildirimiyle denetlenir; bayat C_BUILTINS satiri da B001
  B002 fonksiyon-benzeri makroya baglama (C_MACRO_BINDINGS listesinde gerekceyle degilse); listede olup
       artik makro olmayan satir da hatadir
  B003 parametre sayisi farkli (degisken arguman listeli C'de sabit parametreler)
  B004 tip sinifi farkli (tamsayi/kayan/isaretci/yapi/void)
  B005 genislik farkli (ayni sinif)
  B006 ATS tipi cozulemedi (siniflandirilamadi)
  B008 `typedef T = $extype_struct "C tipi" of { alan = ATS tipi, ... }`: her alan C tipinde ayni adla var olmali ve
       sinifi uymali (derleme zamani _Static_assert, ayni sonda bayraklariyla): tamsayi (int/uint/lint/ulint/llint/
       ullint/sint/usint/char/schar/uchar/size_t/ssize_t) -> C tamsayisi, ayni genislik ve isaret; float/double -> C
       kayan, ayni genislik; ptr/string/Stropt0 -> C isaretcisi (dizi degil); `@[T][N]` -> N elemanli C dizisi, eleman
       T kuralina gore; baska bir `$extype_struct` typedef'i -> adlandirilmis C tipiyle uyumlu (adsiz struct/union
       dizgesi icin ayni boyutlu record/union; alanlari kendi typedef'inde denetlenir). Siniflandirilamayan alan B008.
  B007 `$extval(int(N), "C ifadesi")`: deger tam N olmali (statik boyut/bit sabitleme).
  B007 `$extval(T, "C ifadesi")` sabiti: ifade C'de (ayni sonda biriminde) tamsayi sabit ifadesi degil ya da degeri
       ATS tamsayi tipi T'nin araligina sigmiyor (derleme zamani _Static_assert ile denetlenir); T tamsayi degilse B006.
       Ayrica ATS `int` / bounded_int.hats'in `atspre_g0int_*_int32` baglamalari icin sizeof(int) == 4 ve
       atstype_int32'nin `int` olmasi (LP64) derleme zamaninda denetlenir; saglanmazsa B007 (int_genislik).
       bounded_uint.hats icin sizeof(unsigned int) == 4, atstype_uint32 ve atstype_uint `unsigned int`, atstype_uintptr ==
       atstype_size (size_t) ayni sondada denetlenir (B007 uint_genislik).
  B009 etki eki iddiasi: ATS'te gerceklenmeyen her `ext#`/`mac#` baglamasi, etki eki "tum etkiler"den azini iddia ediyorsa
       (`:<>`, `:<!wrt>` ya da `!exn,!ref,!wrt` disinda herhangi bir acik kume) EFFECT_CLAIMS tablosunda ATS adiyla yer almali
       ve eki tablodaki satirla birebir ayni olmali (satir basina C tarafinin dogrulugu icin saglamasi gereken sozlesme notu
       zorunlu). Tabloda olmayan ya da eki farkli baglama engelleyici ihlaldir; eslesen baglamasi kalmayan (ya da kapsam
       disina cikan) satir bayat satirdir (B009). Etki eki olmayan (tum etkiler) ve `:<!exn,!ref,!wrt>` (projenin G/C
       baglamalari icin tum-etki yazimi; `!ntm` ATS'in C govdesi icin denetlemedigi etkidir) kapsam disidir.
  B010 bilinen tekil guvenler (Faz 6 madde 3; kapatilamaz, tabloya yazilir): KNOWN_TRUST'taki C hedefine (memcpy,
       XGetEventData, atspre_add_ptr_bsz, atspre_ptr_is_null/isnot_null, sabit donuslu Xlib islevleri, XDefaultScreen/XRootWindow) baglama yalniz
       satirin izinli dosyalarinda olabilir ve her satirin en az bir baglamasi olmalidir (bayat satir B010). Satir notu
       C tarafinin saglamasi gereken sozlesmedir (tip sisteminin disinda kalan anlam).
Ayni genislikte isaret farki yalniz not olarak sayilir (`--notlar` ile yazilir).
Kip: RULE_MODE; `--strict` hepsini engelleyici yapar. `--ozet` kural basina sayi verir.
"""
import json
import os
import re
import subprocess
import sys
import tempfile
from collections import Counter

sys.dont_write_bytecode = True   # scripts/__pycache__ birakma
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from check_rules import mask_source  # noqa: E402
from cflags import OSES, cc as target_cc, combos, os_name, os_of, sysflags  # noqa: E402  (cmake/c_sysflags.txt: tek bayrak listesi)

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SRC = os.path.join(ROOT, "src")

# Tum kurallar engelleyicidir (ihlal 0). Yeni kural ihlalliyken eklenecekse "report" ile baslar.
RULE_MODE = {"B010": "block", "B001": "block", "B002": "block", "B003": "block", "B004": "block", "B005": "block", "B006": "block",
             "B007": "block", "B008": "block", "B009": "block"}

# Fonksiyon-benzeri makroya bilincli baglamalar: C adi -> gerekce. Artik makro olmayan satir hatadir.
C_MACRO_BINDINGS = {
    "atspre_g1int2int_int_int": "prelude: ((atstype_int)(x)); tek argumani bir kez degerlendirir (win_wl/posix.sats fd_num, fd_absent)",
    "LOWORD": "minwindef.h: ((WORD)(((DWORD_PTR)(l)) & 0xffff)); saf, tek argumani bir kez degerlendirir (win_win32/win32.sats)",
    "HIWORD": "minwindef.h: ((WORD)((((DWORD_PTR)(l)) >> 16) & 0xffff)); saf, tek argumani bir kez degerlendirir (win_win32/win32.sats)",
}

# Derleyici yerlesiklerine (`__builtin_*`) baglamalar: clang AST'inde bildirimleri yoktur; imza ayni anlamli libm islevinin
# (math.h, c_sysflags.txt `-include math.h`) bildirimiyle denetlenir. Yerlesik adi -> (imza ikizi, gerekce). Yalniz bu
# tablodakiler (kullanici onayli) baglanabilir: tabloda olmayan `__builtin_` baglamasi ve eslesen baglamasi kalmayan satir B001.
C_BUILTINS = {
    "__builtin_sqrt": ("sqrt", "sys/fmath.dats mp_sqrt (fm_hypotf): -fno-math-errno (c_sysflags.txt) altinda tek vsqrtsd komutu; libm'e dusmez"),
    "__builtin_sqrtf": ("sqrtf", "sys/fmath.dats mp_sqrtf: -fno-math-errno (c_sysflags.txt) altinda tek vsqrtss komutu; libm'e dusmez"),
}

# B009: etki eki "tum etkiler"den az olan (yani `:<>`, `:<!wrt>` ya da baska bir acik kume) ve ATS'te gerceklenmeyen
# baglamalarin tek tablosu. Anahtar: ATS adi (C adi degil: sscanf_*, c_snprintf_* ve atspre_* makrolari birden cok farkli
# ATS imzasinin ayni C adina baglanir; her imzanin etki iddiasi ayri olculur). Deger: (izinli etki eki, C tarafinin iddiayi
# dogru kilmak icin saglamasi gereken sozlesme). Ek, tablodaki metinle birebir ayni olmali; baska bir ek (ornegin `:<>` yerine
# `:<!wrt>` ya da tersi) yazilmis baglama engelleyici ihlaldir.
FULL_EFFECT = "!exn,!ref,!wrt"   # projenin G/C baglamalari icin tum-etki yazimi; kapsam disi
_NULLCMP = (":<>", "prelude atspre_ptr_is_null/isnot_null: yalniz isaretci degerini karsilastirir; bellege dokunmaz")
_PTRADD = (":<>", "prelude atspre_add_ptr_bsz: yalniz adres aritmetigi (ofs tipte 0); bellege dokunmaz")
_CALLOC = (":<!wrt>", "calloc (ATS libc ayiricisi): sifirli yeni blok ya da hata satiri + exit(1); baska bellege dokunmaz")
_PROVED = (":<>", "prelude atspre_g0int_*_int32: saf int32 aritmetigi; tasma/sifira bolme ATS tipinde onlenmis (sys/bounded_int.hats)")
_PROVED_W = (":<>", "prelude atspre_g0int_mul_llint: saf 64 bit (long long) carpim; sonuc ATS tipinde [-2^53, 2^53], tasma yok (sys/bounded_int.hats)")
_PROVED_U = (":<>", "prelude atspre_g0uint_*_uint32 / _uintptr: saf isaretsiz aritmetik; tasma (sarma) ve kaydirma genisligi ATS tipinde onlenmis (sys/bounded_uint.hats)")
_FDCMP = (":<>", "prelude atspre_g1int_isgtez/isltz_int: yalniz dosya tanitici sayisinin isaretini sinar; dosyaya dokunmaz")
_FDNUM = (":<>", "prelude atspre_g1int2int_int_int: int -> int kimlik donusumu; deger tipte ayni indekstedir, dosyaya dokunmaz")
_BOGET = (":<>", "gbm_bo_v ile kilitli tamponun olusturulurken belirlenen ozelligini okur; durum degistirmez")
_WORD16 = (":<>", "LOWORD/HIWORD: 64 bit degerin 16 biti, WORD (isaretsiz 16 bit) -> int; sonuc her girdide [0, 65535] (w32.words)")
_PTREQ = (":<>", "prelude atspre_eq_ptr_ptr: yalniz iki isaretci degerini karsilastirir; bellege dokunmaz")
_COMREL = (":<!wrt>", "IUnknown::Release: dogrusal tutamac tuketilir (bagli nesne sayisi tipte); basvuru sayisini dusurur, baska ATS bellegine dokunmaz")
_NULLVAL = (":<>", "prelude atspre_ptr_null: NULL sabiti; nesnesiz tutamac (b = 0)")
_BLOBGET = (":<>", "ID3DBlob'un kurulusta belirlenen adresini / boyunu okur; durum degistirmez; tutamac odunc")
_NZF = (":<>", "prelude atspre_g0float_div_*: saf IEEE bolme; sifira bolmeyi NzF tipi onler, yazma yok")
_SSCANF = (":<!wrt>", "yalniz &-argumanlara ve errno'ya yazar; bicim <-> arguman uyumu guvenilir (B003-B005 yalniz sayi/genislik denetler)")
_SNPRINTF = (":<!wrt>", "yalniz verilen tampona (en cok n bayt) yazar; bicim <-> arguman uyumunu G18f denetler")
_GETTER = (":<>", "Display alanini okuyan istemci tarafi islev (sunucuya gitmez); odunc alinan canli Display ister")
EFFECT_CLAIMS = {
    # derleyici yerlesikleri (sys/fmath.dats; uygulamanin kullandigi tum libm islevleri ATS'e tasindi, -lm yok)
    "mp_sqrt": (":<>", "__builtin_sqrt: -fno-math-errno (cmake/c_sysflags.txt) altinda tek vsqrtsd komutu, IEEE dogru yuvarlama; "
                       "libm'e dusmez, errno yazmaz, bellege dokunmaz"),
    "mp_sqrtf": (":<>", "__builtin_sqrtf: -fno-math-errno (cmake/c_sysflags.txt) altinda tek vsqrtss komutu, IEEE dogru yuvarlama; "
                        "libm'e dusmez, errno yazmaz, bellege dokunmaz"),
    # sscanf / snprintf / dizge / bellek kopyalama
    "sscanf_i": _SSCANF, "sscanf_f": _SSCANF, "sscanf_fff": _SSCANF, "sscanf_ifff": _SSCANF,
    "c_snprintf_d": _SNPRINTF, "c_snprintf_i": _SNPRINTF, "c_snprintf_ddd": _SNPRINTF, "c_snprintf_iddd": _SNPRINTF,
    "c_snprintf_ss": _SNPRINTF,
    "c_strnlen": (":<>", "NUL'la biten dizgeyi en cok cap bayt okur; yazmaz (ATS string her zaman NUL'ludur)"),
    "c_strncpy": (":<!wrt>", "en cok n bayt yazar, dizge n'den uzunsa NUL eklemez (ATS tarafi muhurler); yalniz dst'ye yazar"),
    "c_memcpy": (":<!wrt>", "yalniz dst'ye n bayt yazar; src/dst ortusmez (G31 denetler)"),
    # ayirici
    "tile_px_calloc": _CALLOC, "image_px_calloc": _CALLOC, "cells_calloc": _CALLOC,
    "mp_proved_byte": (":<>", "prelude atspre_int2uchar0: C (unsigned char) donusumu; 0 <= b <= 255 imzada, deger korunur"),
    "XIFreeDeviceInfo": (":<!wrt>", "istemci tarafi serbest birakma (sunucuya gitmez); DevListAt tuketilir"),
    # Wayland soketi (win_wl/posix.sats): tanitici sayisi
    "fd_ok": _FDCMP, "fd_none": _FDCMP, "fd_absent": _FDNUM, "fd_num": _FDNUM,
    "hwnd_is_open": _NULLCMP, "hwnd_is": _PTREQ,
    "wparam_lo": _WORD16, "wparam_hi": _WORD16, "lparam_lo": _WORD16, "lparam_hi": _WORD16,
    # Windows bekleme zamanlayicisi (os_win/win.sats)
    "timer_is_open": _NULLCMP, "c_timer_drop_null": _NULLCMP,
    # Direct3D 11 (gfx_dx/d3d.sats): COM basvurusu, NULL sinamalari, derlenmis golgelendiricinin salt okunur alanlari
    "dev_release": _COMREL, "ctx_release": _COMREL, "chain_release": _COMREL, "com_release": _COMREL, "back_release": _COMREL,
    "view_release": _COMREL, "blob_release": _COMREL,
    "com_none": _NULLVAL, "view_none": _NULLVAL,
    "com_absent": _NULLCMP, "back_absent": _NULLCMP, "view_absent": _NULLCMP, "blob_absent": _NULLCMP,
    "blob_code": _BLOBGET, "blob_size": _BLOBGET,
    # EGL/GBM (surf_gl_wl): NULL sinamalari, acik birakilan tanitici, kilitli karenin degismeyen ozellikleri
    "gpu_abandon": _NULLCMP, "dev_drop_null": _NULLCMP, "fd_keep": _FDNUM,
    "gbm_bo_get_plane_count": _BOGET, "gbm_bo_get_stride": _BOGET, "gbm_bo_get_offset": _BOGET, "gbm_bo_get_modifier": _BOGET,
    # prelude makrolari / isaretci yardimcilari
    "file_is_open": _NULLCMP, "c_file_drop_null": _NULLCMP, "display_isnot_null": _NULLCMP, "display_drop_null": _NULLCMP,
    "vis_isnot_null": _NULLCMP, "vis_drop_null": _NULLCMP, "devlist_isnot_null": _NULLCMP, "devlist_drop_null": _NULLCMP,
    "gc_isnot_null": _NULLCMP, "gc_drop_null": _NULLCMP,
    "glctx_isnot_null": _NULLCMP, "glctx_drop_null": _NULLCMP,
    "vis_addr": _PTRADD, "devlist_addr": _PTRADD,
    "mp_proved_add_int": _PROVED, "mp_proved_sub_int": _PROVED, "mp_proved_mul_int": _PROVED, "mp_proved_neg_int": _PROVED,
    "mp_proved_div_int": _PROVED, "mp_proved_nmod_int": _PROVED,
    "mp_proved_mul_llint": _PROVED_W,
    "mp_proved_uadd_uint": _PROVED_U, "mp_proved_umul_uint": _PROVED_U, "mp_proved_ulsl_uint": _PROVED_U,
    "mp_proved_zsucc_size": _PROVED_U,
    "mp_nzf_div_float": _NZF, "mp_nzf_div_double": _NZF,
    # Xlib okuyucular
    "XInitImage": (":<!wrt>", "libX11 ImUtil.c: istemci tarafi; yalniz verilen XImage'in islev isaretcilerini yazar"),
    "XDefaultScreen": _GETTER, "XRootWindow": _GETTER, "XDefaultRootWindow": _GETTER,
    "XResourceManagerString": _GETTER,
}


# B010: C hedefi -> (izinli dosyalar, sozlesme). Tip sisteminin gormedigi, C tarafinin anlamina dayanan tekil guvenler.
_XRET = "sabit donus (libX11 kaynagi): beklenen deger -> devam, baska deger XlibRet ile tipli sonuc ve tek satir log"
KNOWN_TRUST = {
    "memcpy": (("src/win_x11/xlib_copy.dats",),
               "Xlib'in dondurdugu dizi kendi sayim alani kadar ogeyi gecerli bellekte tutar; xcopy_* yalniz o siniri okur"),
    "XGetEventData": (("src/win_x11/x_io.sats",),
                      "True donusunde cookie.data XFreeEventData'ya kadar canli ve gecerlidir (RAW_LIVE yetkisi)"),
    "atspre_add_ptr_bsz": (("src/win_x11/x_io.sats",),
                           "vis_addr/devlist_addr: dogrusal tutamacin adresi + 0 = Xlib'in verdigi dizinin basi"),
    "atspre_ptr_is_null": (("src/win_x11/x_io.sats", "src/surf_gl_x11/glx.sats", "src/surf_gl_wl/gbm.sats", "src/sys/stdio.sats", "src/os_win/win.sats",
                            "src/gfx_dx/d3d.sats"),
                           "*_drop_null, *_absent: NULL tutamac kaynak tasimaz; testin dogru donusu tutamaci guvenle dusurur"),
    "atspre_ptr_isnot_null": (("src/win_x11/x_io.sats", "src/surf_gl_x11/glx.sats", "src/surf_gl_wl/egl.sats", "src/sys/stdio.sats", "src/win_win32/hwnd.sats", "src/os_win/win.sats"),
                              "*_isnot_null: p != 0 testi; tipte l > null verir"),
    "atsruntime_calloc_libc_exn": (("src/gfx_cpu/mem.sats",),
                                   "sifir baytlar dort indeksli baytli pikselin (dolgusuz) gecerli degeridir: TilePixelI(0, 0, 0, 0), "
                                   "WinPixelI(0, 0, 0); sifir baytli isaretci NULL'dur (POSIX): bos tile yeri; tahsis basarisizsa donmez"),
    "XGetVisualInfo": (("src/win_x11/x_io.sats",),
                       "libX11 VisUtil.c: sablonun yalniz maskede secilen alanlarini okur; donen dizi XFree ile birakilir"),
    "XCreateGC": (("src/win_x11/x_io.sats",), "valuemask 0 iken values okunmaz (NULL gecerli); NULL donus = tahsis hatasi"),
    "XFreeGC": (("src/win_x11/x_io.sats",), "1 " + _XRET),
    "XInitImage": (("src/win_x11/x_io.sats",), "yapinin alanlari sabit ve tutarliysa 1 dondurur (libX11 ImUtil.c)"),
    "XPutImage": (("src/win_x11/x_io.sats",),
                  "yalniz [src, src + boyut) piksellerini okur; aralik goruntu icinde tiptedir (win_x11/image.sats image_put); "
                  "donus 0, baska deger sonraki karede tam gonderim"),
    "XCloseDisplay": (("src/win_x11/x_io.sats",), "0 " + _XRET),
    "XFree": (("src/win_x11/x_io.sats",), "1 " + _XRET),
    "XStoreName": (("src/win_x11/x_io.sats",), "1 " + _XRET),
    "XFreeCursor": (("src/win_x11/x_io.sats",), "1 " + _XRET),
    "XNextEvent": (("src/win_x11/x_io.sats",), "0 " + _XRET),
    "XPeekEvent": (("src/win_x11/x_io.sats",), "1 " + _XRET),
    "XMapWindow": (("src/win_x11/x_io.sats",), "1 " + _XRET),
    "XDefineCursor": (("src/win_x11/x_io.sats",), "1 " + _XRET),
    "XDestroyWindow": (("src/win_x11/x_io.sats",), "1 " + _XRET),
    "XDefaultScreen": (("src/win_x11/x_io.sats",),
                       "libX11 Macros.c: Display'in default_screen alanini dondurur, 0 <= s < ScreenCount (sunucuya gitmez)"),
    "XRootWindow": (("src/win_x11/x_io.sats",),
                    "libX11 Macros.c: gecerli s icin o ekranin kok penceresi; tek cagiran s'yi XDefaultScreen'den alir"),
    "XResourceManagerString": (("src/win_x11/x_io.sats",),
                               "libX11 Xrm.c: Display'in xdefaults alanini dondurur (XOpenDisplay aninda okunan "
                               "RESOURCE_MANAGER kok ozelliginin NUL'lu kopyasi ya da NULL; sunucuya gitmez); bellek "
                               "Display'e aittir, XCloseDisplay'e dek gecerli, cagiran birakmaz; yalniz resource_copy "
                               "NULL testinden sonra xcopy_cstr ile en cok n bayt kopyalar"),
}


def check_known_trust(binds, table):
    """B010; dondurur [(kural, dosya, metin)]."""
    res, seen = [], set()
    for b in binds:
        row = table.get(b[4])
        if row is None:
            continue
        seen.add(b[4])
        if b[0] not in row[0]:
            res.append(("B010", b[0], "B010 %s:%d %s -> %s: bilinen guven yalniz %s icinde baglanir" % (
                b[0], b[1], b[3], b[4], ", ".join(row[0]))))
    for c in sorted(set(table) - seen):
        res.append(("B010", "", "B010 KNOWN_TRUST bayat satir: %s baglamasi yok" % c))
    return res


def effect_claim(b):
    """Baglamanin B009 kapsamindaki etki eki (`:<..>` metni) ya da None (tum etkiler / ek yok)."""
    eff = b[8]
    if eff is None or eff in (FULL_EFFECT, "!all", "all"):
        return None
    return ":<%s>" % eff


def check_effect_claims(binds, table):
    """B009; dondurur [(kural, dosya, metin)]."""
    res = []
    live = {}
    for b in binds:
        claim = effect_claim(b)
        if claim is None:
            continue
        live.setdefault(b[3], []).append((b, claim))
        row = table.get(b[3])
        where = "%s:%d %s -> %s" % (b[0], b[1], b[3], b[4])
        if row is None:
            res.append(("B009", b[0], "B009 %s: %s etki eki EFFECT_CLAIMS tablosunda yok (sozlesme notuyla eklenmeli)" % (where, claim)))
        elif row[0] != claim:
            res.append(("B009", b[0], "B009 %s: etki eki %s, tablodaki izinli ek %s" % (where, claim, row[0])))
    for name in sorted(table):
        if name not in live:
            res.append(("B009", "", "B009 EFFECT_CLAIMS bayat satir: %s eslesen kapsam ici baglama yok (kalkti, ATS'te gerceklendi ya da tum-etki oldu)" % name))
        elif not table[name][1].strip():
            res.append(("B009", "", "B009 EFFECT_CLAIMS satiri %s: sozlesme notu bos" % name))
    return res


INT_W = {
    "int": 32, "uint": 32, "bool": 32, "sint": 16, "usint": 16, "char": 8, "uchar": 8, "schar": 8, "byte": 8,
    "lint": 64, "ulint": 64, "llint": 64, "ullint": 64, "size_t": 64, "ssize_t": 64, "intptr": 64, "uintptr": 64,
    "int8": 8, "uint8": 8, "int16": 16, "uint16": 16, "int32": 32, "uint32": 32, "int64": 64, "uint64": 64,
    "nat": 32, "pos": 32, "Nat": 32, "Int": 32, "natLt": 32, "natLte": 32, "Size_t": 64, "sizeLt": 64,
}
LONG_NAMES = ("lint", "ulint")   # ATS'te C `long`: LP64'te 64, LLP64'te (Windows) 32 bit
UNSIGNED = {"uint", "usint", "uchar", "byte", "ulint", "ullint", "size_t", "uintptr", "uint8", "uint16", "uint32", "uint64", "Size_t", "sizeLt"}
FLT_W = {"float": 32, "double": 64, "ldouble": 128}
PTR_NAMES = {"ptr", "Ptr", "Ptr0", "Ptr1", "cPtr0", "cPtr1", "string", "String", "String0", "String1", "Stropt0", "Stropt1",
             "stropt", "strptr", "Strptr0",
             "Strptr1", "strnptr", "ref", "arrayref", "arrayptr", "FILEref", "FILEptr", "cptr", "boxed"}
PROOF_DECL = ("absview", "absprop", "dataprop", "dataview", "absviewt@ype")
BOXED_DECL = ("abstype", "absvtype", "absviewtype", "datatype", "datavtype", "dataviewtype")
ALIAS_DECL = ("typedef", "vtypedef", "viewtypedef", "stadef", "abst@ype", "absvt@ype", "abstflat", "absvtflat")

BIND_RE = re.compile(r'"(mac|ext|sta)#(\w*)"')
DECL_KW_RE = re.compile(r"\b(?:fun|fn|fnx|val)\s")
TYDECL_RE = re.compile(r"^[ \t]*(%s)\s+(\w+)\s*(?:\([^)]*\))?\s*(?:=\s*(.*))?$" % "|".join(
    re.escape(k) for k in PROOF_DECL + BOXED_DECL + ALIAS_DECL), re.M)


def rel(p):
    return os.path.relpath(p, ROOT)


def load_ats():
    out = {}
    for d, _, fs in os.walk(SRC):
        for f in sorted(fs):
            if f.endswith((".dats", ".sats", ".hats")):
                p = os.path.join(d, f)
                with open(p, encoding="utf-8", errors="replace") as fh:
                    code, bare, _ = mask_source(fh.read(), True)
                out[rel(p)] = (code, bare)
    return out


def match_close(s, i):
    """s[i] acan parantez; eslesen kapanisin indeksi."""
    pairs = {"(": ")", "[": "]", "{": "}"}
    stack = []
    for k in range(i, len(s)):
        c = s[k]
        if c in pairs:
            stack.append(pairs[c])
        elif stack and c == stack[-1]:
            stack.pop()
            if not stack:
                return k
    return len(s) - 1


def split_top(s, sep):
    out, depth, cur = [], 0, []
    for c in s:
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        if c == sep and depth == 0:
            out.append("".join(cur))
            cur = []
        else:
            cur.append(c)
    out.append("".join(cur))
    return out


def parse_decl(text):
    """`fun NAME{..}(params): ret` -> (ad, [param_tipleri], donus_tipi) ya da None."""
    m = re.match(r"\s*(?:fun|fn|fnx)\s+((?:\{[^}]*\}\s*)*)(\w+)\s*", text)
    if not m:
        return None
    name = m.group(2)
    i = m.end()
    tyvars = {}
    while i < len(text) and text[i] in "{ \t\n":
        if text[i] == "{":
            k = match_close(text, i)
            for q in split_top(text[i + 1: k].split("|")[0], ";"):
                mm = re.match(r"\s*([\w\s,]+):\s*([\w@]+)", q)
                if mm:
                    for v in mm.group(1).split(","):
                        tyvars[v.strip()] = mm.group(2)
            i = k + 1
        else:
            i += 1
    if text.startswith(".<", i):
        i = text.find(">.", i) + 2
        while i < len(text) and text[i] in " \t\n":
            i += 1
    if i >= len(text) or text[i] != "(":
        return None
    j = match_close(text, i)
    params = text[i + 1: j]
    rest = text[j + 1:]
    rm = re.match(r"\s*:\s*(.*)$", rest, re.S)
    ret = rm.group(1) if rm else "void"
    em = re.match(r"^<([^>]*)>\s*", ret)
    effect = re.sub(r"\s+", "", em.group(1)) if em else None   # B009: `:<>` -> "", `:<!wrt>` -> "!wrt", yoksa None
    ret = re.sub(r"^<[^>]*>\s*", "", ret)   # etki eki `:<>` / `:<!wrt>` donus tipinin parcasi degildir
    parts = split_top(params, "|")
    params = parts[-1]
    plist = [p.strip() for p in split_top(params, ",") if p.strip()]
    types = []
    for p in plist:
        kv = split_top(p, ":")
        types.append(kv[1].strip() if len(kv) > 1 and re.match(r"^\s*\w+\s*$", kv[0]) else p)
    return name, types, ret.strip(), tyvars, effect


class AtsTypes:
    def __init__(self, srcs, os_=None):
        self.os_ = os_ or os_name()   # hedef: lint/ulint genisligi
        self.kind = {}
        self.alias = {}
        for _, (_, bare) in srcs.items():
            for m in TYDECL_RE.finditer(bare):
                kw, name, rhs = m.group(1), m.group(2), (m.group(3) or "").strip()
                if kw in PROOF_DECL:
                    self.kind[name] = "proof"
                elif kw in BOXED_DECL:
                    self.kind[name] = "boxed"
                elif rhs:
                    self.alias[name] = rhs
                else:
                    self.kind[name] = "unknown"

    def classify(self, t, depth=0):
        """(sinif, genislik, isaretsiz) ; sinif: int/float/ptr/struct/void/proof/unknown"""
        t = t.strip()
        if depth > 12:
            return ("unknown", 0, False)
        while t.startswith("!"):
            t = t[1:].strip()
        if ">>" in t:
            t = t.split(">>")[0].strip()
        if t.startswith("&"):
            return ("ptr", 64, False)
        while t.startswith(("[", "#[")):
            k = t.index("[")
            t = t[match_close(t, k) + 1:].strip()
        if t.startswith("(") and match_close(t, 0) == len(t) - 1:
            inner = split_top(t[1:-1], "|")
            t = inner[-1].strip()
            if not t:
                return ("void", 0, False)
            return self.classify(t, depth + 1)
        if t.startswith(("@(", "@{", "$tup", "@[")):
            return ("struct", 0, False)
        t = t.rstrip("?").strip()
        m = re.match(r"[A-Za-z_][\w]*(?:@ype)?", t)
        if not m:
            return ("unknown", 0, False)
        head = m.group(0)
        if head == "void":
            return ("void", 0, False)
        if head == "sizeof_t":
            return ("int", 64, True)   # sizeof_t(a) = size_t(sizeof(a))
        if head in INT_W:
            w = 32 if head in LONG_NAMES and self.os_ == "win" else INT_W[head]
            return ("int", w, head in UNSIGNED)
        if head in FLT_W:
            return ("float", FLT_W[head], False)
        tv = getattr(self, "tyvars", {}).get(head)
        if tv in ("type", "vtype", "viewtype"):
            return ("ptr", 64, False)
        if tv:
            return ("any", 0, False)   # duz tip degiskeni: boyutu cagri yerinde belli olur
        if head in PTR_NAMES:
            return ("ptr", 64, False)
        if head in self.alias:
            return self.classify(self.alias[head], depth + 1)
        k = self.kind.get(head)
        if k == "boxed":
            return ("ptr", 64, False)
        if k == "proof":
            return ("proof", 0, False)
        if head in ("CAP", "option_v", "unit_v"):
            return ("proof", 0, False)
        return ("unknown", 0, False)


def c_classify(t, os_=None):
    """C tipinin (sinif, bit, isaretsiz) ozeti; os_: hedef (varsayilan bu kosununki). LP64 / LLP64 farki yalniz `long`dadir."""
    t = t.strip()
    if "*" in t or "[" in t or "(" in t:
        return ("ptr", 64, False)
    t = re.sub(r"\b(const|volatile|restrict|__restrict|register)\b", " ", t)
    toks = t.split()
    if toks == ["void"]:
        return ("void", 0, False)
    if toks and toks[0] in ("struct", "union"):
        return ("struct", 0, False)
    if toks and toks[0] == "enum":
        return ("int", 32, False)
    uns = "unsigned" in toks
    if "float" in toks:
        return ("float", 32, False)
    if "double" in toks:
        return ("float", 128 if "long" in toks else 64, False)
    if "_Bool" in toks or "bool" in toks:
        return ("int", 8, True)
    if "char" in toks:
        return ("int", 8, uns)
    if "short" in toks:
        return ("int", 16, uns)
    if toks.count("long") >= 1:   # LLP64: Windows'ta long 32 bittir
        return ("int", 64 if toks.count("long") == 2 or (os_ or os_name()) != "win" else 32, uns)
    if "int" in toks or "unsigned" in toks or "signed" in toks:
        return ("int", 32, uns)
    return ("unknown", 0, False)


def class_mismatch(a, c):
    """Ayni konumdaki ATS ve C tipi uyusuyor mu: (kural, metin) ya da None (B004 sinif, B005 genislik)."""
    if a[0] != c[0]:
        return "B004", "sinif ATS=%s C=%s" % (a[0], c[0])
    if a[0] in ("int", "float") and a[1] != c[1]:
        return "B005", "genislik ATS=%d C=%d" % (a[1], c[1])
    return None


def collect_bindings(srcs):
    impl = set()
    exported = set()
    for r, (code, bare) in srcs.items():
        for m in re.finditer(r"\bimplement\s+(?:\{[^}]*\}\s*)*(\w+)", bare):
            impl.add(m.group(1))
    out = []
    for r, (code, bare) in srcs.items():
        for m in BIND_RE.finditer(code):
            k = m.start()
            starts = [x.start() for x in DECL_KW_RE.finditer(code, max(0, k - 3000), k)]
            if not starts:
                continue
            decl = code[starts[-1]: k]
            decl = decl[: decl.rfind("=")] if "=" in decl else decl
            vm = re.match(r"val\s+(\w+)\s*:\s*(.*)$", decl, re.S)
            if vm:
                # C sabitine/degiskenine baglanan deger: `val NAME: T = "mac#C"`
                line = code.count("\n", 0, k) + 1
                out.append((r, line, m.group(1), vm.group(1), m.group(2) or vm.group(1), None, vm.group(2).strip(), {}, None))
                continue
            parsed = parse_decl(decl)
            if not parsed:
                continue
            name, ptypes, ret, tyvars, effect = parsed
            cname = m.group(2) or name
            line = code.count("\n", 0, k) + 1
            if name in impl:
                exported.add(cname)
            out.append((r, line, m.group(1), name, cname, ptypes, ret, tyvars, effect))
    # ATS'te gerceklenen (ya da ATS'in disa verdigi C adina baglanan) bildirimler ATS<->ATS'tir: sonda disi.
    res = [b for b in out if b[3] not in impl and b[4] not in impl and b[4] not in exported]
    return res


EXTVAL_RE = re.compile(r'\$extval\s*\(\s*(\w+(?:\(\s*~?\d+\s*\))?)\s*,\s*"([^"]*)"\s*\)', re.S)
# `$extval(int(N), "E")`: ATS tipi tekil tamsayidir; C ifadesinin degeri tam N olmali (statik dizi uzunlugu / bit konumu
# sabitlemesi, win_x11/event.sats XI2 maske sabitleri).
EXTVAL_EXACT_RE = re.compile(r"^int\(\s*(~?\d+)\s*\)$")
# ATS tamsayi tipi -> (alt, ust) C sinir ifadeleri (B007)
EXTVAL_RANGE = {
    "int": ("INT_MIN", "INT_MAX"), "uint": ("0", "UINT_MAX"), "lint": ("LONG_MIN", "LONG_MAX"),
    "ulint": ("0", "ULONG_MAX"), "llint": ("LLONG_MIN", "LLONG_MAX"), "ullint": ("0", "ULLONG_MAX"),
    "size_t": ("0", "SIZE_MAX"), "sint": ("SHRT_MIN", "SHRT_MAX"), "usint": ("0", "USHRT_MAX"),
}


def collect_extvals(srcs):
    """[(dosya, satir, ats_tipi, c_ifadesi)]"""
    out = []
    for r, (code, _) in srcs.items():
        for m in EXTVAL_RE.finditer(code):
            out.append((r, code.count("\n", 0, m.start()) + 1, m.group(1), m.group(2)))
    return out


def check_extvals(extvals, tmpdir):
    """Her tamsayi $extval icin derleme zamani sinir denetimi; dondurur [(kural, dosya, metin)]."""
    res = []
    probe = os.path.join(tmpdir, "c_extval_probe.c")
    lines = ["#include <limits.h>", "#include <stdint.h>",
             "#define MP_FITS(E, LO, HI) ((E) < 0 ? ((long long)(E) >= (LO)) : ((unsigned long long)(E) <= (HI)))"]
    idx = {}
    for k, (r, line, t, expr) in enumerate(extvals):
        em = EXTVAL_EXACT_RE.match(re.sub(r"\s+", "", t))
        if em:
            want = em.group(1).replace("~", "-")
            idx[k] = (r, line, t, expr)
            lines.append("#line %d \"mp_extval_%d\"" % (1, k))
            lines.append("_Static_assert((%s) == (%s), \"mp_extval_%d\");" % (expr, want, k))
            continue
        if t not in EXTVAL_RANGE:
            res.append(("B006", r, "B006 %s:%d $extval(%s, \"%s\"): ATS tipi tamsayi degil (denetlenemez)" % (r, line, t, expr)))
            continue
        lo, hi = EXTVAL_RANGE[t]
        idx[k] = (r, line, t, expr)
        lines.append("#line %d \"mp_extval_%d\"" % (1, k))
        lines.append("_Static_assert(MP_FITS((%s), %s, %s), \"mp_extval_%d\");" % (expr, lo, hi, k))
    with open(probe, "w") as fh:
        fh.write("\n".join(lines) + "\nint mp_c_extval_probe;\n")
    cc = os.environ.get("CC_PROBE") or target_cc()
    p = subprocess.run([cc] + clang_flags() + ["-fsyntax-only", "-Wno-c11-extensions", probe],
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    bad = set(int(k) for k in re.findall(r"mp_extval_(\d+):\d+:\d+: error", p.stderr.decode(errors="replace")))
    for k in sorted(bad):
        r, line, t, expr = idx[k]
        res.append(("B007", r, "B007 %s:%d $extval(%s, \"%s\"): C'de tamsayi sabit ifadesi degil ya da deger %s "
                               "araligina sigmiyor (int(N): degeri N degil)" % (r, line, t, expr, t)))
    if p.returncode != 0 and not bad:
        sys.stderr.write(p.stderr.decode(errors="replace")[-2000:])
        raise SystemExit("check_c_bindings: $extval sondasi derlenemedi")
    return res


# Indeksli bicim de (typedef PollFd(i:int) = ...): alan tipindeki indeksler sinifi degistirmez (int(i) -> int).
EXTSTRUCT_RE = re.compile(r'typedef\s+(\w+)\s*(?:\([^()=]*\))?\s*=\s*\$extype_struct\s*"([^"]+)"\s*of\s*\{')
# ATS tamsayi tipi -> (bayt, isaretli mi; None = isaret denetlenmez: C `char`in isareti uygulamaya bagli)
STRUCT_INT = {"int": (4, True), "uint": (4, False), "lint": (8, True), "ulint": (8, False), "llint": (8, True),
              "ullint": (8, False), "sint": (2, True), "usint": (2, False), "char": (1, None), "schar": (1, True),
              "uchar": (1, False), "size_t": (8, False), "ssize_t": (8, True)}
# Sayisal temsilli soyut dogrusal tipler: ad -> temsil (absvt@ype FdAt(i) = int, src/win_wl/posix.sats)
STRUCT_ALIAS = {"FdSlot": "int"}
STRUCT_FLT = {"float": 4, "double": 8}
# WndProcFn: WNDCLASSEXW.lpfnWndProc'un islev tipi (win_win32/win32.sats); C'de islev gostericisidir.
STRUCT_PTR = {"ptr", "Ptr0", "Ptr1", "string", "Stropt0", "Stropt1", "cPtr0", "WndProcFn"}


def collect_extype_structs(srcs):
    """[(dosya, satir, ats_adi, c_tipi, [(alan, ats_tipi, satir)])]"""
    out = []
    for r, (code, _) in sorted(srcs.items()):
        for m in EXTSTRUCT_RE.finditer(code):
            k = m.end() - 1
            end = match_close(code, k)
            body = code[k + 1: end]
            fields = []
            off = k + 1
            for part in split_top(body, ","):
                if part.strip():
                    fm = re.match(r"\s*(\w+)\s*=\s*(.+?)\s*$", part, re.S)
                    line = code.count("\n", 0, off + len(part) - len(part.lstrip())) + 1
                    fields.append((fm.group(1), fm.group(2), line) if fm else (part.strip(), "", line))
                off += len(part) + 1
            out.append((r, code.count("\n", 0, m.start()) + 1, m.group(1), m.group(2), fields))
    return out


def struct_field_asserts(expr, aty, structs, tag):
    """ATS alan tipi aty icin C ifadesi expr uzerine _Static_assert satirlari; None = siniflandirilamadi."""
    aty = re.sub(r"\s+", "", aty)
    am = re.match(r"^@\[(\w+)\([^()]*\)\](\[\d+\])$", aty)      # dizi ogesinin indeksi
    aty = "@[%s]%s" % am.groups() if am else re.sub(r"^(\w+)\([^()]*\)$", r"\1", aty)
    aty = re.sub(r"^@\[(\w+)\]", lambda m: "@[%s]" % STRUCT_ALIAS.get(m.group(1), m.group(1)), aty)
    t = "__typeof__(%s)" % expr
    notarr = "__builtin_types_compatible_p(%s, __typeof__(&*(%s)))" % (t, expr)
    if aty in STRUCT_INT:
        w, sg = STRUCT_INT[aty]
        w = 4 if aty in LONG_NAMES and os_name() == "win" else w
        a = ["(__builtin_classify_type(%s) == 1 || __builtin_classify_type(%s) == 3)" % (expr, expr),
             "sizeof(%s) == %d" % (expr, w)]
        if sg is not None:
            a.append("(((%s)-1) < 0) == %d" % (t, 1 if sg else 0))
        return a
    if aty in STRUCT_FLT:
        return ["__builtin_classify_type(%s) == 8" % expr, "sizeof(%s) == %d" % (expr, STRUCT_FLT[aty])]
    if aty in STRUCT_PTR:
        return ["__builtin_classify_type(%s) == 5" % expr, notarr]
    am = re.match(r"^@\[(.+)\]\[(\d+)\]$", aty)
    if am:
        inner = struct_field_asserts("(%s)[0]" % expr, am.group(1), structs, tag)
        if inner is None:
            return None
        return ["!" + notarr, "sizeof(%s) == %s * sizeof((%s)[0])" % (expr, am.group(2), expr)] + inner
    if aty in structs:
        cty = structs[aty]
        if re.match(r"^(?:(?:struct|union)\s+)?\w+$", cty):
            return ["__builtin_types_compatible_p(%s, %s)" % (t, cty)]
        kind = 13 if cty.lstrip().startswith("union") else 12
        return ["__builtin_classify_type(%s) == %d" % (expr, kind), "sizeof(%s) == sizeof(%s)" % (expr, cty)]
    return None


def check_extype_structs(decls, tmpdir, extra=()):
    """B008: her $extype_struct alani C tipine karsi; dondurur [(kural, dosya, metin)]."""
    res = []
    structs = {name: cty for (_, _, name, cty, _) in decls}
    probe = os.path.join(tmpdir, "c_struct_probe.c")
    lines = []
    idx = {}
    k = 0
    for (r, line, name, cty, fields) in decls:
        for (fname, aty, fline) in fields:
            asserts = struct_field_asserts("(((%s *)0)->%s)" % (cty, fname), aty, structs, k)
            if asserts is None:
                res.append(("B008", r, "B008 %s:%d %s.%s: ATS alan tipi `%s` siniflandirilamadi (denetlenemez)" % (
                    r, fline, name, fname, aty)))
                continue
            idx[k] = (r, fline, name, cty, fname, aty)
            lines.append("#line 1 \"mp_struct_%d\"" % k)
            lines.append("_Static_assert(%s, \"mp_struct_%d\");" % (" && ".join("(%s)" % a for a in asserts), k))
            k += 1
    with open(probe, "w") as fh:
        fh.write("\n".join(lines) + "\nint mp_c_struct_probe;\n")
    cc = os.environ.get("CC_PROBE") or target_cc()
    p = subprocess.run([cc] + clang_flags() + list(extra) + ["-fsyntax-only", "-Wno-c11-extensions", "-ferror-limit=0",
                       probe], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    err = p.stderr.decode(errors="replace")
    bad = sorted(set(int(x) for x in re.findall(r"mp_struct_(\d+):\d+:\d+: error", err)))
    for x in bad:
        r, fline, name, cty, fname, aty = idx[x]
        res.append(("B008", r, "B008 %s:%d %s.%s: ATS `%s` C `%s` alaniyla uyusmuyor (ad, sinif, genislik, isaret ya da "
                               "dizi/isaretci)" % (r, fline, name, fname, aty, cty)))
    if p.returncode != 0 and not bad:
        sys.stderr.write(err[-2000:])
        raise SystemExit("check_c_bindings: $extype_struct sondasi derlenemedi")
    return res


def clang_flags():
    ph = os.environ.get("PATSHOME", "")
    f = ["-std=gnu99", "-Wno-unused-command-line-argument", "-I", os.path.join(ROOT, "src"),
         "-I", os.path.join(ROOT, "src/draw_engine")] + sysflags(*combos(os_name()))   # bu isletim sisteminin butun arka uclari tek sondada
    if ph:
        f += ["-I", ph, "-I", os.path.join(ph, "ccomp/runtime")]
    return f


PRELUDE_CATS = ("basics", "integer", "pointer", "integer_long", "integer_size", "integer_short", "bool", "char",
                "float", "integer_ptr", "integer_fixed", "memory", "string", "strptr", "fprintf", "filebas",
                "list", "option", "array", "arrayptr", "arrayref", "matrix", "matrixptr")
RUNTIME_HEADERS = ("pats_ccomp_config.h", "pats_ccomp_basics.h", "pats_ccomp_typedefs.h", "pats_ccomp_instrset.h",
                   "pats_ccomp_memalloc.h", "pats_ccomp_memalloca.h", "pats_ccomp_exception.h")


def write_prelude_includes(fh):
    """uretilen birimlerin oneki (scripts/check_tailcall.py CATS_PREAMBLE ile ayni sira)."""
    if os.environ.get("PATSHOME"):
        for h in RUNTIME_HEADERS:
            fh.write('#include "%s"\n' % h)
        for c in PRELUDE_CATS:
            fh.write('#include "prelude/CATS/%s.cats"\n' % c)


def check_int_width(tmpdir, extra=()):
    """B007: bounded_int.hats prelude'un atspre_g0int_*_int32 islevlerine baglanir ve ATS `int` ile degistirilebilir
    kullanir; bu yalniz sizeof(int) == 4 ve atstype_int32 == int iken dogrudur (LP64). Dondurur [(kural, dosya, metin)]."""
    probe = os.path.join(tmpdir, "c_int_width_probe.c")
    with open(probe, "w") as fh:
        write_prelude_includes(fh)
        fh.write('#ifndef MP_B007_INT_BYTES\n#define MP_B007_INT_BYTES 4\n#endif\n'
                 '_Static_assert(sizeof(int) == MP_B007_INT_BYTES, "mp_b007_sizeof_int");\n'
                 '_Static_assert(__builtin_types_compatible_p(atstype_int32, int), "mp_b007_int32_is_int");\n'
                 '_Static_assert(__builtin_types_compatible_p(atstype_int, int), "mp_b007_atstype_int_is_int");\n'
                 '_Static_assert(sizeof(long long) == 8, "mp_b007_sizeof_llong");\n'
                 '_Static_assert(__builtin_types_compatible_p(atstype_llint, long long), "mp_b007_llint_is_llong");\n'
                 '_Static_assert(sizeof(unsigned int) == 4, "mp_b007_sizeof_uint");\n'
                 '_Static_assert(__builtin_types_compatible_p(atstype_uint32, unsigned int), "mp_b007_uint32_is_uint");\n'
                 '_Static_assert(__builtin_types_compatible_p(atstype_uint, unsigned int), "mp_b007_atstype_uint_is_uint");\n'
                 '_Static_assert(__builtin_types_compatible_p(atstype_size, size_t), "mp_b007_size_is_size_t");\n'
                 '_Static_assert(__builtin_types_compatible_p(atstype_uintptr, atstype_size), "mp_b007_uintptr_is_size");\n'
                 'int mp_c_int_width_probe;\n')
    cc = os.environ.get("CC_PROBE") or target_cc()
    p = subprocess.run([cc] + clang_flags() + list(extra) + ["-fsyntax-only", "-Wno-c11-extensions", probe],
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    err = p.stderr.decode(errors="replace")
    res = []
    for tag, what in (("mp_b007_sizeof_int", "sizeof(int) != 4"), ("mp_b007_int32_is_int", "atstype_int32 `int` degil"),
                      ("mp_b007_atstype_int_is_int", "atstype_int `int` degil"), ("mp_b007_sizeof_llong", "sizeof(long long) != 8"),
                      ("mp_b007_llint_is_llong", "atstype_llint `long long` degil")):
        if tag in err:
            res.append(("B007", "src/sys/bounded_int.hats", "B007 src/sys/bounded_int.hats: int_genislik: %s "
                        "(atspre_g0int_*_int32 / _llint baglamalari ATS `int` / `llint` ile uyumsuz)" % what))
    for tag, what in (("mp_b007_sizeof_uint", "sizeof(unsigned int) != 4"),
                      ("mp_b007_uint32_is_uint", "atstype_uint32 `unsigned int` degil"),
                      ("mp_b007_atstype_uint_is_uint", "atstype_uint `unsigned int` degil"),
                      ("mp_b007_size_is_size_t", "atstype_size C'nin size_t'si degil (LLP64: windows.nix atsLlp64)"),
                      ("mp_b007_uintptr_is_size", "atstype_uintptr atstype_size (size_t) ile ayni tur degil")):
        if tag in err:
            res.append(("B007", "src/sys/bounded_uint.hats", "B007 src/sys/bounded_uint.hats: uint_genislik: %s "
                        "(atspre_g0uint_*_uint32 / _uintptr baglamalari ATS `uint` / `size_t` ile uyumsuz)" % what))
    if p.returncode != 0 and not res:
        sys.stderr.write(err[-2000:])
        raise SystemExit("check_c_bindings: int genislik sondasi derlenemedi")
    return res


def c_side(tmpdir):
    probe = os.path.join(tmpdir, "c_bindings_probe.c")
    with open(probe, "w") as fh:
        fh.write("/* G18 sonda birimi: cmake/c_sysflags.txt + ATS calisma zamani/prelude */\n")
        write_prelude_includes(fh)
        fh.write("int mp_c_bindings_probe;\n")
    cc = os.environ.get("CC_PROBE") or target_cc()
    ast = subprocess.run([cc] + clang_flags() + ["-fsyntax-only", "-Xclang", "-ast-dump=json", probe],
                         stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if ast.returncode != 0:
        sys.stderr.write(ast.stderr.decode(errors="replace"))
        raise SystemExit("check_c_bindings: sonda birimi derlenemedi")
    tu = json.loads(ast.stdout)
    funcs = {}
    for d in tu.get("inner", []):
        if d.get("kind") != "FunctionDecl" or "name" not in d:
            continue
        params = [p for p in d.get("inner", []) if p.get("kind") == "ParmVarDecl"]
        ftype = d["type"].get("qualType", "")
        ret = ftype[: ftype.find("(")].strip() if "(" in ftype else ftype
        ptypes = [p["type"].get("desugaredQualType", p["type"].get("qualType", "")) for p in params]
        # donus tipi qualType onekidir; typedef adi asagida TypedefDecl tablosuyla (desugar_c) cozulur
        prev = funcs.get(d["name"])
        if prev and prev["params"] and not ptypes:
            continue
        funcs[d["name"]] = {"params": ptypes, "ret": ret, "variadic": bool(d.get("variadic")),
                            "has_proto": "(" in ftype}
    values = set()
    for d in tu.get("inner", []):
        if d.get("kind") == "VarDecl" and "name" in d:
            values.add(d["name"])
        if d.get("kind") == "EnumDecl":
            for e in d.get("inner", []):
                if e.get("kind") == "EnumConstantDecl":
                    values.add(e.get("name"))
    funcs["__values__"] = values
    typedefs = {}
    for d in tu.get("inner", []):
        if d.get("kind") == "TypedefDecl" and "name" in d:
            t = d["type"]
            typedefs[d["name"]] = t.get("desugaredQualType", t.get("qualType", ""))
    mac = subprocess.run([cc] + clang_flags() + ["-E", "-dM", probe], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    macros = {}
    for line in mac.stdout.decode(errors="replace").splitlines():
        m = re.match(r"#define\s+(\w+)(\()?\s*(.*)$", line)
        if m:
            macros[m.group(1)] = ("func" if m.group(2) else "obj", m.group(3).strip())
    return funcs, typedefs, macros


def desugar_c(t, typedefs, depth=0):
    t = t.strip()
    base = re.sub(r"\b(const|volatile)\b", "", t).strip()
    if depth < 10 and re.match(r"^\w+$", base) and base in typedefs:
        return desugar_c(typedefs[base], typedefs, depth + 1)
    return t


# B008 oz-sinama fiksturleri (uydurma ATS kaynagi; dosya yolu yalniz rapor icindir). Dogru bildirimler sessiz kalmali;
# yanlis bildirimin her bozuk alani (genislik, isaret, sinif, ad, dizi boyu, ic ice tip) tam bir kez raporlanmali.
B008_FIXTURE_GOOD = {"fixture/good.sats": ("""
typedef tv = $extype_struct "struct timeval" of { tv_sec = lint, tv_usec = lint }
typedef key = $extype_struct "XKeyEvent" of { type = int, time = ulint, keycode = uint, display = ptr }
typedef cd = $extype_struct "union { char b[20]; short s[10]; long l[5]; }" of { l = @[lint][5], b = @[char][20] }
typedef cm = $extype_struct "XClientMessageEvent" of { type = int, data = cd }
typedef ev = $extype_struct "XEvent" of { type = int, xkey = key, xclient = cm }
""", "")}
B008_FIXTURE_BAD = {"fixture/bad.sats": ("""
typedef tv = $extype_struct "struct timeval" of { tv_sec = int, tv_usec = lint }
typedef key = $extype_struct "XKeyEvent" of { type = uint, time = double, keycode = uint, display = lint, nosuch = int }
typedef cd = $extype_struct "union { char b[20]; short s[10]; long l[5]; }" of { l = @[lint][4] }
typedef ev = $extype_struct "XEvent" of { type = int, xkey = tv }
""", "")}
B008_BAD_EXPECT = sorted(["tv_sec", "type", "time", "display", "nosuch", "l", "xkey"])

# B009 oz-sinama fiksturu: uydurma ATS kaynagi ve uydurma tablo. `ok_*` satirlari sessiz kalmali; `bad_*` ve bayat satir
# tam birer kez raporlanmali.
B009_FIXTURE = {"fixture/b009.sats": ("""
fun ok_pure(x: float):<> float = "mac#ok_pure_c"
fun ok_wrt(p: ptr):<!wrt> void = "mac#ok_wrt_c"
fun ok_io(p: ptr):<!exn,!ref,!wrt> void = "mac#ok_io_c"
fun ok_all(p: ptr): void = "mac#ok_all_c"
fun ok_impl(x: float):<> float = "ext#ok_impl"
implement ok_impl(x) = x
fun bad_unlisted(x: float):<> float = "mac#bad_unlisted_c"
fun bad_diff(p: ptr):<!wrt> void = "mac#bad_diff_c"
""", """
fun ok_pure(x: float):<> float = "mac#ok_pure_c"
fun ok_wrt(p: ptr):<!wrt> void = "mac#ok_wrt_c"
fun ok_io(p: ptr):<!exn,!ref,!wrt> void = "mac#ok_io_c"
fun ok_all(p: ptr): void = "mac#ok_all_c"
fun ok_impl(x: float):<> float = "ext#ok_impl"
implement ok_impl(x) = x
fun bad_unlisted(x: float):<> float = "mac#bad_unlisted_c"
fun bad_diff(p: ptr):<!wrt> void = "mac#bad_diff_c"
""")}
# B005 ve `long`: C bildirimi `long f(long, unsigned long, long long)`. 64 bit deger Windows'ta (LLP64) long'a sigmaz,
# Linux'ta (LP64) sigar; 32 bit deger tersine. (hedef -> B005 veren konumlar)
B005_FIXTURE = {"fixture/b005.sats": ("""
fun long64(a: llint, b: ullint, c: llint): llint = "mac#long64_c"
fun long32(a: int, b: uint, c: llint): int = "mac#long32_c"
fun longl(a: lint, b: ulint, c: llint): lint = "mac#longl_c"
""",) * 2}
B005_LONG_C = ("long", "unsigned long", "long long", "long")
B005_LONG_WANT = {("long64", "win"): [1, 2, 4], ("long64", "posix"): [], ("long32", "win"): [], ("long32", "posix"): [1, 2, 4],
                  ("longl", "win"): [], ("longl", "posix"): []}
B009_TABLE = {"ok_pure": (":<>", "n"), "ok_wrt": (":<!wrt>", "n"), "bad_diff": (":<>", "n"), "ghost_row": (":<>", "n"),
              "ok_all": (":<>", "n")}


def selftest():
    """B007 int genislik denetiminin ates ettigini kanitlar: gercek makinede sessiz, beklenen genislik 8 sanilinca
    (-DMP_B007_INT_BYTES=8) B007 verir."""
    with tempfile.TemporaryDirectory() as td:
        ok_run = check_int_width(td)
        bad_run = check_int_width(td, extra=["-DMP_B007_INT_BYTES=8"])
        good_s = check_extype_structs(collect_extype_structs(B008_FIXTURE_GOOD), td)
        bad_s = check_extype_structs(collect_extype_structs(B008_FIXTURE_BAD), td)
        real_s = check_extype_structs([x for x in collect_extype_structs(load_ats()) if os_of(x[0]) in (None, os_name())], td)
        ev_good = check_extvals([("fixture/ev.sats", 1, "int(5)", "XIMaskLen(XI_LASTEVENT)"),
                                 ("fixture/ev.sats", 2, "int(17)", "XI_RawMotion")], td)
        ev_bad = check_extvals([("fixture/ev.sats", 1, "int(4)", "XIMaskLen(XI_LASTEVENT)"),
                                ("fixture/ev.sats", 2, "int(16)", "XI_RawMotion")], td)
    ok = not ok_run and len(bad_run) == 1 and bad_run[0][0] == "B007"
    print("selftest B007 int_genislik: gercek=%d beklenen=0, yanlis_genislik=%d beklenen=1 %s" % (
        len(ok_run), len(bad_run), "ok" if ok else "HATA"))
    bad_fields = sorted(re.search(r" \w+\.(\w+): ATS", t).group(1) for (_, _, t) in bad_s)
    ok_s = not good_s and not real_s and bad_fields == B008_BAD_EXPECT
    for _, _, t in bad_s:
        print("selftest B008 yanlis: " + t)
    print("selftest B008 extype_struct: dogru=%d gercek_agac=%d (beklenen 0, 0), yanlis alanlar=%s beklenen=%s %s" % (
        len(good_s), len(real_s), bad_fields, B008_BAD_EXPECT, "ok" if ok_s else "HATA"))
    ok = ok and ok_s
    ok_e = not ev_good and len(ev_bad) == 2 and all(r == "B007" for r, _, _ in ev_bad)
    print("selftest B007 int(N) sabitleme: dogru=%d (beklenen 0), yanlis=%d (beklenen 2) %s" % (
        len(ev_good), len(ev_bad), "ok" if ok_e else "HATA"))
    ok = ok and ok_e
    got = {}
    for (_, _, _, name, _, ptypes, ret, _, _) in collect_bindings(B005_FIXTURE):
        for o in OSES:
            ty = AtsTypes(B005_FIXTURE, o)
            res = [class_mismatch(ty.classify(t), c_classify(c, o)) for t, c in zip(ptypes + [ret], B005_LONG_C)]
            got[name, o] = [k + 1 for k, x in enumerate(res) if x and x[0] == "B005"]
    ok_5 = got == B005_LONG_WANT
    print("selftest B005 long genisligi (LP64/LLP64): %s %s" % (
        ", ".join("%s/%s=%s" % (n, o, v) for (n, o), v in sorted(got.items())), "ok" if ok_5 else "HATA: beklenen %s" % B005_LONG_WANT))
    ok = ok and ok_5
    b9 = check_effect_claims(collect_bindings(B009_FIXTURE), B009_TABLE)
    b9_real = check_effect_claims(collect_bindings(load_ats()), EFFECT_CLAIMS)
    for _, _, t in b9:
        print("selftest B009 yanlis: " + t)
    ok_9 = not b9_real and len(b9) == 4 and all(r == "B009" for r, _, _ in b9) and \
        sum("bayat" in t for _, _, t in b9) == 2 and sum("tablosunda yok" in t for _, _, t in b9) == 1 and \
        sum("izinli ek" in t for _, _, t in b9) == 1
    print("selftest B009 etki_iddiasi: gercek_agac=%d (beklenen 0), fikstur=%d (beklenen 4: yok 1, farkli 1, bayat 2) %s" % (
        len(b9_real), len(b9), "ok" if ok_9 else "HATA"))
    ok = ok and ok_9
    fx = [("src/x.dats", 1, "mac", "cp", "memcpy", [], "ptr", {}, None),
          ("src/win_x11/xlib_copy.dats", 2, "mac", "cp", "memcpy", [], "ptr", {}, None)]
    b10 = check_known_trust(fx, {"memcpy": (("src/win_x11/xlib_copy.dats",), "n"), "XFoo": (("a",), "n")})
    b10_real = check_known_trust(collect_bindings(load_ats()), KNOWN_TRUST)
    ok_10 = not b10_real and len(b10) == 2 and "src/x.dats" in b10[0][2] and "bayat" in b10[1][2]
    print("selftest B010 bilinen_guven: gercek_agac=%d (beklenen 0), fikstur=%d (beklenen 2: izinsiz dosya 1, bayat 1) %s" % (
        len(b10_real), len(b10), "ok" if ok_10 else "HATA"))
    ok = ok and ok_10
    print("check_c_bindings --selftest: %s" % ("OK" if ok else "BASARISIZ"))
    return 0 if ok else 1


def main(argv):
    if "--selftest" in argv:
        return selftest()
    strict = "--strict" in argv
    notes_on = "--notlar" in argv
    ozet = "--ozet" in argv
    srcs = load_ats()
    ty = AtsTypes(srcs)
    # C tarafi yalniz bu kosunun isletim sisteminde derlenen dosyalar icin sorulur; tablo denetimleri butun agactadir.
    here = lambda r: os_of(r) in (None, os_name())   # noqa: E731
    all_binds = collect_bindings(srcs)
    binds = [b for b in all_binds if here(b[0])]
    extvals = [e for e in collect_extvals(srcs) if here(e[0])]
    structs = [s for s in collect_extype_structs(srcs) if here(s[0])]
    bound_here = {b[4] for b in binds}
    with tempfile.TemporaryDirectory() as td:
        funcs, typedefs, macros = c_side(td)
        ext_res = check_extvals(extvals, td) + check_int_width(td) + check_extype_structs(structs, td)
    out = list(ext_res) + check_effect_claims(all_binds, EFFECT_CLAIMS) + check_known_trust(all_binds, KNOWN_TRUST)
    notes = []

    def add(rule, b, msg):
        out.append((rule, b[0], "%s %s:%d %s -> %s: %s" % (rule, b[0], b[1], b[3], b[4], msg)))

    seen_macro = set()
    seen_builtin = set()
    for b in binds:
        r, line, kind, name, cname, ptypes, ret, tyvars, effect = b
        ty.tyvars = tyvars
        target = cname
        mk = macros.get(target)
        if ptypes is None:
            # deger baglamasi: nesne-benzeri makro, C degiskeni ya da enum sabiti olmali
            if mk and mk[0] == "func":
                add("B002", b, "deger baglamasi fonksiyon-benzeri makroya")
            elif not mk and target not in funcs["__values__"]:
                add("B001", b, "C sabiti/degiskeni bulunamadi")
            continue
        if mk and mk[0] == "func":
            seen_macro.add(target)
            if target not in C_MACRO_BINDINGS:
                add("B002", b, "fonksiyon-benzeri makroya baglama (C_MACRO_BINDINGS'te yok)")
            continue
        hops = 0
        while mk and mk[0] == "obj" and re.match(r"^\w+$", mk[1]) and hops < 5:
            target = mk[1]
            mk = macros.get(target)
            hops += 1
        if target.startswith("__builtin_"):
            brow = C_BUILTINS.get(target)
            if brow is None:
                add("B001", b, "derleyici yerlesigi C_BUILTINS tablosunda yok")
                continue
            seen_builtin.add(target)
            target = brow[0]
        f = funcs.get(target)
        if f is None:
            add("B001", b, "C bildirimi bulunamadi")
            continue
        if not f["has_proto"]:
            continue
        a_params = [ty.classify(t) for t in ptypes]
        a_params = [p for p in a_params if p[0] != "proof"]
        c_params = [c_classify(desugar_c(t, typedefs)) for t in f["params"]]
        if (len(a_params) != len(c_params) and not f["variadic"]) or (f["variadic"] and len(a_params) < len(c_params)):
            add("B003", b, "parametre sayisi ATS=%d C=%d%s" % (len(a_params), len(c_params), " (+...)" if f["variadic"] else ""))
            continue
        pairs = list(zip(a_params, c_params)) + [(ty.classify(ret), c_classify(desugar_c(f["ret"], typedefs)))]
        labels = ["param%d" % (i + 1) for i in range(len(c_params))] + ["donus"]
        for lab, (a, c) in zip(labels, pairs):
            if a[0] == "any":
                continue
            if a[0] == "unknown":
                add("B006", b, "%s ATS tipi siniflandirilamadi" % lab)
                continue
            if c[0] == "unknown":
                add("B006", b, "%s C tipi siniflandirilamadi" % lab)
                continue
            bad = class_mismatch(a, c)
            if bad:
                add(bad[0], b, "%s %s" % (lab, bad[1]))
            elif a[0] == "int" and a[2] != c[2]:
                notes.append("not %s:%d %s -> %s: %s isaret farki (ATS %s, C %s)" % (
                    r, line, name, cname, lab, "isaretsiz" if a[2] else "isaretli", "isaretsiz" if c[2] else "isaretli"))
    for cname in sorted(set(C_BUILTINS) - seen_builtin):
        out.append(("B001", "", "B001 C_BUILTINS bayat satir: %s eslesen baglama yok" % cname))
    for cname, why in C_MACRO_BINDINGS.items():
        if cname in bound_here and macros.get(cname, ("", ""))[0] != "func" or all(b[4] != cname for b in all_binds):
            out.append(("B002", "", "B002 C_MACRO_BINDINGS bayat satir: %s artik fonksiyon-benzeri makro degil" % cname))
    blocking = 0
    rapor = 0
    for rule, _, text in out:
        if strict or RULE_MODE.get(rule) == "block":
            blocking += 1
            print(text)
    for rule, _, text in out:
        if not (strict or RULE_MODE.get(rule) == "block"):
            rapor += 1
            print("[rapor] " + text)
    if notes_on:
        for n in notes:
            print(n)
    if ozet:
        per = Counter(r for r, _, _ in out)
        for rule in sorted(RULE_MODE):
            fc = Counter(f for r, f, _ in out if r == rule)
            print("ozet %s %d  %s" % (rule, per.get(rule, 0), ", ".join("%s=%d" % kv for kv in fc.most_common(5))))
    print("check_c_bindings: %d baglama, %d $extval, %d $extype_struct alani, %d ihlal (engelleyici), %d rapor, %d not%s" % (
        len(binds), len(extvals), sum(len(x[4]) for x in structs), blocking, rapor, len(notes),
        " [--strict]" if strict else ""))
    return 1 if blocking else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
