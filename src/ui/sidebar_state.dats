#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"

staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "ui/state.dats"
staload "ui/slider_id.sats"
staload "brushes/brush_group.sats"
staload "brushes/catalog.sats"
staload "ui/palette.dats"
staload "ui/session.dats"
staload "ui/color.sats"
staload "canvas/canvas.sats"
staload "ui/sidebar_state.sats"
staload "ui/ui.sats"

fn f_add(a: float, b: float): float = g0float_add_float(a, b)

fn f_sub(a: float, b: float): float = g0float_sub_float(a, b)

fn f_mul(a: float, b: float): float = g0float_mul_float(a, b)

fn f_div(a: float, b: float): float = g0float_div_float(a, b)

fn f_min(a: float, b: float): float = if g0float_lt(a, b) then a else b

fn f_max(a: float, b: float): float = if g0float_gt(a, b) then a else b

fn f_clamp(x: float, lo: float, hi: float): float = f_max(lo, f_min(hi, x))

// --- Sidebar Sekme Etiketleri ---
implement tab_label(g) =
    case+ g of
    | GroupDieterle() => "DIET"
    | GroupClassic() => "CLAS"
    | GroupDeevad() => "DEEV"
    | GroupFavorites() => "FAV"
    | GroupRamon() => "RAMO"
    | GroupExperimental() => "EXPR"
    | GroupTanda() => "TAND"
    | GroupKaerhon() => "KAER"

// --- Kaydırma Listesi Boyutu ve Kısıtlama ---
implement list_visible(sh) = let
    val space = f_sub(sh, 578.0f)
    val n = airlock_int(g0float2int_float_int(f_div(space, 18.0f)))
in
    (* clamp: yerlesim politikasi; panel kisa olsa da liste basligi altinda bir satir ayrilir *)
    if n < 1 then 1 else n
end

// En buyuk kaydirma: liste gorunen satirlardan uzunsa count - vis, degilse 0.
fn scroll_max(count: int, vis: int): [m:nat] int(m) = let
    val c = airlock_int(count)
    val v = airlock_int(vis)
in
    if c > v then c - v else 0
end

implement clamp_scroll(scroll, count, vis) = let
    val m = scroll_max(count, vis)
    val s = airlock_int(scroll)
in
    (* clamp: kaydirma kullanici girdisi degil, pencere/liste boyutuna bagli yerlesim durumudur *)
    if s < 0 then 0 else if s > m then m else s
end

// --- Fırça Ayar Kaydırıcıları Bilgisi ---
fn get_slider_info(i: SliderId): @(string, int, float, float, float) = let
    val u = ui_get()
in
    case+ i of
    | SliderSize() => @("SIZE", 3, ~2.0f, 6.0f, u->val0)
    | SliderOpaque() => @("OPAQUE", 0, 0.0f, 2.0f, u->val1)
    | SliderSharp() => @("SHARP", 4, 0.0f, 1.0f, u->val2)
    | SliderGrain() => @("GRAIN", 18, 0.0f, 25.0f, u->val3)
    | SliderPigment() => @("PIGMENT", 44, 0.0f, 1.0f, u->val4)
    | SliderSmooth() => @("SMOOTH", 31, 0.0f, 10.0f, u->val5)
    | SliderPressure() => @("PRESSURE", 64, ~1.8f, 1.8f, u->val6)
    | SliderTwist() => @("TWIST", 56, 1.0f, 10.0f, u->val7)
end

implement slider_set_val(i, v) = let
    val u = ui_get()
in
    case+ i of
    | SliderSize() => u->val0 := v
    | SliderOpaque() => u->val1 := v
    | SliderSharp() => u->val2 := v
    | SliderGrain() => u->val3 := v
    | SliderPigment() => u->val4 := v
    | SliderSmooth() => u->val5 := v
    | SliderPressure() => u->val6 := v
    | SliderTwist() => u->val7 := v
end

implement slider_get_label(i) = let
    val @(lbl, _, _, _, _) = get_slider_info(i)
in
    lbl
end

implement slider_get_val(i) = let
    val @(_, _, _, _, v) = get_slider_info(i)
in
    v
end

implement slider_accepts(i, v) = let
    val @(_, _, lo, hi, _) = get_slider_info(i)
in
    g0float_gte(v, lo) && g0float_lte(v, hi)
end

implement slider_get_pct(i) = let
    val @(_, _, min_v, max_v, v) = get_slider_info(i)
    val raw_pct = f_div(f_sub(v, min_v), f_sub(max_v, min_v))
in
    f_clamp(raw_pct, 0.0f, 1.0f)
end

implement slider_update_from_pct(canvas_ptr, i, pct) = let
    val @(_, set_id, min_v, max_v, _) = get_slider_info(i)
    val clamped_pct = f_clamp(pct, 0.0f, 1.0f)
    val new_v = f_add(min_v, f_mul(clamped_pct, f_sub(max_v, min_v)))
    val () = slider_set_val(i, new_v)
    val () = cv_set_brush_setting(canvas_ptr, set_id, new_v)
in
    ()
end

// Fırçadan UI kaydırıcılarına ayar kopyalama
implement sync_sliders(canvas_ptr) = let
    val u = ui_get()
    val () = u->val0 := cv_get_brush_setting(canvas_ptr, 3)
    val () = u->val1 := cv_get_brush_setting(canvas_ptr, 0)
    val () = u->val2 := cv_get_brush_setting(canvas_ptr, 4)
    val () = u->val3 := cv_get_brush_setting(canvas_ptr, 18)
    val () = u->val4 := cv_get_brush_setting(canvas_ptr, 44)
    val () = u->val5 := cv_get_brush_setting(canvas_ptr, 31)
    val () = u->val6 := cv_get_brush_setting(canvas_ptr, 64)
    val () = u->val7 := cv_get_brush_setting(canvas_ptr, 56)
in
    ()
end

// UI kaydiricilarindan firçaya ayar gonderme. Degerler aralik icindedir: varsayilanlar araliktadir, oturumdan
// okunan aralik disi deger session.dats'ta slider_accepts ile reddedilir (burada sessiz kirpma yok).
fn push_sliders(canvas_ptr: int): void = let
    fn push_one(i: SliderId): void = let
        val @(_, set_id, _, _, v) = get_slider_info(i)
    in
        cv_set_brush_setting(canvas_ptr, set_id, v)
    end

    fun loop{i:nat | i <= 8} .<8-i>. (i: int(i)): void =
        if i < 8 then (push_one(slider_id_at(i)); loop(i + 1)) else ()
in
    loop(0)
end

// Etkin renk ornegi yoksa etkisiz (kullanici bir ornek secmemis: hata degil).
implement commit_swatch() = let
    val u = ui_get()
    val sel = u->active_swatch
in
    if sel.found then let
        val () = pal_set(sel.at, 0, u->cur_r)
        val () = pal_set(sel.at, 1, u->cur_g)
        val () = pal_set(sel.at, 2, u->cur_b)
    in
        ()
    end else
        ()
end

implement do_reset(canvas_ptr) = let
    val u = ui_get()
    val () = cv_apply_startup(canvas_ptr)
    val () = sync_sliders(canvas_ptr)
    val () = u->active_brush := sel_none()
    val () = u->cur_h := 1.0f
    val () = u->cur_s := 0.0f
    val () = u->cur_v := 0.729f
    val @(nr, ng, nb) = hsv_to_rgb(1.0f, 0.0f, 0.729f)
    val () = u->cur_r := nr
    val () = u->cur_g := ng
    val () = u->cur_b := nb
    val () = cv_set_brush_color(canvas_ptr, nr, ng, nb)
    val () = commit_swatch()
in
    ()
end

// Oturumdan gelen firca secimi katalogda yoksa gorunur ret: baslangic fircasi kullanilir ve secim kaldirilir.
fn apply_saved_brush(logio: !LOG_IO | canvas_ptr: int): void = let
    val u = ui_get()
    val g = u->active_group
    val sel = u->active_brush
in
    if not(sel.found) then
        cv_apply_startup(canvas_ptr)
    else if sel.at < brush_count(g) then
        cv_apply_catalog_brush(canvas_ptr, g, sel.at)
    else let
        val () = session_log(logio | "minepaint: event=session_restore status=rejected reason=brush_not_in_group fallback=startup_brush")
        val () = u->active_brush := sel_none()
    in
        cv_apply_startup(canvas_ptr)
    end
end

// Yuklenen durumu firçaya ve turetilmis HSV alanlarina uygular.
fn apply_restored_state(logio: !LOG_IO | canvas_ptr: int): void = let
    val u = ui_get()
    val () = apply_saved_brush(logio | canvas_ptr)
    val () = push_sliders(canvas_ptr)
    val @(h, s, v) = rgb_to_hsv(u->cur_r, u->cur_g, u->cur_b)
    val () = u->cur_h := h
    val () = u->cur_s := s
    val () = u->cur_v := v
in
    cv_set_brush_color(canvas_ptr, u->cur_r, u->cur_g, u->cur_b)
end

// --- Oturum Yonetimi Entegrasyonu ---
implement widgets_save_session(fsio, logio | ) = session_save(fsio, logio | )

// Oturum dosyasi yoksa ya da okunamadiysa varsayilanlar kalir (session_load nedeni zaten yazdi).
implement widgets_restore_session(fsio, logio | canvas_ptr) =
    if session_load(fsio, logio | ) then apply_restored_state(logio | canvas_ptr) else ()
