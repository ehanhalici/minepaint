#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
#include "sys/airlock.hats"
#include "sys/arena.hats"

staload "sys/libc.sats"
staload "sys/log_io.sats"
staload "window/input.sats"
staload "x11/x_io.sats"
staload "x11/devlist.sats"

// Sanctioned assume (DevList): sahipli cihaz listesi C tarafinda bir ptr'dir.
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
#define XI2_HIERARCHY_CHANGED 11
#define XI2_DEVICE_CHANGED 1
#define XI2_RAW_MOTION 17
#define XI2_RAW_BUTTON_PRESS 15
#define XI2_RAW_BUTTON_RELEASE 16

#define XI2_MAX_DEVICES 128

// --- Aritmetik Yardımcıları ---
fn f_lt(a: float, b: float): bool = g0float_lt(a, b)

fn d_sub(a: double, b: double): double = g0float_sub(a, b)

fn d_div(a: double, b: double): double = g0float_div(a, b)

fn d_lt(a: double, b: double): bool = g0float_lt(a, b)

fn d_gt(a: double, b: double): bool = g0float_gt(a, b)

fn d_lte(a: double, b: double): bool = g0float_lte(a, b)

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
// Basinc ekseni: ~1 = "eksen yok" nobetcisi tipte gorunur (G15); gecerli eksen dogal sayidir.
typedef AxisSlot = [a:int | a >= ~1] int(a)

typedef XI2DevInfo = @{
    deviceid = int,
    is_stylus = int,
    is_eraser = int,
    is_master = int,
    pressure_axis = AxisSlot,
    pressure_min = double,
    pressure_max = double,
    last_pressure = double
}

// Aygit tablosu: XI2_MAX_DEVICES adet tipli kayit referansi (ham ptr aritmetigi yok); indeks Ix(128).
typedef DevTab = arrayref(ref(XI2DevInfo), 128)

typedef XI2BackendState = @{
    opcode = int,
    active = int,
    devs = DevTab
}

fn new_dev_info(): ref(XI2DevInfo) =
    ref<XI2DevInfo>(@{
        deviceid = ~1,
        is_stylus = 0,
        is_eraser = 0,
        is_master = 0,
        pressure_axis = ~1,
        pressure_min = 0.0,
        pressure_max = 1.0,
        last_pressure = 0.8
    })

val g_devs: DevTab = arrayref_make_elt<ref(XI2DevInfo)>(i2sz(128), new_dev_info())

// Her yuvaya ayri kayit (olcu 128 - i).
fun fill_devs{i:nat | i <= 128} .<128-i>. (i: int(i)): void =
    if i < 128 then
        (g_devs[i] := new_dev_info(); fill_devs(i + 1))
    else
        ()

val () = fill_devs(0)

val g_xi = ref<XI2BackendState>(@{opcode = 0, active = 0, devs = g_devs})

fn xi2_state_ref(): ref(XI2BackendState) = g_xi

fn xi2_clear_device(dev: ref(XI2DevInfo)): void = let
    val () = dev->deviceid := ~1
    val () = dev->is_stylus := 0
    val () = dev->is_eraser := 0
    val () = dev->is_master := 0
    val () = dev->pressure_axis := ~1
    val () = dev->pressure_min := 0.0
    val () = dev->pressure_max := 1.0
    val () = dev->last_pressure := 0.8
in
    ()
end

fn xi2_clear_all_devices(base: DevTab): void = let
    fun loop{i:nat | i <= XI2_MAX_DEVICES} .<XI2_MAX_DEVICES-i>. (i: int(i)): void =
        if i < XI2_MAX_DEVICES then
            (xi2_clear_device(base[i]); loop(i + 1))
        else
            ()
in
    loop(0)
end

// --- Valuator ve Eksen İnceleme ---
fn xi2_label_is_pressure(
    xio: !X_IO | dpy: !Display,
    devs: !DevList,
    dev_idx: int,
    class_idx: int
): bool = let
    val buf = text_new(128)
    val ok = c_xi2_device_class_val_label(xio | dpy, devs, dev_idx, class_idx, buf, 128)
    val () = text_seal(buf, 128)
    val is_press =
        if ok > 0 then
            buf_has_substr_ci(buf, "pressure")
        else
            false
    val () = text_free(buf)
in
    is_press
end

// Eksen numarasi dis veridir: dogal sayiya bir kez ayristirilir. Negatif numara reddedilir; aygit basinc
// eksensiz kalir (fallback=default_pressure: xi2_process_stylus_event varsayilan basinci kullanir).
fn xi2_set_pressure_axis(
    logio: !LOG_IO | devs: !DevList,
    dev_idx: int,
    class_idx: int,
    dev: ref(XI2DevInfo)
): void = let
    val @(ok, axis) = nat_try(c_xi2_device_class_val_axis(devs, dev_idx, class_idx))
in
    if ok then let
        val min_v = c_xi2_device_class_val_min(devs, dev_idx, class_idx)
        val max_v = c_xi2_device_class_val_max(devs, dev_idx, class_idx)
        val () = dev->pressure_axis := axis
        val () = dev->pressure_min := min_v
        val () = dev->pressure_max := (if d_lte(max_v, min_v) then min_v + 1.0 else max_v)
    in
        dev->is_stylus := 1
    end else
        log_error(
            logio | "{\"level\":\"warn\",\"event\":\"xi2_pressure_axis\",\"status\":\"rejected\",\"reason\":\"negative_axis_number\",\"fallback\":\"default_pressure\"}"
        )
end

fn xi2_inspect_valuator(
    xio: !X_IO, logio: !LOG_IO | dpy: !Display,
    devs: !DevList,
    dev_idx: int,
    class_idx: int,
    dev_p: ref(XI2DevInfo)
): void =
    if c_xi2_device_class_type(devs, dev_idx, class_idx) != XI2_VALUATOR_CLASS then
        ()
    else if xi2_label_is_pressure(xio | dpy, devs, dev_idx, class_idx) then
        xi2_set_pressure_axis(logio | devs, dev_idx, class_idx, dev_p)
    else
        ()

// Ust duzey (ic ice degil): dogrusal !DevList ic ice fonksiyona yakalanamaz.
fun xi2_inspect_class_loop{m:nat}{c:nat | c <= m} .<m-c>. (
    xio: !X_IO, logio: !LOG_IO | dpy: !Display,
    devs: !DevList,
    dev_idx: int,
    dev_p: ref(XI2DevInfo),
    ncls: int(m),
    c: int(c)
): void =
    if c < ncls then let
        val () = xi2_inspect_valuator(xio, logio | dpy, devs, dev_idx, c, dev_p)
    in
        xi2_inspect_class_loop(xio, logio | dpy, devs, dev_idx, dev_p, ncls, c + 1)
    end else
        ()

// Sinif sayisi dis veridir: negatif sayi reddedilir, aygitin valuator'lari taranmaz
// (fallback=no_valuators: aygit adina gore siniflandirilmis haliyle kalir).
fn xi2_inspect_device_classes(
    xio: !X_IO, logio: !LOG_IO | dpy: !Display,
    devs: !DevList,
    dev_idx: int,
    dev_p: ref(XI2DevInfo)
): void = let
    val @(ok, ncls) = nat_try(c_xi2_device_num_classes(devs, dev_idx))
in
    if ok then
        xi2_inspect_class_loop(xio, logio | dpy, devs, dev_idx, dev_p, ncls, 0)
    else
        log_error(
            logio | "{\"level\":\"warn\",\"event\":\"xi2_device_classes\",\"status\":\"rejected\",\"reason\":\"negative_class_count\",\"fallback\":\"no_valuators\"}"
        )
end

// Ada gore kalem/silgi siniflandirmasi (silgi ucu her zaman kalem sayilir).
fn xi2_classify_by_name(dev: ref(XI2DevInfo), name: string): void = let
    val is_eraser = xi2_is_eraser_name(name)
    val () = if is_eraser then dev->is_eraser := 1 else ()
in
    if is_eraser || xi2_is_stylus_name(name) then dev->is_stylus := 1 else ()
end

// Fiziksel (master olmayan) aygit: ad siniflandirmasi + valuator taramasi.
fn xi2_inspect_slave_device(
    xio: !X_IO, logio: !LOG_IO | dpy: !Display,
    devs: !DevList,
    idx: int,
    dev: ref(XI2DevInfo)
): void = let
    val () = xi2_classify_by_name(dev, c_xi2_device_name(devs, idx))
in
    xi2_inspect_device_classes(xio, logio | dpy, devs, idx, dev)
end

// Aygit kimligi dis veridir: tablo araligina [0, XI2_MAX_DEVICES) bir kez ayristirilir. Aralik disi kimlik
// reddedilir (fallback=device_ignored: aygit izlenmez, ham olaylari xi2_handle_motion_event'te yok sayilir).
fn xi2_inspect_single_device(
    xio: !X_IO, logio: !LOG_IO | dpy: !Display,
    devs: !DevList,
    idx: int,
    base: DevTab
): void = let
    val @(ok, did) = ix_try(c_xi2_device_id(devs, idx), XI2_MAX_DEVICES)
in
    if ok then let
        val dev = base[did]
        val () = dev->deviceid := did
        val is_master = c_xi2_device_is_master(devs, idx)
        val () = dev->is_master := is_master
    in
        if is_master = 0 then xi2_inspect_slave_device(xio, logio | dpy, devs, idx, dev) else ()
    end else
        log_error(
            logio | "{\"level\":\"warn\",\"event\":\"xi2_device\",\"status\":\"rejected\",\"reason\":\"device_id_out_of_range\",\"fallback\":\"device_ignored\"}"
        )
end

fun xi2_inspect_devs_loop{m:nat}{i:nat | i <= m} .<m-i>. (
    xio: !X_IO, logio: !LOG_IO | dpy: !Display,
    devs: !DevList,
    base: DevTab,
    n: int(m),
    i: int(i)
): void =
    if i < n then let
        val () = xi2_inspect_single_device(xio, logio | dpy, devs, i, base)
    in
        xi2_inspect_devs_loop(xio, logio | dpy, devs, base, n, i + 1)
    end else
        ()

// Sahipli liste: aygit sayisi dis veridir, dogal sayiya bir kez ayristirilir. Negatif sayi reddedilir
// (fallback=no_devices: tablo temizlenmis kalir); liste her iki yolda da serbest birakilir.
fn xi2_inspect_device_list(
    xio: !X_IO, logio: !LOG_IO | dpy: !Display,
    devs: DevList,
    ndevs: int,
    base: DevTab
): void = let
    val @(ok, n) = nat_try(ndevs)
    val () =
        if ok then
            xi2_inspect_devs_loop(xio, logio | dpy, devs, base, n, 0)
        else
            log_error(
                logio | "{\"level\":\"warn\",\"event\":\"xi2_query_devices\",\"status\":\"rejected\",\"reason\":\"negative_device_count\",\"fallback\":\"no_devices\"}"
            )
in
    c_xi2_free_devices(devs)
end

// Tabloyu temizle ve aygitlari yeniden sorgula; NULL liste (sorgu basarisiz) tabloyu bos birakir.
fn xi2_refresh_devices_internal(xio: !X_IO, logio: !LOG_IO | dpy: !Display, base: DevTab): void = let
    val () = xi2_clear_all_devices(base)
    var ndevs: int = 0
    val raw = c_xi2_query_devices(xio | dpy, addr@ ndevs)
in
    if ptr_isnot_null(raw) then xi2_inspect_device_list(xio, logio | dpy, raw, ndevs, base) else ()
end

// --- Basınç Değeri Normalizasyonu ---
fn xi2_normalize_pressure(raw_val: double, min_v: double, max_v: double): float = let
    val range = d_sub(max_v, min_v)
    val r = if d_lte(range, 0.0) then 1.0 else range
    val norm = d_div(d_sub(raw_val, min_v), r)
    val cl1 = if d_lt(norm, 0.0) then 0.0 else norm
    val cl2 = if d_gt(cl1, 1.0) then 1.0 else cl1
in
    g0float2float_double_float(cl2)
end

// --- XInput2 Başlatma ---
fn xi2_deactivate(st: ref(XI2BackendState), why: Xi2Init): Xi2Init = (st->active := 0; why)

fn xi2_version_ok(xio: !X_IO | dpy: !Display): bool =
    (c_xi2_query_version(xio | dpy, 2, 2) > 0) || (c_xi2_query_version(xio | dpy, 2, 0) > 0)

fn xi2_activate(
    xio: !X_IO, logio: !LOG_IO | dpy: !Display,
    st: ref(XI2BackendState),
    opcode: int
): Xi2Init = let
    val () = st->opcode := opcode
    val () = xi2_refresh_devices_internal(xio, logio | dpy, st->devs)
in
    if c_xi2_select_root_events(xio | dpy) = 0 then
        xi2_deactivate(st, Xi2SelectFailed())
    else
        (st->active := 1; Xi2Active())
end

implement xi2_init(xio, logio | dpy) = let
    val st = xi2_state_ref()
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

// --- Ham Olay İşleme ---
// Gozlenen ham degerle eksen araligini genislet (bazi suruculer bildirdigi araligin disina cikar).
fn xi2_track_range(dev: ref(XI2DevInfo), raw_val: double): void = let
    val () = if raw_val > dev->pressure_max then dev->pressure_max := raw_val else ()
in
    if raw_val < dev->pressure_min then dev->pressure_min := raw_val else ()
end

// Eksen olayda varsa okunan normalize deger (ve son deger olarak saklanir), yoksa son bilinen deger.
fn xi2_axis_pressure{a:nat}(
    pf: !RAW_LIVE | raw_data: MpRaw,
    dev: ref(XI2DevInfo),
    axis: int(a)
): float =
    if xi2_axis_has(pf | raw_data, axis) then let
        val raw_val = xi2_axis_read(pf | raw_data, axis)
        val () = xi2_track_range(dev, raw_val)
        val p = xi2_normalize_pressure(raw_val, dev->pressure_min, dev->pressure_max)
        val () = dev->last_pressure := g0float2float_float_double(p)
    in
        p
    end else
        g0float2float_double_float(dev->last_pressure)

// Basma olayinda en az 0.05 basinc: dokunus ani sifir basincla kaybolmaz.
fn xi2_compute_norm{a:nat}(
    pf: !RAW_LIVE | raw_data: MpRaw,
    dev: ref(XI2DevInfo),
    axis: int(a),
    evtype: int
): float = let
    val norm = xi2_axis_pressure(pf | raw_data, dev, axis)
in
    if (evtype = XI2_RAW_BUTTON_PRESS) * (f_lt(norm, 0.05f)) then 0.05f else norm
end

fn xi2_set_tool_pressure(dev: ref(XI2DevInfo), p: float, now: double): void =
    if dev->is_eraser > 0 then
        input_set_eraser_pressure(p, now)
    else
        input_set_stylus_pressure(p, now)

fn xi2_process_stylus_event(
    pf: !RAW_LIVE | raw_data: MpRaw,
    dev: ref(XI2DevInfo),
    evtype: int,
    now: double
): void = let
    val axis = dev->pressure_axis
in
    if axis >= 0 then
        xi2_set_tool_pressure(dev, xi2_compute_norm(pf | raw_data, dev, axis, evtype), now)
    else
        xi2_set_tool_pressure(dev, input_get_default_pressure(), now)
end

// Tanimsiz yuvadan gelen olay yeni takilmis bir aygita isaret eder: once tablo tazelenir.
fn xi2_known_device(
    xio: !X_IO, logio: !LOG_IO | dpy: !Display,
    st: ref(XI2BackendState),
    did: Ix(XI2_MAX_DEVICES)
): ref(XI2DevInfo) = let
    val base = st->devs
    val () =
        if (base[did])->deviceid = ~1 then
            xi2_refresh_devices_internal(xio, logio | dpy, base)
        else
            ()
in
    base[did]
end

// Ham olayin aygit kimligi tablo araligina ayristirilir. Aralik disi kimlik aygit taramasinda zaten
// loglanarak reddedildi (event=xi2_device); burada olay basina tekrar loglanmaz (fallback=event_ignored).
fn xi2_handle_motion_event(
    xio: !X_IO, logio: !LOG_IO, pf: !RAW_LIVE | dpy: !Display,
    st: ref(XI2BackendState),
    raw_data: MpRaw,
    evtype: int,
    now: double
): void =
    if raw_is_null(raw_data) != 0 then
        ()
    else let
        val @(ok, did) = ix_try(c_xi2_raw_deviceid(pf | raw_data), XI2_MAX_DEVICES)
    in
        if ok then let
            val dev = xi2_known_device(xio, logio | dpy, st, did)
        in
            if dev->is_stylus > 0 then xi2_process_stylus_event(pf | raw_data, dev, evtype, now) else ()
        end else
            ()
    end

// XI2 cerez olay turu sinirda bir kez ayristirilir; dagitim kapsamli case+ ile yapilir.
datatype Xi2EvKind =
    | Xi2EvTopology
    | Xi2EvRaw
    | Xi2EvOther

fn xi2_ev_kind_of(evtype: int): Xi2EvKind =
    if (evtype = XI2_HIERARCHY_CHANGED) || (evtype = XI2_DEVICE_CHANGED) then
        Xi2EvTopology()
    else if (evtype = XI2_RAW_MOTION)
        || (evtype = XI2_RAW_BUTTON_PRESS)
        || (evtype = XI2_RAW_BUTTON_RELEASE)
    then
        Xi2EvRaw()
    else
        Xi2EvOther()

fn xi2_dispatch_event_type(
    xio: !X_IO, logio: !LOG_IO, pf: !RAW_LIVE | dpy: !Display,
    st: ref(XI2BackendState),
    p_xev: !XEvBuf,
    evtype: int,
    now: double
): void =
    case+ xi2_ev_kind_of(evtype) of
    | Xi2EvTopology() => xi2_refresh_devices_internal(xio, logio | dpy, st->devs)
    | Xi2EvRaw() =>
        xi2_handle_motion_event(xio, logio, pf | dpy, st, c_xi2_cookie_data(pf | p_xev), evtype, now)
    | Xi2EvOther() => ()

implement xi2_process_raw_event(xio, logio | dpy, p_xev, now) = let
    val st = xi2_state_ref()
in
    if c_xi2_cookie_extension(p_xev) != st->opcode then
        false
    else let
        val (pf | ok) = c_xi2_cookie_get_data(xio | dpy, p_xev)
    in
        if ok then let
            prval Some_v(live) = pf
            val evtype = c_xi2_cookie_evtype(p_xev)
            val () = xi2_dispatch_event_type(xio, logio, live | dpy, st, p_xev, evtype, now)
            val () = c_xi2_cookie_free_data(xio, live | dpy, p_xev)
        in
            true
        end else let
            prval None_v() = pf
        in
            false
        end
    end
end
