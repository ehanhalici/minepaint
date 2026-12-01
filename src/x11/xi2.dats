#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
#include "sys/bounded_int.hats"

staload "sys/libc.sats"
staload "sys/log_io.sats"
staload "window/input.sats"
staload "x11/xi2_pure.sats"
staload "x11/x_io.sats"
staload "x11/devlist.sats"

// assume DevList (G03, tek sahip). DEGISMEZ: deger XIQueryDevice'in dondurdugu, henuz XIFreeDeviceInfo ile
// birakilmamis `XIDeviceInfo *` dizisinin basidir; tam bir kez c_xi2_free_devices ile birakilir (dogrusallik disarida).
// INDIRGENEMEZ: C kutuphanesinin isaretcisidir; icerigi ATS tipiyle ifade edilemez (C yapisi) ve "XIQueryDevice'tan
// geldi" olgusu dis kutuphaneye guvendir. ATS'te soyut tipi gerceklemenin tek yolu assume'dur.
assume DevList = ptr

staload "x11/raw_box.sats"
staload "x11/xi2_axis.dats"
staload "x11/display_box.sats"

// --- Düşük Seviye C Köprüsü Tanımları ---
// Okuyucular ham X/XI2 verisi dondurur (guvenilmeyen girdi): her deger bu dosyada BIR kez tipli degere ayristirilir.
extern fun c_xi2_free_devices(devs: DevList): void = "mac#xi2_free_devices"
extern fun c_xi2_device_id(devs: !DevList, idx: int): int = "mac#xi2_device_id"
extern fun c_xi2_device_is_master(devs: !DevList, idx: int): int = "mac#xi2_device_is_master"
extern fun c_xi2_device_name(devs: !DevList, idx: int): string = "mac#xi2_device_name"
extern fun c_xi2_device_num_classes(devs: !DevList, idx: int): int = "mac#xi2_device_num_classes"
extern fun c_xi2_device_class_type(
    devs: !DevList,
    dev_idx: int,
    class_idx: int
): int = "mac#xi2_device_class_type"
extern fun c_xi2_device_class_val_axis(
    devs: !DevList,
    dev_idx: int,
    class_idx: int
): int = "mac#xi2_device_class_val_axis"
extern fun c_xi2_device_class_val_min(
    devs: !DevList,
    dev_idx: int,
    class_idx: int
): double = "mac#xi2_device_class_val_min"
extern fun c_xi2_device_class_val_max(
    devs: !DevList,
    dev_idx: int,
    class_idx: int
): double = "mac#xi2_device_class_val_max"
extern fun c_xi2_cookie_extension(ev: !XEvBuf): int = "mac#xi2_cookie_extension"
extern fun c_xi2_cookie_evtype(ev: !XEvBuf): int = "mac#xi2_cookie_evtype"
extern fun c_xi2_cookie_data(pf: !RAW_LIVE | ev: !XEvBuf): MpRaw = "mac#xi2_cookie_data"
extern fun c_xi2_raw_deviceid(pf: !RAW_LIVE | data: MpRaw): int = "mac#xi2_raw_deviceid"

// POSIX string search helper (no pointer crawling required)
extern fun strcasestr(haystack: string, needle: string): ptr = "mac#strcasestr"

// --- Sabitler ---
#define XI2_VALUATOR_CLASS 2

#define XI2_MAX_DEVICES 128

#define XI2_LABEL_CAP 128

extern fun strcasestr_buf{n:int}(haystack: !Text(n), needle: string): ptr = "mac#strcasestr"

fn buf_has_substr_ci{n:int}(haystack: !Text(n), needle: string): bool =
    strcasestr_buf(haystack, needle) != the_null_ptr

fn str_has_substr_ci(haystack: string, needle: string): bool =
    strcasestr(haystack, needle) != the_null_ptr

// --- Cihaz Adı Ayrıştırma ---
fn xi2_is_mouse_name(name: string): bool = str_has_substr_ci(name, "mouse")

fn xi2_is_eraser_name(name: string): bool = str_has_substr_ci(name, "eraser")

fn xi2_is_stylus_keyword(name: string): bool =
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

fn xi2_is_stylus_name(name: string): bool =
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
datatype ScanReject =
    | RejQueryFailed
    | RejDeviceCount
    | RejDeviceCountRange
    | RejDeviceId
    | RejClassCount
    | RejClassCountRange
    | RejAxisNumber
    | RejAxisNumberRange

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

fn new_dev_info(): XI2DevInfo =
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
fn dev_get(st: &Xi2Rec, d: DIx): XI2DevInfo = arrayptr_get_at(st.devs, d)

fn dev_put(st: &Xi2Rec, d: DIx, v: XI2DevInfo): void = arrayptr_set_at(st.devs, d, v)

fn dev_slot(st: &Xi2Rec, d: DIx): DevSlot = (dev_get(st, d)).slot

fn dev_set_slot(st: &Xi2Rec, d: DIx, s: DevSlot): void = let
    var x: XI2DevInfo = dev_get(st, d)
    val () = x.slot := s
in
    dev_put(st, d, x)
end

fn xi2_clear_device(st: &Xi2Rec, d: DIx, cause: ScanCause): void = let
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

fn xi2_clear_all_devices(st: &Xi2Rec, cause: ScanCause): void = let
    fun loop{i:nat | i <= XI2_MAX_DEVICES} .<XI2_MAX_DEVICES-i>. (st: &Xi2Rec, i: int(i)): void =
        if i < XI2_MAX_DEVICES then
            (xi2_clear_device(st, i, cause); loop(st, i + 1))
        else
            ()
in
    loop(st, 0)
end

// --- Ret raporu ---
fn scan_reject_code(r: ScanReject): [c:nat | c <= 7] int(c) =
    case+ r of
    | RejQueryFailed() => 0
    | RejDeviceCount() => 1
    | RejDeviceId() => 2
    | RejClassCount() => 3
    | RejAxisNumber() => 4
    | RejDeviceCountRange() => 5
    | RejClassCountRange() => 6
    | RejAxisNumberRange() => 7

fn scan_reject_line(r: ScanReject): string =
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

fn rej_why(e: RejEntry): ScanReject = e.why

fn rej_entry_is(e: RejEntry, why: ScanReject, dev: int): bool =
    (scan_reject_code(e.why) = scan_reject_code(why)) && (e.dev = dev)

// Onceki rapor bu konumda bitmisse kayit farklidir.
fn rej_matches_prev(st: &Xi2Rec, k: Ix(XI2_REJ_CAP), why: ScanReject, dev: int): bool =
    if k < st.rej_prev_n then
        rej_entry_is(arrayptr_get_at(st.rejs, k), why, dev)
    else
        false

// Tarama basi: bu taramanin raporu bos baslar, onceki rapor karsilastirma icin saklanir (tablo kayitlari yerinde:
// k. kayit ancak karsilastirildiktan sonra uzerine yazilir).
fn rej_begin(st: &Xi2Rec): void = let
    val () = st.rej_prev_n := st.rej_n
    val () = st.rej_prev_over := st.rej_over
    val () = st.rej_n := 0
    val () = st.rej_over := false
in
    st.rej_same := true
end

// Kurulum: onceki rapor unutulur (ilk taramanin retleri her zaman loglanir).
fn rej_forget(st: &Xi2Rec): void = let
    val () = st.rej_n := 0
in
    st.rej_over := false
end

fn rej_note(st: &Xi2Rec, why: ScanReject, dev: int): void = let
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
): void =
    if i < n then (
        log_error(logio | scan_reject_line(rej_why(arrayptr_get_at(tab, i))));
        rej_log_from(logio | tab, n, i + 1)
    ) else
        ()

fn rej_log(logio: !LOG_IO | st: &Xi2Rec): void = let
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
fn rej_end(logio: !LOG_IO | st: &Xi2Rec): void = let
    val same = st.rej_same && (st.rej_n = st.rej_prev_n) && (st.rej_over = st.rej_prev_over)
in
    if same then () else rej_log(logio | st)
end

// --- Valuator ve Eksen İnceleme ---
// Etiket durumun tamponuna (st.label) okunur ve muhurlenir; tampon tahsis edilmez.
fn xi2_label_is_pressure(
    xio: !X_IO | dpy: !Display,
    st: &Xi2Rec,
    devs: !DevList,
    dev_idx: int,
    class_idx: int
): bool = let
    val ok =
        c_xi2_device_class_val_label(xio | dpy, devs, dev_idx, class_idx, st.label, XI2_LABEL_CAP)
    val () = text_seal(st.label, XI2_LABEL_CAP)
in
    if ok > 0 then
        buf_has_substr_ci(st.label, "pressure")
    else
        false
end

// Eksen numarasi dis veridir: [0, XI2_CARD16_MAX] araligina bir kez ayristirilir. Negatif ya da CARD16 ustu numara
// reddedilir; aygit basinc eksensiz kalir (fallback=default_pressure: xi2_process_stylus_event varsayilan basinci
// kullanir).
fn xi2_set_pressure_axis(
    st: &Xi2Rec,
    devs: !DevList,
    dev_idx: int,
    class_idx: int,
    did: Ix(XI2_MAX_DEVICES)
): void = let
    val @(v, axis) = xi2_card16_try(c_xi2_device_class_val_axis(devs, dev_idx, class_idx))
in
    case+ v of
    | Card16Negative() => rej_note(st, RejAxisNumber(), did)
    | Card16TooLarge() => rej_note(st, RejAxisNumberRange(), did)
    | Card16Ok() => let
            val min_v = c_xi2_device_class_val_min(devs, dev_idx, class_idx)
            val max_v = c_xi2_device_class_val_max(devs, dev_idx, class_idx)
            var x: XI2DevInfo = dev_get(st, did)
            val () = x.pressure_axis := axis
            val () = x.pressure_min := min_v
            val () = x.pressure_max := axis_max_of(min_v, max_v)
            val () = x.slot := slot_with_pressure(x.slot)
        in
            dev_put(st, did, x)
        end
end

fn xi2_inspect_valuator(
    xio: !X_IO | dpy: !Display,
    st: &Xi2Rec,
    devs: !DevList,
    dev_idx: int,
    class_idx: int,
    did: Ix(XI2_MAX_DEVICES)
): void =
    if c_xi2_device_class_type(devs, dev_idx, class_idx) != XI2_VALUATOR_CLASS then
        ()
    else if xi2_label_is_pressure(xio | dpy, st, devs, dev_idx, class_idx) then
        xi2_set_pressure_axis(st, devs, dev_idx, class_idx, did)
    else
        ()

// Ust duzey (ic ice degil): dogrusal !DevList ic ice fonksiyona yakalanamaz.
fun xi2_inspect_class_loop{m:nat | m <= XI2_CARD16_MAX}{c:nat | c <= m} .<m-c>. (
    xio: !X_IO | dpy: !Display,
    st: &Xi2Rec,
    devs: !DevList,
    dev_idx: int,
    did: Ix(XI2_MAX_DEVICES),
    ncls: int(m),
    c: int(c)
): void =
    if c < ncls then let
        val () = xi2_inspect_valuator(xio | dpy, st, devs, dev_idx, c, did)
    in
        xi2_inspect_class_loop(xio | dpy, st, devs, dev_idx, did, ncls, c + 1)
    end else
        ()

// Sinif sayisi dis veridir: [0, XI2_CARD16_MAX] araligina ayristirilir; negatif ya da CARD16 ustu sayi reddedilir,
// aygitin valuator'lari taranmaz (fallback=no_valuators: aygit adina gore siniflandirilmis haliyle kalir).
fn xi2_inspect_device_classes(
    xio: !X_IO | dpy: !Display,
    st: &Xi2Rec,
    devs: !DevList,
    dev_idx: int,
    did: Ix(XI2_MAX_DEVICES)
): void = let
    val @(v, ncls) = xi2_card16_try(c_xi2_device_num_classes(devs, dev_idx))
in
    case+ v of
    | Card16Ok() => xi2_inspect_class_loop(xio | dpy, st, devs, dev_idx, did, ncls, 0)
    | Card16Negative() => rej_note(st, RejClassCount(), did)
    | Card16TooLarge() => rej_note(st, RejClassCountRange(), did)
end

// Ada gore siniflandirma: silgi ucu silgidir, kalem anahtar sozcugu (ve "mouse" yok) kalemdir, digeri fare.
fn slot_of_name(name: string): DevSlot =
    if xi2_is_eraser_name(name) then
        DevEraser()
    else if xi2_is_stylus_name(name) then
        DevStylus()
    else
        DevMouse()

// Fiziksel (master olmayan) aygit: ad siniflandirmasi + valuator taramasi.
fn xi2_inspect_slave_device(
    xio: !X_IO | dpy: !Display,
    st: &Xi2Rec,
    devs: !DevList,
    idx: int,
    did: Ix(XI2_MAX_DEVICES)
): void = let
    val () = dev_set_slot(st, did, slot_of_name(c_xi2_device_name(devs, idx)))
in
    xi2_inspect_device_classes(xio | dpy, st, devs, idx, did)
end

// Aygit kimligi dis veridir: tablo araligina [0, XI2_MAX_DEVICES) bir kez ayristirilir. Aralik disi kimlik
// reddedilir (fallback=device_ignored: aygit izlenmez, ham olaylari xi2_handle_motion_event'te yok sayilir).
// Master aygitlar (cekirdek isaretci/klavye) DevMouse'tur: ham olaylari fiziksel aygittan ayrica gelir.
fn xi2_inspect_single_device(
    xio: !X_IO | dpy: !Display,
    st: &Xi2Rec,
    devs: !DevList,
    idx: int
): void = let
    val raw_id = c_xi2_device_id(devs, idx)
    val @(ok, did) = ix_try(raw_id, XI2_MAX_DEVICES)
in
    if not(ok) then
        rej_note(st, RejDeviceId(), raw_id)
    else if c_xi2_device_is_master(devs, idx) = 0 then
        xi2_inspect_slave_device(xio | dpy, st, devs, idx, did)
    else
        dev_set_slot(st, did, DevMouse())
end

fun xi2_inspect_devs_loop{m:nat | m <= XI2_CARD16_MAX}{i:nat | i <= m} .<m-i>. (
    xio: !X_IO | dpy: !Display,
    st: &Xi2Rec,
    devs: !DevList,
    n: int(m),
    i: int(i)
): void =
    if i < n then let
        val () = xi2_inspect_single_device(xio | dpy, st, devs, i)
    in
        xi2_inspect_devs_loop(xio | dpy, st, devs, n, i + 1)
    end else
        ()

// Sahipli liste: aygit sayisi dis veridir, [0, XI2_CARD16_MAX] araligina bir kez ayristirilir. Negatif ya da CARD16
// ustu sayi reddedilir (fallback=no_devices: tablo temizlenmis kalir); liste her yolda serbest birakilir.
fn xi2_inspect_device_list(
    xio: !X_IO | dpy: !Display,
    st: &Xi2Rec,
    devs: DevList,
    ndevs: int
): void = let
    val @(v, n) = xi2_card16_try(ndevs)
    val () =
        case+ v of
        | Card16Ok() => xi2_inspect_devs_loop(xio | dpy, st, devs, n, 0)
        | Card16Negative() => rej_note(st, RejDeviceCount(), ndevs)
        | Card16TooLarge() => rej_note(st, RejDeviceCountRange(), ndevs)
in
    c_xi2_free_devices(devs)
end

// Tabloyu temizle ve aygitlari yeniden sorgula. NULL liste (sorgu basarisiz) reddedilir (fallback=no_devices:
// tablo bos kalir). Taramanin ret raporu yalniz bir oncekinden farkliysa loglanir (rej_end).
fn xi2_refresh_devices(
    xio: !X_IO, logio: !LOG_IO | dpy: !Display,
    st: &Xi2Rec,
    cause: ScanCause
): void = let
    val () = xi2_clear_all_devices(st, cause)
    val () = rej_begin(st)
    var ndevs: int = 0
    val raw = c_xi2_query_devices(xio | dpy, addr@ ndevs)
    val () =
        if ptr_isnot_null(raw) then
            xi2_inspect_device_list(xio | dpy, st, raw, ndevs)
        else
            rej_note(st, RejQueryFailed(), 0)
in
    rej_end(logio | st)
end

// --- XInput2 Başlatma ---
fn xi2_deactivate(st: &Xi2Rec, why: Xi2Init): Xi2Init = (st.active := 0; why)

fn xi2_version_ok(xio: !X_IO | dpy: !Display): bool =
    (c_xi2_query_version(xio | dpy, 2, 2) > 0) || (c_xi2_query_version(xio | dpy, 2, 0) > 0)

fn xi2_activate(xio: !X_IO, logio: !LOG_IO | dpy: !Display, st: &Xi2Rec, opcode: int): Xi2Init = let
    val () = st.opcode := opcode
    val () = rej_forget(st)
    val () = xi2_refresh_devices(xio, logio | dpy, st, ScanFresh())
in
    if c_xi2_select_root_events(xio | dpy) = 0 then
        xi2_deactivate(st, Xi2SelectFailed())
    else
        (st.active := 1; Xi2Active())
end

fn xi2_init_rec(xio: !X_IO, logio: !LOG_IO | dpy: !Display, st: &Xi2Rec): Xi2Init = let
    var opcode: int = 0
    val ok_ext = c_xi2_query_extension(xio | dpy, addr@ opcode)
in
    if ok_ext = 0 then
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
fn xi2_track_range(st: &Xi2Rec, did: DIx, raw_val: double): void = let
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

fn xi2_axis_present(st: &Xi2Rec, did: DIx, raw_val: double): float = let
    val () = xi2_track_range(st, did, raw_val)
    var x: XI2DevInfo = dev_get(st, did)
    val p = pressure_normalize(raw_val, x.pressure_min, x.pressure_max)
    val () = x.last_pressure := g0float2float_float_double(p)
    val () = dev_put(st, did, x)
in
    p
end

// Eksen olayda varsa okunan normalize deger (ve son deger olarak saklanir); eksen yoksa ya da maske reddedildiyse
// (xi2_axis.dats AxisSample) son bilinen deger.
fn xi2_axis_pressure{a:nat | a <= XI2_CARD16_MAX}(
    pf: !RAW_LIVE | raw_data: MpRaw,
    st: &Xi2Rec,
    did: DIx,
    axis: int(a)
): float = let
    val @(smp, raw_val) = xi2_axis_sample(pf | raw_data, axis)
in
    case+ smp of
    | AxisPresent() => xi2_axis_present(st, did, raw_val)
    | AxisAbsent() => g0float2float_double_float((dev_get(st, did)).last_pressure)
    | AxisMaskRejected() => g0float2float_double_float((dev_get(st, did)).last_pressure)
end

// Basma olayinda en az 0.05 basinc (xi2_pure.sats pressure_for_event).
fn xi2_compute_norm{a:nat | a <= XI2_CARD16_MAX}(
    pf: !RAW_LIVE | raw_data: MpRaw,
    st: &Xi2Rec,
    did: DIx,
    axis: int(a),
    k: Xi2EvKind
): float = pressure_for_event(k, xi2_axis_pressure(pf | raw_data, st, did, axis))

fn xi2_set_tool_pressure(tip: StylusTip, p: float, now: double, inp: !InputState): void =
    case+ tip of
    | TipNib() => input_set_stylus_pressure(p, now, inp)
    | TipEraser() => input_set_eraser_pressure(p, now, inp)

fn xi2_process_stylus_event(
    pf: !RAW_LIVE | raw_data: MpRaw,
    st: &Xi2Rec,
    did: DIx,
    tip: StylusTip,
    k: Xi2EvKind,
    now: double,
    inp: !InputState
): void = let
    val axis = (dev_get(st, did)).pressure_axis
in
    if axis >= 0 then
        xi2_set_tool_pressure(tip, xi2_compute_norm(pf | raw_data, st, did, axis, k), now, inp)
    else
        xi2_set_tool_pressure(tip, input_get_default_pressure(), now, inp)
end

// Tanimsiz yuvadan ilk olay: aygit listesi BIR kez yeniden sorgulanir (DevIgnored isaretleri korunur). Kimlik hala
// listede yoksa yuva DevIgnored olur ve tek satir loglanir; o kimligin sonraki olaylari tazeleme tetiklemez (isaret
// yalniz XI_HierarchyChanged / kurulum taramasiyla silinir). Boylece bilinmeyen kimlik basina en cok bir tazeleme
// (karar: x11/xi2_pure.sats slot_route / rescan_verdict).
fn xi2_rescan_for_unknown(
    xio: !X_IO, logio: !LOG_IO | dpy: !Display,
    st: &Xi2Rec,
    did: DIx
): SlotRoute = let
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

fn xi2_resolve_route(xio: !X_IO, logio: !LOG_IO | dpy: !Display, st: &Xi2Rec, did: DIx): SlotRoute =
    case+ slot_route(dev_slot(st, did)) of
    | RouteRescan() => xi2_rescan_for_unknown(xio, logio | dpy, st, did)
    | RouteStylus() => RouteStylus()
    | RouteEraser() => RouteEraser()
    | RouteDrop() => RouteDrop()

// Kimligi tabloya ayristirilmis aygitin ham olayi: yalniz kalem/silgi yuvasi basinci gunceller.
fn xi2_handle_device_event(
    xio: !X_IO, logio: !LOG_IO, pf: !RAW_LIVE | dpy: !Display,
    st: &Xi2Rec,
    raw_data: MpRaw,
    did: Ix(XI2_MAX_DEVICES),
    k: Xi2EvKind,
    now: double,
    inp: !InputState
): void =
    case+ xi2_resolve_route(xio, logio | dpy, st, did) of
    | RouteStylus() => xi2_process_stylus_event(pf | raw_data, st, did, TipNib(), k, now, inp)
    | RouteEraser() => xi2_process_stylus_event(pf | raw_data, st, did, TipEraser(), k, now, inp)
    | RouteDrop() => ()
    | RouteRescan() => ()

// Ham olayin aygit kimligi tablo araligina ayristirilir. Aralik disi kimlik aygit taramasinda zaten
// loglanarak reddedildi (event=xi2_device); burada olay basina tekrar loglanmaz (fallback=event_ignored).
fn xi2_handle_motion_event(
    xio: !X_IO, logio: !LOG_IO, pf: !RAW_LIVE | dpy: !Display,
    st: &Xi2Rec,
    raw_data: MpRaw,
    k: Xi2EvKind,
    now: double,
    inp: !InputState
): void =
    if raw_is_null(raw_data) != 0 then
        ()
    else let
        val @(ok, did) = ix_try(c_xi2_raw_deviceid(pf | raw_data), XI2_MAX_DEVICES)
    in
        if not(ok) then
            ()
        else
            xi2_handle_device_event(xio, logio, pf | dpy, st, raw_data, did, k, now, inp)
    end

// XI2 cerez olay turu sinirda bir kez ayristirilir (x11/xi2_pure.sats xi2_ev_kind_of); dagitim kapsamli case+ ile.
// XI_HierarchyChanged ve XI_DeviceChanged xi2_raw.cats xi2_select_root_events'te secilir.
fn xi2_dispatch_event_type(
    xio: !X_IO, logio: !LOG_IO, pf: !RAW_LIVE | dpy: !Display,
    st: &Xi2Rec,
    p_xev: !XEvBuf,
    k: Xi2EvKind,
    now: double,
    inp: !InputState
): void =
    case+ k of
    | Xi2EvHierarchy() => xi2_refresh_devices(xio, logio | dpy, st, ScanFresh())
    | Xi2EvDeviceChanged() => xi2_refresh_devices(xio, logio | dpy, st, ScanKeepIgnored())
    | Xi2EvRawPress() => xi2_handle_motion_event(
            xio, logio, pf | dpy,
            st,
            c_xi2_cookie_data(pf | p_xev),
            k,
            now,
            inp
        )
    | Xi2EvRawOther() => xi2_handle_motion_event(
            xio, logio, pf | dpy,
            st,
            c_xi2_cookie_data(pf | p_xev),
            k,
            now,
            inp
        )
    | Xi2EvOther() => ()

fn xi2_process_raw_rec(
    xio: !X_IO, logio: !LOG_IO | dpy: !Display,
    p_xev: !XEvBuf,
    now: double,
    st: &Xi2Rec,
    inp: !InputState
): Xi2RawOutcome =
    if c_xi2_cookie_extension(p_xev) != st.opcode then
        RawForeign()
    else let
        val (pf | ok) = c_xi2_cookie_get_data(xio | dpy, p_xev)
    in
        if ok then let
            prval Some_v(live) = pf
            val k = xi2_ev_kind_of(c_xi2_cookie_evtype(p_xev))
            val () = xi2_dispatch_event_type(xio, logio, live | dpy, st, p_xev, k, now, inp)
            val () = c_xi2_cookie_free_data(xio, live | dpy, p_xev)
        in
            RawHandled()
        end else let
            prval None_v() = pf
        in
            RawNoData()
        end
    end

fn xi2_process_raw_box(
    xio: !X_IO, logio: !LOG_IO | dpy: !Display,
    p_xev: !XEvBuf,
    now: double,
    xs: !Xi2State,
    inp: !InputState
): Xi2RawOutcome = let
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
