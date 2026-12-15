#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
#include "sys/narrow.hats"

staload "effect/need.sats"
staload "ui/state.sats"
staload "ui/slider_id.sats"
staload "brushes/brush_group.sats"
staload "brushes/catalog.sats"
staload "ui/palette.sats"
staload "ui/session.sats"
staload "draw_engine/color.sats"
staload "draw_engine/setting_id.sats"
staload "sys/screen_px.sats"
staload "canvas/canvas.sats"
staload "ui/sidebar_state.sats"
staload "ui/layout.sats"
staload "ui/ui.sats"
staload "sys/nzfloat.sats"
staload "ui/text_art.sats"

fn f_add(a: float, b: float):<> float = g0float_add_float(a, b)

fn f_sub(a: float, b: float):<> float = g0float_sub_float(a, b)

fn f_mul(a: float, b: float):<> float = g0float_mul_float(a, b)

fn f_min(a: float, b: float):<> float = if g0float_lt(a, b) then a else b

fn f_max(a: float, b: float):<> float = if g0float_gt(a, b) then a else b

fn f_clamp(x: float, lo: float, hi: float):<> float = f_max(lo, f_min(hi, x))

// --- Sidebar Sekme Etiketleri ---
implement tab_label(g) =
    case+ g of
    | GroupDieterle() => TaDieterle()
    | GroupClassic() => TaKlasik()
    | GroupDeevad() => TaDeevad()
    | GroupFavorites() => TaFavori()
    | GroupRamon() => TaRamon()
    | GroupExperimental() => TaDeneysel()
    | GroupTanda() => TaTanda()
    | GroupKaerhon() => TaKaerhon()

// --- Kaydirma Listesi Yerlesimi ---
// Sonuc min(s, m), m = en buyuk kaydirma (liste gorunen satirlardan uzunsa count - vis, sigiyorsa 0). Konum sigiyorsa
// (s + vis <= count) aynen kalir; sigmiyorsa count < s + vis oldugundan count o dalda sinirlidir ve count - vis
// tasmasizdir (katalog sayisi tipte sinirsiz dogal olsa da).
implement scroll_fit{c}{v}{s}(s, count, vis) =
    if s + vis <= count then
        s
    else if count <= vis then
        0
    else
        count - vis

implement scroll_step{c}{v}{s}(s, dy, count, vis) =
    if dy < 0 then (
        if s > 0 then
            scroll_fit(s - 1, count, vis)
        else
            scroll_fit(s, count, vis)
    ) else if dy > 0 then
        scroll_fit(s + 1, count, vis)
    else
        scroll_fit(s, count, vis)

// --- Fırça Ayar Kaydırıcıları Bilgisi ---
// Ayar kimligi tiplidir (SettingId); canvas'a tipli indeksle (setting_ix: derleme zamaninda < 65) gider.
// Aralik [lo, hi] literal tablosundandir (sys/nzfloat.sats FLit): lo < hi her kolda STATIK kisittir (tam degerler
// n1/d1 < n2/d2; bozuk aralik derlenmez), bu yuzden yuzde bolmesinin paydasi (hi - lo) tipte pozitiftir.
typedef SliderRange = [n1,n2:int][d1,d2:pos | n1 * d2 < n2 * d1] @(FLit(n1, d1), FLit(n2, d2))

fn get_slider_info(i: SliderId, u: &UiState):<> @(TextLabelAny, SettingId, SliderRange, float) =
    case+ i of
    | SliderSize() => @(TaBoyut(), SetRadiusLogarithmic(), @(FL_m2(), FL_6()), u.val0)
    | SliderOpaque() => @(TaOpaklik(), SetOpaque(), @(FL_0(), FL_2()), u.val1)
    | SliderSharp() => @(TaSertlik(), SetHardness(), @(FL_0(), FL_1()), u.val2)
    | SliderGrain() => @(TaDaginiklik(), SetOffsetByRandom(), @(FL_0(), FL_25()), u.val3)
    | SliderPigment() => @(TaPigment(), SetPaintMode(), @(FL_0(), FL_1()), u.val4)
    | SliderSmooth() => @(TaYumusatma(), SetSlowTracking(), @(FL_0(), FL_10()), u.val5)
    | SliderPressure() => @(TaBaski(), SetPressureGainLog(), @(FL_m1_8(), FL_1_8()), u.val6)
    | SliderTwist() => @(TaElips(), SetEllipticalDabRatio(), @(FL_1(), FL_10()), u.val7)

implement slider_set_val(i, v, u) = let

in
    case+ i of
    | SliderSize() => u.val0 := v
    | SliderOpaque() => u.val1 := v
    | SliderSharp() => u.val2 := v
    | SliderGrain() => u.val3 := v
    | SliderPigment() => u.val4 := v
    | SliderSmooth() => u.val5 := v
    | SliderPressure() => u.val6 := v
    | SliderTwist() => u.val7 := v
end

implement slider_get_label(i, u) = let
    val @(lbl, _, _, _) = get_slider_info(i, u)
in
    lbl
end

implement slider_get_val(i, u) = let
    val @(_, _, _, v) = get_slider_info(i, u)
in
    v
end

implement slider_accepts(i, v, u) = let
    val @(_, _, rng, _) = get_slider_info(i, u)
    val @(lo, hi) = rng
in
    g0float_gte(v, flit_val(lo)) && g0float_lte(v, flit_val(hi))
end

implement slider_get_pct(i, u) = let
    val @(_, _, rng, v) = get_slider_info(i, u)
    val @(lo, hi) = rng
    val raw_pct = nzf_div(f_sub(v, flit_val(lo)), posf_span(lo, hi))
in
    f_clamp(raw_pct, 0.0f, 1.0f)
end

implement slider_update_from_pct(canvas_ptr, i, pct, ca, u) = let
    val @(_, set_id, rng, _) = get_slider_info(i, u)
    val @(lo, hi) = rng
    val clamped_pct = f_clamp(pct, 0.0f, 1.0f)
    val new_v = f_add(flit_val(lo), f_mul(clamped_pct, f_sub(flit_val(hi), flit_val(lo))))
    val () = slider_set_val(i, new_v, u)
    val () = cv_set_brush_setting(canvas_ptr, setting_ix(set_id), new_v, ca)
in
    ()
end

// Fırçadan UI kaydırıcılarına ayar kopyalama
implement sync_sliders(canvas_ptr, ca, u) = let
    val () = u.val0 := cv_get_brush_setting(canvas_ptr, setting_ix(SetRadiusLogarithmic()), ca)
    val () = u.val1 := cv_get_brush_setting(canvas_ptr, setting_ix(SetOpaque()), ca)
    val () = u.val2 := cv_get_brush_setting(canvas_ptr, setting_ix(SetHardness()), ca)
    val () = u.val3 := cv_get_brush_setting(canvas_ptr, setting_ix(SetOffsetByRandom()), ca)
    val () = u.val4 := cv_get_brush_setting(canvas_ptr, setting_ix(SetPaintMode()), ca)
    val () = u.val5 := cv_get_brush_setting(canvas_ptr, setting_ix(SetSlowTracking()), ca)
    val () = u.val6 := cv_get_brush_setting(canvas_ptr, setting_ix(SetPressureGainLog()), ca)
    val () = u.val7 := cv_get_brush_setting(canvas_ptr, setting_ix(SetEllipticalDabRatio()), ca)
in
    ()
end

// Oturum satiri okundu (F4): kaydirici i'nin biti (ui.sats SliderLoads).
implement slider_mark_loaded(i, u) = u.sl_load := byte_or_bit(u.sl_load, slider_id_to_int(i))

// Oturumdan OKUNAN kaydirici degerlerini fircaya gonderir (F4: okunmayan kaydirici fircanin degerini korur; UI
// varsayilani fircayi ezmez). Degerler aralik icindedir: oturumdan okunan aralik disi deger session.dats'ta
// slider_accepts ile reddedilir (burada sessiz kirpma yok).
fn push_loaded_sliders{n,nb:int}(
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> void = let
    fn push_one(i: SliderId, ca: !CanvasArena(n, nb), u: &UiState):<!wrt> void = let
        val @(_, set_id, _, v) = get_slider_info(i, u)
    in
        if byte_has_bit(u.sl_load, slider_id_to_int(i)) then cv_set_brush_setting(canvas_ptr, setting_ix(set_id), v, ca)
    end

    fun loop{i:nat | i <= 8} .<8-i>. (i: int(i), ca: !CanvasArena(n, nb), u: &UiState):<!wrt> void =
        if i < 8 then (
            push_one(slider_id_at(i), ca, u);
            loop(i + 1, ca, u)
        ) else
            ()
in
    loop(0, ca, u)
end

implement brush_sel_apply(canvas_ptr, s, ca) = let
    val @{grp = g, found = f, at = k} = s
in
    if f then cv_apply_catalog_brush(canvas_ptr, g, k, ca) else ()
end

// Etkin renk ornegi yoksa etkisiz (kullanici bir ornek secmemis: hata degil).
implement commit_swatch(u) = let
    val sel = u.active_swatch
in
    if sel.found then let
        val () = pal_set(sel.at, 0, u.cur_r, u)
        val () = pal_set(sel.at, 1, u.cur_g, u)
        val () = pal_set(sel.at, 2, u.cur_b, u)
    in
        ()
    end else
        ()
end

// SIFIRLA: firca baslangic fircasina, secim kaldirilir, renk baslangic grisine (ton 0, doygunluk 0, deger 0.729).
// Palete DOKUNMAZ (F5): secili renk ornegi korunur ama secimi birakilir (gri rengin sonraki surukleme/hex ile
// ornege yazilmamasi icin; ornegin rengi ancak kullanici onu yeniden secip degistirirse degisir). Ton 0'dir (F9:
// rgb_to_hsv tonu [0, 1) araliginda verir; 1.0 kaydet/yukle sonrasi 0'a donup imleci sag uctan sola atlatirdi).
implement do_reset(canvas_ptr, ca, u) = let
    val () = cv_apply_startup(canvas_ptr, ca)
    val () = sync_sliders(canvas_ptr, ca, u)
    val () = u.brush_sel := brush_sel_none()
    val () = u.active_swatch := swatch_sel_none()
    val c = hsv_rgb(@{h = 0.0f, s = 0.0f, v = 0.729f})
    val () = u.cur_h := 0.0f
    val () = u.cur_s := 0.0f
    val () = u.cur_v := 0.729f
in
    set_current_rgb(canvas_ptr, c, ca, u)
end

implement set_current_rgb(canvas_ptr, c, ca, u) = let
    val () = u.cur_r := c.r
    val () = u.cur_g := c.g
    val () = u.cur_b := c.b
in
    cv_set_brush_color(canvas_ptr, c.r, c.g, c.b, ca)
end

// Oturumdan gelen firca secimi katalogda yoksa gorunur ret: baslangic fircasi kullanilir ve secim kaldirilir.
// Donus: ret oldu mu (RejectBrushNotInGroup; kaydi kabuk yazar).
// Kayitli firca kodu (u.saved_brush) oturumun grubunda (u.active_group) secime cevrilir; secim o grupla kurulur
// (BrushSel) ve firca yalniz secimin grubuyla uygulanir.
fn apply_saved_brush{n,nb:int}(
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> bool = let
    val g = u.active_group
    val sel = u.saved_brush
    val at = sel.at
    val () = u.saved_brush := sel_none()
in
    if not(sel.found) then
        (u.brush_sel := brush_sel_none(); cv_apply_startup(canvas_ptr, ca); false)
    else if at < brush_count(g) then let
        val () = u.brush_sel := brush_sel_at(g, at)
        val () = brush_sel_apply(canvas_ptr, u.brush_sel, ca)
    in
        false
    end else let
        val () = u.brush_sel := brush_sel_none()
        val () = cv_apply_startup(canvas_ptr, ca)
    in
        true
    end
end

// Yuklenen durumu firçaya ve turetilmis HSV alanlarina uygular: firca (katalog ya da baslangic), oturumda OKUNAN
// kaydiricilar (F4), sonra kaydiricilar fircadan okunur (okunmayanlar fircanin degerini gosterir).
fn apply_restored_state{n,nb:int}(
    canvas_ptr: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    u: &UiState
):<!wrt> bool = let
    val brush_rejected = apply_saved_brush(canvas_ptr, ca, u)
    val () = push_loaded_sliders(canvas_ptr, ca, u)
    val () = sync_sliders(canvas_ptr, ca, u)
    val c = rgb_hsv(@{r = u.cur_r, g = u.cur_g, b = u.cur_b})
    val () = u.cur_h := c.h
    val () = u.cur_s := c.s
    val () = u.cur_v := c.v
    val () = cv_set_brush_color(canvas_ptr, u.cur_r, u.cur_g, u.cur_b, ca)
in
    brush_rejected
end

// --- Oturum: duz yanitlar (G22) ---
// Cekirdek dosyaya ve gunluge dokunmaz: kabuk satirlari session_load_line'a (ui/session.dats) verir, bitisi burada
// bildirir. Kaydetme politikasi yukleme sonucunun TEK karar yeridir:
//   yol yok / dosya yok / tam okunan dosya (satir retleri dahil) -> SaveAllowed (diskte okunmamis veri yok)
//   okuma hatasi -> SaveSuppressedLoadFailed; 4096 satir tavaninda kesilme -> SaveSuppressedLoadTruncated
//   (cikista yazmak dosyanin okunamayan/okunmayan kismini yok ederdi).
// Loglanacak retlerin sirasi: yol yok | satir retleri (dosya sirasi), tavan (too_many_lines), geri yukleme
// (brush_not_in_group). Okuma hatasinda satir retleri loglanmaz ve okuma sirasinda uygulanmis satirlar
// ui_session_defaults ile geri alinir: varsayilanlar kalir (yukleme taze ui_state_new durumunda yapilir).
fn load_outcome(
    p: SavePolicy,
    no_path: bool,
    lines: bool,
    too_many: bool,
    brush: bool
):<> LoadOutcome =
    @{
        policy = p,
        no_path = no_path,
        line_rejects = lines,
        too_many = too_many,
        brush_not_in_group = brush
    }

// Okuma akisinin kapanisi sonucu degistirmez (effect/need.sats CloseFate): kapsamli eslesme, her kol ayni.
fn close_settled(c: CloseFate):<> void =
    case+ c of
    | CloseNone() => ()
    | CloseOk() => ()
    | CloseFailed() => ()

implement session_load_finish(r, canvas_ptr, ca, u) = let
    val rep = r.body
    val () = close_settled(rep.close)
in
    case+ rep.fin of
    | LoadNoPath() => load_outcome(SaveAllowed(), true, false, false, false)
    | LoadAbsent() => load_outcome(SaveAllowed(), false, false, false, false)
    | LoadFailed() =>
        (
            ui_session_defaults(u);
            load_outcome(SaveSuppressedLoadFailed(), false, false, false, false)
        )
    | LoadComplete() =>
        load_outcome(SaveAllowed(), false, true, false, apply_restored_state(canvas_ptr, ca, u))
    | LoadTruncated() => load_outcome(
            SaveSuppressedLoadTruncated(),
            false,
            true,
            true,
            apply_restored_state(canvas_ptr, ca, u)
        )
end

// Sonuc kabukta kaydedildi; cekirdek kaydetmeden sonra durum tutmaz. Kapsamli eslesme: yeni bir sonuc turu
// eklenirse burada karar verilmesi zorunlu olur. Dizin ve gecici dosya sonuclari effect/need.sats DirFate/TmpFate
// aciklamasindaki nedenle eylem gerektirmez (karar fopen/rename'dir; artik .tmp iyi dosyayi etkilemez).
fn save_fate_settled(f: SaveFate):<> void =
    case+ f of
    | SaveOk() => ()
    | SaveNoPath() => ()
    | SaveFormatOverflow() => ()
    | SaveOpenFailed() => ()
    | SaveWriteFailed() => ()
    | SaveSyncFailed() => ()
    | SaveRenameFailed() => ()

fn dir_fate_settled(d: DirFate):<> void =
    case+ d of
    | DirsReady() => ()
    | DirsNotCreated() => ()

fn tmp_fate_settled(t: TmpFate):<> void =
    case+ t of
    | TmpUntouched() => ()
    | TmpRemoved() => ()
    | TmpKept() => ()

implement session_save_done(r) = let
    val rep = r.body
    val () = save_fate_settled(rep.fate)
    val () = dir_fate_settled(rep.dirs)
in
    tmp_fate_settled(rep.tmp)
end
