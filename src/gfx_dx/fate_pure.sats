// src/gfx_dx/fate_pure.sats
// SAF: Direct3D donuslerinin siniflari, aygitin durumu, goruntu boyutunun karari ve log metinleri.

// HRESULT'un sinifi. Bir kez, cagrinin hemen ardindan siniflanir; sayilarin C basligiyla ayni oldugunu baglama kapisi
// denetler (gfx_dx/d3d.sats HR_*).
#define HR_NOMEM ~2147024882       // E_OUTOFMEMORY
#define HR_REMOVED ~2005270523     // DXGI_ERROR_DEVICE_REMOVED
#define HR_HUNG ~2005270522        // DXGI_ERROR_DEVICE_HUNG
#define HR_RESET ~2005270521       // DXGI_ERROR_DEVICE_RESET
#define HR_DRIVER ~2005270496      // DXGI_ERROR_DRIVER_INTERNAL_ERROR
#define HR_OCCLUDED 142213121      // DXGI_STATUS_OCCLUDED
datatype HrKind =
    | HrOk
    | HrOccluded    // pencere gorunmuyor: kare atlandi, hata degil
    | HrNoMemory
    | HrLost        // aygit gitti: butun dokular kayip, geri gelmez
    | HrFailed
fun hr_kind(r: int):<> HrKind
fun hr_ok{r:int}(r: int(r)):<> bool(r >= 0)

// Aygitin durumu: lost: aygit gitti (cizim yapilmaz, tile kurulamaz); told: loga yazildi; short: pencere boyunda goruntu yok
// ve cagirana bildirildi (gfx/gfx.sats SurfaceFate).
typedef Health = @{lost = bool, told = bool, short = bool}
fun health_new():<> Health
fun health_after(h: Health, r: int):<> Health
fun health_lost(h: Health):<> bool
// Aygitin gittigi henuz loglanmadi.
fun health_news(h: Health):<> bool
fun health_told(h: Health):<> Health
fun health_short(h: Health, short: bool):<> Health

// Goruntu boyutu. Doku kenarinin en buyugu (D3D_FEATURE_LEVEL_11_0); kucuk ozellik duzeyinde sinir 8192'dir ve asilinca
// kurucu basarisiz olur.
#define SIDE_MAX 16384
typedef Side = [n:pos | n <= SIDE_MAX] int(n)
datatype FitAct =
    | FitKeep     // boyut ayni, pencere kucultulmus (0) ya da aygit gitmis: goruntu kalir
    | FitMake
    | FitTooBig
typedef FitPlan = @{act = FitAct, w = Side, h = Side}
// ow, oh: eldeki goruntunun boyu; seen: arka tampona cizilebiliyor (degilse ayni boyda da yeniden kurulur).
fun fit_plan(ow: int, oh: int, w: int, h: int, seen: bool, health: Health):<> FitPlan

// Acilisi durduran neden; DxLost kosarken bir kez yazilir.
datatype DxFault =
    | DxNoWindow     // pencere tutamaci yok
    | DxNoDevice     // Direct3D 11 aygiti (donanim, ozellik duzeyi 10.0+) acilamadi
    | DxNoFactory    // aygitin DXGI uretecine ulasilamadi
    | DxNoChain      // takas zinciri kurulamadi
    | DxNoShader     // golgelendirici derlenemedi
    | DxNoObject     // durum nesneleri ya da kose halkasi kurulamadi
    | DxNoPool       // geri al atlaslari icin ekran karti bellegi yok
    | DxLost
fun dx_line(f: DxFault):<> string
