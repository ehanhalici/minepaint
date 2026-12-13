#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/narrow.hats"
staload "sys/buf.sats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
#include "sys/bounded_uint.hats"
#include "sys/bounded_int.hats"

staload "sys/log_io.sats"
staload "sys/ret.sats"
staload "window/input.sats"
staload "x11/xi2_pure.sats"
staload "x11/event.sats"
staload "x11/x_io.sats"
staload "x11/devlist.sats"

// Cihaz listesi (x11/devlist.sats DevListAt(l)) assume'suz C tutamacidir: XIQueryDevice uretir, XIFreeDeviceInfo
// tuketir (x11/x_io.sats); NULL liste devlist_drop_null ile tuketilir.

staload "x11/raw_box.sats"
staload "x11/xi2_axis.dats"
staload "x11/display_box.sats"

staload "x11/xlib_copy.sats"

// --- Xlib verisi ---
// Aygit listesi, sinif kayitlari ve ham olay verisi Xlib'in bellegidir: yalniz x11/xlib_copy.sats ile bu dosyanin ve
// xi2_axis.dats'in ATS degiskenlerine kopyalanarak okunur (dizi indeksi tipte `i < n`, n Xlib'in sayac alani). Her deger
// (guvenilmeyen girdi) bu dosyada BIR kez tipli degere ayristirilir.
// strncpy(3): atom adini metin tamponuna kopyalar (en cok n bayt; muhursuz TextRaw odunc alir, muhur ATS'te).
// Donus hedefin adresidir: karsilastirilarak tuketilir (baska deger RejXlibReturn).
extern fun c_strncpy{l:addr}{n:pos}(
    dst: !TextRawAt(l, n),
    src: ptr,
    n: size_t(n)
):<!wrt> ptr = "mac#strncpy"

// POSIX string search helper (no pointer crawling required)
extern fun strcasestr(haystack: string, needle: string):<> ptr = "mac#strcasestr"

// --- Sabitler ---
#define XI2_MAX_DEVICES 128

#define XI2_LABEL_CAP 128

extern fun strcasestr_buf{n:int}(haystack: !Text(n), needle: string):<> ptr = "mac#strcasestr"

fn buf_has_substr_ci{n:int}(haystack: !Text(n), needle: string):<> bool =
    strcasestr_buf(haystack, needle) != the_null_ptr

fn str_has_substr_ci(haystack: string, needle: string):<> bool =
    strcasestr(haystack, needle) != the_null_ptr

// --- Cihaz Adı Ayrıştırma ---
fn xi2_is_mouse_name(name: string):<> bool = str_has_substr_ci(name, "mouse")

fn xi2_is_eraser_name(name: string):<> bool = str_has_substr_ci(name, "eraser")

fn xi2_is_stylus_keyword(name: string):<> bool =
    str_has_substr_ci(name, "pen")
        || str_has_substr_ci(name, "stylus")
        || str_has_substr_ci(name, "wacom")
        || str_has_substr_ci(name, "tablet")
        || str_has_substr_ci(name, "huion")
        || str_has_substr_ci(name, "xp-pen")
        || str_has_substr_ci(name, "xppen")
        || str_has_substr_ci(name, "ugee")
        || str_has_substr_ci(name, "gaomon")
        || str_has_substr_ci(name, "digitizer")

fn xi2_is_stylus_name(name: string):<> bool =
    not(xi2_is_mouse_name(name)) && xi2_is_stylus_keyword(name)

// --- Aygıt Bilgisi Veri Yapısı ---
// Basinc ekseni: ~1 = "eksen yok" nobetcisi tipte gorunur (G15); gecerli eksen [0, XI2_CARD16_MAX] (CARD16).
typedef AxisSlot = [a:int | a >= ~1; a <= XI2_CARD16_MAX] int(a)

// Yuva durumu (DevSlot) ve gecisleri saf dosyadadir: x11/xi2_pure.sats.
typedef XI2DevInfo = @{
    slot = DevSlot,
    pressure_axis = AxisSlot,
    pressure_min = double,
    pressure_max = double,
    last_pressure = double
}

// Aygit tablosu: XI2_MAX_DEVICES adet duz kayit (Xi2Rec.devs); yuva sunucu aygit kimligidir, indeks DIx.
typedef DIx = Ix(XI2_MAX_DEVICES)

// Taramanin nedeni (ScanCause): x11/xi2_pure.sats.

// --- Tarama retleri (dis veri) ---
// Tarama retleri dogrudan loglanmaz: taramanin "ret raporu" (sirali (neden, ham kimlik) kayitlari) tutulur ve
// yalniz bir onceki taramanin raporundan FARKLIYSA loglanir. Degismeyen aygit listesinin yeniden taranmasi
// (XI_DeviceChanged, bilinmeyen kimlik) ayni retleri tekrar yazmaz. Rapor en cok XI2_REJ_CAP kayittir; fazlasi
// karsilastirilmaz ve loglanmaz, tek bir `too_many_rejections` satiri yazilir.
#define XI2_REJ_CAP 32

// *Range: deger CARD16 ust sinirini (XI2_CARD16_MAX) asiyor (gercek X sunucusu uretemez; bozuk veri).
// RejXlibReturn: taramadaki bilgi tasimayan C donusu beklenmedik (memcpy/strncpy hedefi dondurmedi, XFree 1 degil);
// normal kosuda olusmaz.
datatype ScanReject =
    | RejQueryFailed
    | RejDeviceCount
    | RejDeviceCountRange
    | RejDeviceId
    | RejClassCount
    | RejClassCountRange
    | RejAxisNumber
    | RejAxisNumberRange
    | RejXlibReturn

// dev: retin ham kimligi (aygit kimligi; RejDeviceCount icin ham sayi, RejQueryFailed icin 0).
typedef RejEntry = @{
    why = ScanReject,
    dev = int
}

typedef RejCount = [k:nat | k <= XI2_REJ_CAP] int(k)

// rej_n/rej_over: bu (ya da son) taramanin raporu; rej_prev_*: bir onceki taramaninki; rej_same: bu taramanin
// raporu simdiye kadar oncekiyle ayni mi.
// XI2 durumu (G25: surec omurlu global yok): dogrusal kayit; Xi2Box, Xi2State'in (x11/x_io.sats) temsilidir ve
// yalniz bu dosyada aciktir. Sahibi uygulama kutusudur (window/window.dats: app_create acar, app_destroy birakir).
// label: valuator etiketi okuma tamponu (XI2_LABEL_CAP bayt); durumla bir kez ayrilir, her taramada yeniden kullanilir
// (tarama XI_HierarchyChanged / XI_DeviceChanged ile olay dongusu icinde de olur: dongude tahsis yok, G25).
vtypedef Xi2Rec = @{
    opcode = int,
    active = int,
    label = Text(XI2_LABEL_CAP),
    devs = arrayptr(XI2DevInfo, XI2_MAX_DEVICES),
    rejs = arrayptr(RejEntry, XI2_REJ_CAP),
    rej_n = RejCount,
    rej_over = bool,
    rej_prev_n = RejCount,
    rej_prev_over = bool,
    rej_same = bool
}

datavtype Xi2Box =
    XI2_BOX of (Xi2Rec)

// assume Xi2State (G03). DEGISMEZ: opcode/active XQueryExtension ve XISelectEvents'in sonucudur (yalniz xi2_init
// yazar); devs[i] aygit taramasinin (XIQueryDevice) i. aygitinin yuvasi ve basinc ekseni araligidir; rejs[0, rej_n)
// raporlanmamis aygit retleridir. Alanlar tek tek tiplidir ama bu iliskiler (alan <-> X sunucusu durumu) tipte
// degildir. INDIRGENEMEZ: saydam bir datavtype (MpApp kalibi) kurucusunu x_io.sats'ta acar; alanlarin hepsi
// disarida uretilebilir tiplerdir (Text, arrayptr, int), yani baska bir modul sunucuyla tutarsiz bir Xi2State
// uydurabilirdi. ATS'te kurucusu gizli tip yalniz abstype + assume ile kurulur.
assume Xi2State = Xi2Box

fn new_dev_info():<> XI2DevInfo =
    @{
        slot = DevUnknown(),
        pressure_axis = ~1,
        pressure_min = 0.0,
        pressure_max = 1.0,
        last_pressure = 0.8
    }

// Ilk degerler eski dosya duzeyindeki tablolarla aynidir (her yuva new_dev_info).
implement xi2_state_new() =
    XI2_BOX(@{
        opcode = 0,
        active = 0,
        label = text_new(XI2_LABEL_CAP),
        devs = arrayptr_make_elt<XI2DevInfo>(i2sz(XI2_MAX_DEVICES), new_dev_info()),
        rejs = arrayptr_make_elt<RejEntry>(i2sz(XI2_REJ_CAP), @{why = RejQueryFailed(), dev = 0}),
        rej_n = 0,
        rej_over = false,
        rej_prev_n = 0,
        rej_prev_over = false,
        rej_same = true
    })

implement xi2_state_free(xs) = let
    val+ ~XI2_BOX(st) = xs
    val () = text_free(st.label)
    val () = arrayptr_free(st.devs)
in
    arrayptr_free(st.rejs)
end

// Yuva erisimcileri (aygit kaydi tabloda duz deger olarak tutulur; okuma kopya, yazma alan bazli).
fn dev_get(st: &Xi2Rec, d: DIx):<> XI2DevInfo = arrayptr_get_at(st.devs, d)

fn dev_put(st: &Xi2Rec, d: DIx, v: XI2DevInfo):<!wrt> void = arrayptr_set_at(st.devs, d, v)

fn dev_slot(st: &Xi2Rec, d: DIx):<> DevSlot = (dev_get(st, d)).slot

fn dev_set_slot(st: &Xi2Rec, d: DIx, s: DevSlot):<!wrt> void = let
    var x: XI2DevInfo = dev_get(st, d)
    val () = x.slot := s
in
    dev_put(st, d, x)
end

fn xi2_clear_device(st: &Xi2Rec, d: DIx, cause: ScanCause):<!wrt> void = let
    val old = dev_get(st, d)
in
    dev_put(
        st,
        d,
        @{
            slot = slot_after_clear(old.slot, cause),
            pressure_axis = ~1,
            pressure_min = 0.0,
            pressure_max = 1.0,
            last_pressure = 0.8
        }
    )
end

fn xi2_clear_all_devices(st: &Xi2Rec, cause: ScanCause):<!wrt> void = let
    fun loop{i:nat | i <= XI2_MAX_DEVICES} .<XI2_MAX_DEVICES-i>. (
        st: &Xi2Rec,
        i: int(i)
    ):<!wrt> void =
        if i < XI2_MAX_DEVICES then
            (xi2_clear_device(st, i, cause); loop(st, i + 1))
        else
            ()
in
    loop(st, 0)
end

// --- Ret raporu ---
fn scan_reject_code(r: ScanReject):<> [c:nat | c <= 8] int(c) =
    case+ r of
    | RejQueryFailed() => 0
    | RejDeviceCount() => 1
    | RejDeviceId() => 2
    | RejClassCount() => 3
    | RejAxisNumber() => 4
    | RejDeviceCountRange() => 5
    | RejClassCountRange() => 6
    | RejAxisNumberRange() => 7
    | RejXlibReturn() => 8

fn scan_reject_line(r: ScanReject):<> string =
    case+ r of
    | RejQueryFailed() =>
        "{\"level\":\"warn\",\"event\":\"xi2_query_devices\",\"status\":\"rejected\",\"reason\":\"query_failed\",\"fallback\":\"no_devices\"}"
    | RejDeviceCount() =>
        "{\"level\":\"warn\",\"event\":\"xi2_query_devices\",\"status\":\"rejected\",\"reason\":\"negative_device_count\",\"fallback\":\"no_devices\"}"
    | RejDeviceId() =>
        "{\"level\":\"warn\",\"event\":\"xi2_device\",\"status\":\"rejected\",\"reason\":\"device_id_out_of_range\",\"fallback\":\"device_ignored\"}"
    | RejClassCount() =>
        "{\"level\":\"warn\",\"event\":\"xi2_device_classes\",\"status\":\"rejected\",\"reason\":\"negative_class_count\",\"fallback\":\"no_valuators\"}"
    | RejAxisNumber() =>
        "{\"level\":\"warn\",\"event\":\"xi2_pressure_axis\",\"status\":\"rejected\",\"reason\":\"negative_axis_number\",\"fallback\":\"default_pressure\"}"
    | RejDeviceCountRange() =>
        "{\"level\":\"warn\",\"event\":\"xi2_query_devices\",\"status\":\"rejected\",\"reason\":\"device_count_out_of_range\",\"fallback\":\"no_devices\"}"
    | RejClassCountRange() =>
        "{\"level\":\"warn\",\"event\":\"xi2_device_classes\",\"status\":\"rejected\",\"reason\":\"class_count_out_of_range\",\"fallback\":\"no_valuators\"}"
    | RejAxisNumberRange() =>
        "{\"level\":\"warn\",\"event\":\"xi2_pressure_axis\",\"status\":\"rejected\",\"reason\":\"axis_number_out_of_range\",\"fallback\":\"default_pressure\"}"
    | RejXlibReturn() =>
        "{\"level\":\"warn\",\"event\":\"xi2_scan\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"

fn rej_why(e: RejEntry):<> ScanReject = e.why

fn rej_entry_is(e: RejEntry, why: ScanReject, dev: int):<> bool =
    (scan_reject_code(e.why) = scan_reject_code(why)) && (e.dev = dev)

// Onceki rapor bu konumda bitmisse kayit farklidir.
fn rej_matches_prev(st: &Xi2Rec, k: Ix(XI2_REJ_CAP), why: ScanReject, dev: int):<!wrt> bool =
    if k < st.rej_prev_n then
        rej_entry_is(arrayptr_get_at(st.rejs, k), why, dev)
    else
        false

// Tarama basi: bu taramanin raporu bos baslar, onceki rapor karsilastirma icin saklanir (tablo kayitlari yerinde:
// k. kayit ancak karsilastirildiktan sonra uzerine yazilir).
fn rej_begin(st: &Xi2Rec):<!wrt> void = let
    val () = st.rej_prev_n := st.rej_n
    val () = st.rej_prev_over := st.rej_over
    val () = st.rej_n := 0
    val () = st.rej_over := false
in
    st.rej_same := true
end

// Kurulum: onceki rapor unutulur (ilk taramanin retleri her zaman loglanir).
fn rej_forget(st: &Xi2Rec):<!wrt> void = let
    val () = st.rej_n := 0
in
    st.rej_over := false
end

fn rej_note(st: &Xi2Rec, why: ScanReject, dev: int):<!wrt> void = let
    val k = st.rej_n
in
    if k < XI2_REJ_CAP then let
        val same = st.rej_same && rej_matches_prev(st, k, why, dev)
        val () = st.rej_same := same
        val () = arrayptr_set_at(st.rejs, k, @{why = why, dev = dev})
    in
        st.rej_n := k + 1
    end else
        st.rej_over := true
end

fun rej_log_from{n:nat | n <= XI2_REJ_CAP}{i:nat | i <= n} .<n-i>. (
    logio: !LOG_IO | tab: !arrayptr(RejEntry, XI2_REJ_CAP),
    n: int(n),
    i: int(i)
):<!exn,!ref,!wrt> void =
    if i < n then (
        log_error(logio | scan_reject_line(rej_why(arrayptr_get_at(tab, i))));
        rej_log_from(logio | tab, n, i + 1)
    ) else
        ()

fn rej_log(logio: !LOG_IO | st: &Xi2Rec):<!exn,!ref,!wrt> void = let
    val () = rej_log_from(logio | st.rejs, st.rej_n, 0)
in
    if st.rej_over then
        log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"xi2_query_devices\",\"status\":\"rejected\",\"reason\":\"too_many_rejections\",\"fallback\":\"rest_not_logged\"}"
        )
    else
        ()
end

// Tarama sonu: rapor oncekiyle ayniysa (ayni sirada ayni retler, ayni tasma) hicbir sey yazilmaz.
fn rej_end(logio: !LOG_IO | st: &Xi2Rec):<!exn,!ref,!wrt> void = let
    val same = rej_unchanged(st.rej_same, st.rej_n, st.rej_prev_n, st.rej_over, st.rej_prev_over)
in
    if same then () else rej_log(logio | st)
end

// Taramadaki bilgi tasimayan C donusleri: beklenmedik deger ret raporuna yazilir (rej_end loglar).
fn note_copy(st: &Xi2Rec, cr: CopyRet, did: int):<!wrt> void =
    case+ cr of
    | CopyOk() => ()
    | CopyOdd() => rej_note(st, RejXlibReturn(), did)

// ok cagiranin karsilastirdigi C donusudur (strncpy hedefi / XFree 1): yanlissa ret raporuna yazilir.
fn note_ret(st: &Xi2Rec, ok: bool, did: int):<!wrt> void =
    if ok then
        ()
    else
        rej_note(st, RejXlibReturn(), did)

// --- Valuator ve Eksen İnceleme ---
// Etiket atomunun adi (XGetAtomName, Xlib'in `char *`'i) durumun tamponuna (st.label) strncpy ile kopyalanir ve ATS'te
// muhurlenir; ad XFree ile birakilir. Tampon tahsis edilmez. Etiketsiz (None = 0) ya da adsiz atom basinc degildir.
fn xi2_label_is_pressure{ld:agz}(
    xio: !X_IO | dpy: !DisplayAt(ld),
    st: &Xi2Rec,
    atom: ulint,
    did: int
):<!exn,!ref,!wrt> bool =
    if ulint_is_zero(atom) then
        false
    else let
        val name = XGetAtomName(xio | dpy, atom)
    in
        if ptr_isnot_null(name) then let
            val () = text_unseal(st.label)
            val r = c_strncpy(st.label, name, i2sz(XI2_LABEL_CAP))
            val copied = ptr_same(r, text_raw_addr(st.label))
            val () = text_seal(st.label, XI2_LABEL_CAP)
            val () = note_ret(st, copied, did)
            val () = note_ret(st, ret_eq(XFree(xio | name), 1), did)
        in
            buf_has_substr_ci(st.label, "pressure")
        end else
            false
    end

// Eksen numarasi dis veridir: [0, XI2_CARD16_MAX] araligina bir kez ayristirilir. Negatif ya da CARD16 ustu numara
// reddedilir; aygit basinc eksensiz kalir (fallback=default_pressure: xi2_process_stylus_event varsayilan basinci
// kullanir).
fn xi2_set_pressure_axis(
    st: &Xi2Rec,
    v: &XIValuatorClassInfo,
    did: Ix(XI2_MAX_DEVICES)
):<!wrt> void = let
    val @(verdict, axis) = xi2_card16_try(v.number)
in
    case+ verdict of
    | Card16Negative() => rej_note(st, RejAxisNumber(), did)
    | Card16TooLarge() => rej_note(st, RejAxisNumberRange(), did)
    | Card16Ok() => let
            val min_v = v.min
            val max_v = v.max
            var x: XI2DevInfo = dev_get(st, did)
            val () = x.pressure_axis := axis
            val () = x.pressure_min := min_v
            val () = x.pressure_max := axis_max_of(min_v, max_v)
            val () = x.slot := slot_with_pressure(x.slot)
        in
            dev_put(st, did, x)
        end
end

// Sinif kaydi (XIAnyClassInfo *): once ortak baslik kopyalanir; yalniz valuator sinifi XIValuatorClassInfo olarak
// kopyalanir (kaydin gercek tipi baslikta yazar).
fn xi2_inspect_class{ld:agz}{lc:agz}(
    xio: !X_IO | dpy: !DisplayAt(ld),
    st: &Xi2Rec,
    cls: ptr(lc),
    did: Ix(XI2_MAX_DEVICES)
):<!exn,!ref,!wrt> void = let
    var any: XIAnyClassInfo
    val () = note_copy(st, xcopy_any_class(any, cls), did)
in
    if ret_ne(any.type, XIValuatorClass) then
        ()
    else let
        var v: XIValuatorClassInfo
        val () = note_copy(st, xcopy_valuator_class(v, cls), did)
    in
        if xi2_label_is_pressure(xio | dpy, st, v.label, did) then
            xi2_set_pressure_axis(st, v, did)
        else
            ()
    end
end

// classes[c], c < ncls (ncls aygitin num_classes alani, CARD16 araligina ayristirilmis); NULL sinif atlanir.
fun xi2_inspect_class_loop{ld:agz}{lb:agz}{m:nat | m <= XI2_CARD16_MAX}{c:nat | c <= m} .<m-c>. (
    xio: !X_IO | dpy: !DisplayAt(ld),
    st: &Xi2Rec,
    classes: ptr(lb),
    did: Ix(XI2_MAX_DEVICES),
    ncls: int(m),
    c: int(c)
):<!exn,!ref,!wrt> void =
    if c < ncls then let
        var cp: Ptr0
        val () = note_copy(st, xcopy_ptr_at(cp, classes, c, ncls), did)
        val cls = cp
        val () =
            if ptr_isnot_null(cls) then
                xi2_inspect_class(xio | dpy, st, cls, did)
            else
                ()
    in
        xi2_inspect_class_loop(xio | dpy, st, classes, did, ncls, c + 1)
    end else
        ()

// Sinif sayisi dis veridir: [0, XI2_CARD16_MAX] araligina ayristirilir; negatif ya da CARD16 ustu sayi reddedilir,
// aygitin valuator'lari taranmaz (fallback=no_valuators: aygit adina gore siniflandirilmis haliyle kalir). Sinif dizisi
// NULL ise taranacak sinif yoktur.
fn xi2_inspect_device_classes{ld:agz}(
    xio: !X_IO | dpy: !DisplayAt(ld),
    st: &Xi2Rec,
    info: &XIDeviceInfo,
    did: Ix(XI2_MAX_DEVICES)
):<!exn,!ref,!wrt> void = let
    val @(v, ncls) = xi2_card16_try(info.num_classes)
    val classes = info.classes
in
    case+ v of
    | Card16Ok() =>
        if ptr_isnot_null(classes) then
            xi2_inspect_class_loop(xio | dpy, st, classes, did, ncls, 0)
        else
            ()
    | Card16Negative() => rej_note(st, RejClassCount(), did)
    | Card16TooLarge() => rej_note(st, RejClassCountRange(), did)
end

// Ada gore siniflandirma: silgi ucu silgidir, kalem anahtar sozcugu (ve "mouse" yok) kalemdir, digeri fare.
fn slot_of_name(name: string):<> DevSlot =
    if xi2_is_eraser_name(name) then
        DevEraser()
    else if xi2_is_stylus_name(name) then
        DevStylus()
    else
        DevMouse()

// Aygit adi (NULL ise bos ad; Xlib'in dizesi, kopyalanmaz).
fn device_name(info: &XIDeviceInfo):<> string = let
    val nm = info.name
in
    // NULL ad bos addir (eski C okuyucusu "" donduruyordu): ad yalniz siniflandirmada aranir, ret anlami yoktur.
    if stropt_is_some(nm) then stropt_unsome(nm) else ""
end

// Fiziksel (master olmayan) aygit: ad siniflandirmasi + valuator taramasi.
fn xi2_inspect_slave_device{ld:agz}(
    xio: !X_IO | dpy: !DisplayAt(ld),
    st: &Xi2Rec,
    info: &XIDeviceInfo,
    did: Ix(XI2_MAX_DEVICES)
):<!exn,!ref,!wrt> void = let
    val () = dev_set_slot(st, did, slot_of_name(device_name(info)))
in
    xi2_inspect_device_classes(xio | dpy, st, info, did)
end

// Aygit kimligi dis veridir: tablo araligina [0, XI2_MAX_DEVICES) bir kez ayristirilir. Aralik disi kimlik
// reddedilir (fallback=device_ignored: aygit izlenmez, ham olaylari xi2_handle_motion_event'te yok sayilir).
// Master aygitlar (cekirdek isaretci/klavye) DevMouse'tur: ham olaylari fiziksel aygittan ayrica gelir.
fn xi2_inspect_single_device{ld:agz}(
    xio: !X_IO | dpy: !DisplayAt(ld),
    st: &Xi2Rec,
    info: &XIDeviceInfo
):<!exn,!ref,!wrt> void = let
    val raw_id = info.deviceid
    val @(ok, did) = ix_try(raw_id, XI2_MAX_DEVICES)
    val master = ret_eq_either(info.use, XIMasterPointer, XIMasterKeyboard)
in
    if not(ok) then
        rej_note(st, RejDeviceId(), raw_id)
    else if not(master) then
        xi2_inspect_slave_device(xio | dpy, st, info, did)
    else
        dev_set_slot(st, did, DevMouse())
end

// devs[i], i < n (n XIQueryDevice'in *ndev'i, CARD16 araligina ayristirilmis): her aygit bir XIDeviceInfo kopyasina
// okunur.
fun xi2_inspect_devs_loop{ld:agz}{l:agz}{m:nat | m <= XI2_CARD16_MAX}{i:nat | i <= m} .<m-i>. (
    xio: !X_IO | dpy: !DisplayAt(ld),
    st: &Xi2Rec,
    devs: !DevListAt(l),
    n: int(m),
    i: int(i)
):<!exn,!ref,!wrt> void =
    if i < n then let
        var info: XIDeviceInfo
        val cr = xcopy_device_at(info, devlist_addr(devs, i2sz(0)), i, n)
        val () = note_copy(st, cr, 0)
        val () = xi2_inspect_single_device(xio | dpy, st, info)
    in
        xi2_inspect_devs_loop(xio | dpy, st, devs, n, i + 1)
    end else
        ()

// Sahipli liste: aygit sayisi dis veridir, [0, XI2_CARD16_MAX] araligina bir kez ayristirilir. Negatif ya da CARD16
// ustu sayi reddedilir (fallback=no_devices: tablo temizlenmis kalir); liste her yolda serbest birakilir.
fn xi2_inspect_device_list{ld:agz}{l:agz}(
    xio: !X_IO | dpy: !DisplayAt(ld),
    st: &Xi2Rec,
    devs: DevListAt(l),
    ndevs: int
):<!exn,!ref,!wrt> void = let
    val @(v, n) = xi2_card16_try(ndevs)
    val () =
        case+ v of
        | Card16Ok() => xi2_inspect_devs_loop(xio | dpy, st, devs, n, 0)
        | Card16Negative() => rej_note(st, RejDeviceCount(), ndevs)
        | Card16TooLarge() => rej_note(st, RejDeviceCountRange(), ndevs)
in
    XIFreeDeviceInfo(devs)
end

// Tabloyu temizle ve aygitlari yeniden sorgula. NULL liste (sorgu basarisiz) reddedilir (fallback=no_devices:
// tablo bos kalir). Taramanin ret raporu yalniz bir oncekinden farkliysa loglanir (rej_end).
fn xi2_refresh_devices{ld:agz}(
    xio: !X_IO, logio: !LOG_IO | dpy: !DisplayAt(ld),
    st: &Xi2Rec,
    cause: ScanCause
):<!exn,!ref,!wrt> void = let
    val () = xi2_clear_all_devices(st, cause)
    val () = rej_begin(st)
    var ndevs: int = 0
    val raw = XIQueryDevice(xio | dpy, XIAllDevices, ndevs)
    val () =
        if devlist_isnot_null(raw) then
            xi2_inspect_device_list(xio | dpy, st, raw, ndevs)
        else if devlist_drop_null(raw) then
            rej_note(st, RejQueryFailed(), 0)
        else
            rej_note(st, RejQueryFailed(), 0)
in
    rej_end(logio | st)
end

// --- XInput2 Başlatma ---
fn xi2_deactivate(st: &Xi2Rec, why: Xi2Init):<!wrt> Xi2Init = (st.active := 0; why)

fn xi2_query_version{ld:agz}(
    xio: !X_IO | dpy: !DisplayAt(ld),
    major: int,
    minor: int
):<!exn,!ref,!wrt> bool = let
    var maj: int = major
    var min: int = minor
in
    ret_eq(XIQueryVersion(xio | dpy, maj, min), XSuccess)
end

fn xi2_version_ok{ld:agz}(xio: !X_IO | dpy: !DisplayAt(ld)):<!exn,!ref,!wrt> bool =
    if xi2_query_version(xio | dpy, 2, 2) then
        true
    else
        xi2_query_version(xio | dpy, 2, 0)

// Olay maskesinin b. biti (bayt b/8, bit b mod 8): b tipte maske uzunlugunun icinde (b < 8 * n).
fn{} mask_set{n:pos}{b:nat | b < 8 * n}(m: &(@[uchar][n]), b: int(b)):<!wrt> void = let
    val i = b / 8
    val old = uchar2uint0(m[i])
    val bit = bounded_ubit(b mod 8)    // 1 << (b mod 8): kaydirma < 8 tipte (bounded_int nmod), T003u
in
    // daraltma yok: eski bayt (0..255) ile tek bitin (1 << 0..7) OR'u [0, 255] icindedir; uchar <-> uint <-> int deger korur.
    m[i] := int2uchar0(g0uint2int_uint_int(g0uint_lor_uint(old, bit)))
end

// Kok pencerede secilen XI2 olaylari (eski C xi2_select_root_events ile ayni bitler). Maske dizisinin
// statik uzunlugu (XI2_EVMASK_LEN) ve olay numaralari C'nin XIMaskLen(XI_LASTEVENT) / XI_* degerlerine B007 ile
// sabitlidir (x11/event.sats); mask_len alani ayni sabittir: n tipte dizinin uzunluguna esittir.
fn xi2_select_mask{ld:agz}{n:pos | 17 < 8 * n}(
    xio: !X_IO | dpy: !DisplayAt(ld),
    m: &(@[uchar][n]),
    len: int(n)
):<!exn,!ref,!wrt> bool = let
    val () = mask_set(m, XI_RAW_MOTION_C)
    val () = mask_set(m, XI_RAW_BUTTON_PRESS_C)
    val () = mask_set(m, XI_RAW_BUTTON_RELEASE_C)
    val () = mask_set(m, XI_DEVICE_CHANGED_C)
    val () = mask_set(m, XI_HIERARCHY_CHANGED_C)
    var em: XIEventMask
    val () = em.deviceid := XIAllDevices
    val () = em.mask_len := len
    val () = em.mask := addr@(m)
in
    ret_eq(XISelectEvents(xio | dpy, XDefaultRootWindow(dpy), em, 1), XSuccess)
end

fn xi2_select_root_events{ld:agz}(xio: !X_IO | dpy: !DisplayAt(ld)):<!exn,!ref,!wrt> bool = let
    // sifir maske (0 her tipte ayni deger; daraltma yok), XIMaskLen(XI_LASTEVENT) bayt (B007 ile sabit).
    var m = @[uchar][XI2_EVMASK_LEN] (int2uchar0(0))
in
    xi2_select_mask(xio | dpy, m, XI2_EVMASK_LEN_C)
end

fn xi2_activate{ld:agz}(
    xio: !X_IO, logio: !LOG_IO | dpy: !DisplayAt(ld),
    st: &Xi2Rec,
    opcode: int
):<!exn,!ref,!wrt> Xi2Init = let
    val () = st.opcode := opcode
    val () = rej_forget(st)
    val () = xi2_refresh_devices(xio, logio | dpy, st, ScanFresh())
in
    if xi2_select_root_events(xio | dpy) then
        (st.active := 1; Xi2Active())
    else
        xi2_deactivate(st, Xi2SelectFailed())
end

fn xi2_init_rec{ld:agz}(
    xio: !X_IO, logio: !LOG_IO | dpy: !DisplayAt(ld),
    st: &Xi2Rec
):<!exn,!ref,!wrt> Xi2Init = let
    var opcode: int = 0
    var first_event: int = 0
    var first_error: int = 0
    val ok_ext = XQueryExtension(xio | dpy, "XInputExtension", opcode, first_event, first_error)
in
    if ret_zero(ok_ext) then
        xi2_deactivate(st, Xi2NoExtension())
    else if xi2_version_ok(xio | dpy) then
        xi2_activate(xio, logio | dpy, st, opcode)
    else
        xi2_deactivate(st, Xi2OldVersion())
end

implement xi2_init(xio, logio | dpy, xs) = let
    val+ @XI2_BOX(st) = xs
    val r = xi2_init_rec(xio, logio | dpy, st)
    prval () = fold@(xs)
in
    r
end

// --- Ham Olay İşleme ---
// Gozlenen ham degerle eksen araligini genislet (bazi suruculer bildirdigi araligin disina cikar).
fn xi2_track_range(st: &Xi2Rec, did: DIx, raw_val: double):<!wrt> void = let
    var x: XI2DevInfo = dev_get(st, did)
    (* clamp: kirpma degil, aralik genisletme: eksen sinirlari gozlenen ham degeri kapsayacak kadar acilir (eski davranis) *)
    val () =
        if raw_val > x.pressure_max then
            x.pressure_max := raw_val
        else
            ()
    (* clamp: kirpma degil, aralik genisletme (alt sinir) *)
    val () =
        if raw_val < x.pressure_min then
            x.pressure_min := raw_val
        else
            ()
in
    dev_put(st, did, x)
end

fn xi2_axis_present(st: &Xi2Rec, did: DIx, raw_val: double):<!wrt> float = let
    val () = xi2_track_range(st, did, raw_val)
    var x: XI2DevInfo = dev_get(st, did)
    val p = pressure_normalize(raw_val, x.pressure_min, x.pressure_max)
    val () = x.last_pressure := g0float2float_float_double(p)
    val () = dev_put(st, did, x)
in
    p
end

// Eksen olayda varsa okunan normalize deger (ve son deger olarak saklanir); eksen yoksa ya da maske reddedildiyse
// (xi2_axis.dats AxisSample) son bilinen deger. CopyRet: bu ornegin Xlib kopyalarinin sonucu.
fn xi2_axis_pressure{a:nat | a <= XI2_CARD16_MAX}(
    pf: !RAW_LIVE | raw: &XIRawEvent,
    st: &Xi2Rec,
    did: DIx,
    axis: int(a)
):<!wrt> @(float, CopyRet) = let
    val @(smp, raw_val, cr) = xi2_axis_sample(pf | raw, axis)
in
    case+ smp of
    | AxisPresent() => @(xi2_axis_present(st, did, raw_val), cr)
    | AxisAbsent() => @(double2float_round((dev_get(st, did)).last_pressure), cr)
    | AxisMaskRejected() => @(double2float_round((dev_get(st, did)).last_pressure), cr)
end

fn xi2_set_tool_pressure(tip: StylusTip, p: float, now: double, inp: !InputState):<!wrt> void =
    case+ tip of
    | TipNib() => input_set_stylus_pressure(p, now, inp)
    | TipEraser() => input_set_eraser_pressure(p, now, inp)

// Basma olayinda en az 0.05 basinc (xi2_pure.sats pressure_for_event).
fn xi2_process_stylus_event(
    pf: !RAW_LIVE | raw: &XIRawEvent,
    st: &Xi2Rec,
    did: DIx,
    tip: StylusTip,
    k: Xi2EvKind,
    now: double,
    inp: !InputState
):<!wrt> CopyRet = let
    val axis = (dev_get(st, did)).pressure_axis
in
    if axis >= 0 then let
        val @(p, cr) = xi2_axis_pressure(pf | raw, st, did, axis)
        val () = xi2_set_tool_pressure(tip, pressure_for_event(k, p), now, inp)
    in
        cr
    end else let
        val () = xi2_set_tool_pressure(tip, input_get_default_pressure(), now, inp)
    in
        CopyOk()
    end
end

// Tanimsiz yuvadan ilk olay: aygit listesi BIR kez yeniden sorgulanir (DevIgnored isaretleri korunur). Kimlik hala
// listede yoksa yuva DevIgnored olur ve tek satir loglanir; o kimligin sonraki olaylari tazeleme tetiklemez (isaret
// yalniz XI_HierarchyChanged / kurulum taramasiyla silinir). Boylece bilinmeyen kimlik basina en cok bir tazeleme
// (karar: x11/xi2_pure.sats slot_route / rescan_verdict).
fn xi2_rescan_for_unknown{ld:agz}(
    xio: !X_IO, logio: !LOG_IO | dpy: !DisplayAt(ld),
    st: &Xi2Rec,
    did: DIx
):<!exn,!ref,!wrt> SlotRoute = let
    val () = xi2_refresh_devices(xio, logio | dpy, st, ScanKeepIgnored())
in
    case+ rescan_verdict(dev_slot(st, did)) of
    | RescanStillUnknown() => let
            val () = dev_set_slot(st, did, DevIgnored())
            val () = log_error(
                logio |
                "{\"level\":\"warn\",\"event\":\"xi2_device\",\"status\":\"rejected\",\"reason\":\"unknown_device_id\",\"fallback\":\"events_ignored\"}"
            )
        in
            RouteDrop()
        end
    | RescanFound() => slot_route(dev_slot(st, did))
end

fn xi2_resolve_route{ld:agz}(
    xio: !X_IO, logio: !LOG_IO | dpy: !DisplayAt(ld),
    st: &Xi2Rec,
    did: DIx
):<!exn,!ref,!wrt> SlotRoute =
    case+ slot_route(dev_slot(st, did)) of
    | RouteRescan() => xi2_rescan_for_unknown(xio, logio | dpy, st, did)
    | RouteStylus() => RouteStylus()
    | RouteEraser() => RouteEraser()
    | RouteDrop() => RouteDrop()

// Kimligi tabloya ayristirilmis aygitin ham olayi: yalniz kalem/silgi yuvasi basinci gunceller.
fn xi2_handle_device_event{ld:agz}(
    xio: !X_IO, logio: !LOG_IO, pf: !RAW_LIVE | dpy: !DisplayAt(ld),
    st: &Xi2Rec,
    raw: &XIRawEvent,
    did: Ix(XI2_MAX_DEVICES),
    k: Xi2EvKind,
    now: double,
    inp: !InputState
):<!exn,!ref,!wrt> CopyRet =
    case+ xi2_resolve_route(xio, logio | dpy, st, did) of
    | RouteStylus() => xi2_process_stylus_event(pf | raw, st, did, TipNib(), k, now, inp)
    | RouteEraser() => xi2_process_stylus_event(pf | raw, st, did, TipEraser(), k, now, inp)
    | RouteDrop() => CopyOk()
    | RouteRescan() => CopyOk()

// Ham olay verisi (cerezin data alani, XIRawEvent *) NULL degilse kopyalanir; aygit kimligi tablo araligina
// ayristirilir. Aralik disi kimlik aygit taramasinda zaten loglanarak reddedildi (event=xi2_device); burada olay basina
// tekrar loglanmaz (fallback=event_ignored).
fn xi2_handle_motion_event{ld:agz}(
    xio: !X_IO, logio: !LOG_IO, pf: !RAW_LIVE | dpy: !DisplayAt(ld),
    st: &Xi2Rec,
    data: Ptr0,
    k: Xi2EvKind,
    now: double,
    inp: !InputState
):<!exn,!ref,!wrt> CopyRet =
    if ptr_isnot_null(data) then let
        var raw: XIRawEvent
        val cr = xcopy_raw_event(raw, data)
        val @(ok, did) = ix_try(raw.deviceid, XI2_MAX_DEVICES)
    in
        if not(ok) then
            cr
        else
            copy_ret_both(
                cr,
                xi2_handle_device_event(xio, logio, pf | dpy, st, raw, did, k, now, inp)
            )
    end else
        CopyOk()

// XI2 cerez olay turu sinirda bir kez ayristirilir (x11/xi2_pure.sats xi2_ev_kind_of); dagitim kapsamli case+ ile.
// XI_HierarchyChanged ve XI_DeviceChanged xi2_select_root_events'te secilir.
fn xi2_dispatch_event_type{ld:agz}(
    xio: !X_IO, logio: !LOG_IO, pf: !RAW_LIVE | dpy: !DisplayAt(ld),
    st: &Xi2Rec,
    data: Ptr0,
    k: Xi2EvKind,
    now: double,
    inp: !InputState
):<!exn,!ref,!wrt> CopyRet =
    case+ k of
    | Xi2EvHierarchy() => (xi2_refresh_devices(xio, logio | dpy, st, ScanFresh()); CopyOk())
    | Xi2EvDeviceChanged() =>
        (xi2_refresh_devices(xio, logio | dpy, st, ScanKeepIgnored()); CopyOk())
    | Xi2EvRawPress() => xi2_handle_motion_event(xio, logio, pf | dpy, st, data, k, now, inp)
    | Xi2EvRawOther() => xi2_handle_motion_event(xio, logio, pf | dpy, st, data, k, now, inp)
    | Xi2EvOther() => CopyOk()

// Ham olay verisinin Xlib kopyalari beklenmedik donus verdiyse (ISO C'de olmaz) tek satir.
fn report_raw_copy(logio: !LOG_IO | cr: CopyRet):<!exn,!ref,!wrt> void =
    case+ cr of
    | CopyOk() => ()
    | CopyOdd() => log_error(
            logio |
            "{\"level\":\"warn\",\"event\":\"xi2_raw_event\",\"status\":\"rejected\",\"reason\":\"unexpected_return\",\"fallback\":\"ignored\"}"
        )

fn xi2_process_raw_rec{ld:agz}(
    xio: !X_IO, logio: !LOG_IO | dpy: !DisplayAt(ld),
    p_xev: &XEvent,
    now: double,
    st: &Xi2Rec,
    inp: !InputState
):<!exn,!ref,!wrt> Xi2RawOutcome =
    if ret_ne(p_xev.xcookie.extension, st.opcode) then
        RawForeign()
    else let
        val (pf | ok) = XGetEventData(xio | dpy, p_xev.xcookie)
    in
        if ok then let
            prval Some_v(live) = pf
            val k = xi2_ev_kind_of(p_xev.xcookie.evtype)
            val cr =
                xi2_dispatch_event_type(xio, logio, live | dpy, st, p_xev.xcookie.data, k, now, inp)
            val () = XFreeEventData(xio, live | dpy, p_xev.xcookie)
            val () = report_raw_copy(logio | cr)
        in
            RawHandled()
        end else let
            prval None_v() = pf
        in
            RawNoData()
        end
    end

fn xi2_process_raw_box{ld:agz}(
    xio: !X_IO, logio: !LOG_IO | dpy: !DisplayAt(ld),
    p_xev: &XEvent,
    now: double,
    xs: !Xi2State,
    inp: !InputState
):<!exn,!ref,!wrt> Xi2RawOutcome = let
    val+ @XI2_BOX(st) = xs
    val r = xi2_process_raw_rec(xio, logio | dpy, p_xev, now, st, inp)
    prval () = fold@(xs)
in
    r
end

// Uygulama: yabanci olay (baska uzanti) ve verisiz XI2 cerezi tasarim geregi yok sayilir; islenen cerez girdi
// durumunu yukarida guncelledi.
implement xi2_handle_raw_event(xio, logio | dpy, p_xev, now, xs, inp) =
    case+ xi2_process_raw_box(xio, logio | dpy, p_xev, now, xs, inp) of
    | RawHandled() => ()
    | RawForeign() => ()
    | RawNoData() => ()

implement xi2_process_raw_event(xio, logio | dpy, p_xev, now, xs, inp) =
    case+ xi2_process_raw_box(xio, logio | dpy, p_xev, now, xs, inp) of
    | RawHandled() => true
    | RawForeign() => false
    | RawNoData() => false
