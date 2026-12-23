// src/surf_gl_wl/gpu_line_pure.sats
// SAF: ekran karti yuzeyinin sayilari ve log metinleri.
staload "sys/screen_px.sats"
staload "win_wl/wire_pure.sats"
staload "win_wl/gpu_pure.sats"
staload "win_wl/wl_pure.sats"

// dev_t'nin (ust ve alt sozcuk) aygit numaralari: Linux kodlamasi (glibc gnu_dev_major / gnu_dev_minor ile ayni deger).
fun dev_major(hi: Word, lo: Word):<> Word = "ext#wl_dev_major"
fun dev_minor(hi: Word, lo: Word):<> Word = "ext#wl_dev_minor"
fun word_double(w: Word):<> double = "ext#wl_word_double"
// 64 bitlik duzen degeri <-> iki sozcuk (birbirinin tersi: wl.mod_words ispati).
typedef Mod = [n:nat] ulint(n)
fun mod_join(hi: Word, lo: Word):<> ulint = "ext#wl_mod_join"
// Bilesimciye bildirilen duzen: listeden secildiyse karenin duzeni, degilse DRM_FORMAT_MOD_INVALID (duzeni surucu bilir).
fun mod_said(count: natLte(MOD_N), m: Mod):<> @{hi = Word, lo = Word} = "ext#wl_mod_said"
fun mod_high(m: Mod):<> Word = "ext#wl_mod_high"
fun mod_low(m: Mod):<> Word = "ext#wl_mod_low"
// Satir, aygitin tek duzlemle ayirabildigi acik bir duzen mi (planes: gbm_device_get_format_modifier_plane_count).
fun mod_fits(e: ModEnt, planes: int):<> bool = "ext#wl_mod_fits"
fun mod_vague(e: ModEnt):<> bool = "ext#wl_mod_vague"

// Yuzeyin duzeni nereden gelir: iki tarafin da bildigi duzenler listesi, listesi yoksa surucu, o da olmazsa yuzey yok.
datatype Layout =
    | LayoutListed
    | LayoutDriver
    | LayoutNone
fun layout_of(count: natLte(MOD_N), rest: Layout):<> Layout = "ext#wl_layout_of"
// EGLBoolean ve gbm donusleri.
fun egl_ok{r:nat}(r: uint(r)):<> bool(r > 0) = "ext#wl_egl_ok"
fun gbm_yes{r:int}(r: int(r)):<> bool(r != 0) = "ext#wl_gbm_yes"

// Yuzeyin pencere boyuna getirilmesinin sonucu.
datatype FitFate =
    | FitSame
    | FitNew
    | FitShort          // yeni boyda yuzey yok: eskisi kaldi
// Kareyi sunmanin sonucu.
datatype FrameFate =
    | FrameShown
    | FrameHeld         // butun tamponlar bilesimcide: kare atlandi
    | FrameLost         // kare disa verilemedi ya da gonderilemedi
// Ariza yeni mi (bir oncekinde yoktu): log satiri yalniz o zaman yazilir. FrameHeld arizayi ne baslatir ne bitirir (frame_after).
fun fit_news(was: FitFate, now: FitFate):<> bool = "ext#wl_fit_news"
fun frame_news(was: FrameFate, now: FrameFate):<> bool = "ext#wl_frame_news"
fun frame_after(was: FrameFate, now: FrameFate):<> FrameFate = "ext#wl_frame_after"
fun size_eq(a: Size, b: Size):<> bool = "ext#wl_size_eq"
fun size_word(n: ScreenExtent):<> Word = "ext#wl_size_word"
fun dmg_all(s: Size):<> Dmg = "ext#wl_dmg_all"
fun dmg_none():<> Dmg = "ext#wl_dmg_none"
// EGL'in yazdigi bicim sayisi, dizinin boyuyla sinirli.
fun count_in{n:nat}(k: Int, n: int(n)):<> natLte(n) = "ext#wl_count_in"
// eglGetConfigAttrib basarili ve deger aranan bicim.
fun is_visual(got: uint, v: int, want: int):<> bool = "ext#wl_is_visual"
fun one_plane(planes: int):<> bool = "ext#wl_one_plane"

// Acilisi durduran neden; GpuResize ve GpuFrame yalniz uyaridir (eski goruntu kalir).
datatype GpuFault =
    | GpuNoDmabuf       // bilesimcide linux-dmabuf 4 yok
    | GpuNoFeedback     // geri bildirim gelmedi ya da ana aygit bildirilmedi
    | GpuNoDevice       // aygit dosyasi bulunamadi ya da acilamadi
    | GpuNoEgl          // surucu EGL ekranini acamadi
    | GpuNoConfig       // XRGB8888 pencere bicimi ya da GL baglami yok
    | GpuNoSurface      // bilesimcinin kabul ettigi hicbir duzende yuzey yok
    | GpuResize         // yeni boyda yuzey yok
    | GpuFrame          // kare disa verilemedi
fun gpu_line(f: GpuFault):<> string = "ext#wl_gpu_line"
