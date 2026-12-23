/* tests/windows/gfx_dx_main.c: Direct3D 11 arka ucunun surucusu (wine64 ya da Windows). GERCEK src/gfx_dx + src/surf_dx_win32.
 *   gfx_dx.exe scene <dizin>   ortak sahne (gfx_scene.c); kareler dizine; kapanista aygitin basvuru sayisi 0
 *   gfx_dx.exe faults          hata enjeksiyonu: acilistaki HER kurucu sirayla basarisiz olur, sonra kosarken tile, boyut,
 *                              esleme ve sunma; cokme yok, neden loga bir kez, sizinti yok
 *   gfx_dx.exe bench           65536 dab ve arayuz karesinin suresi
 * D3D11CreateDevice ve D3DCompile bu dosyada tanimlidir (gercegini cagirir): aygitin yontem tablosu kopyalanip sayacli
 * sarmalayicilarla degistirilir. Son satir (stderr): `gfx_dx: total=N fail=0`. */
#include "gfx_scene.h"

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct Rig Rig;
Rig *rig_open(void *link, HWND h);
void rig_close(void *link, Rig *r);
void rig_attach(Rig *r, Gfx *g);
int rig_fit(void *conn, Rig *r, int w, int h, Gfx *g);
void rig_present(void *conn, Rig *r, Gfx *g);
void rig_flush(Gfx *g);
void *rig_dev(Gfx *g);
void *rig_chain(Gfx *g);
void log_error(const char *msg);

static int g_total, g_fail;
static void check(int ok, const char *what, int k) {
  g_total++;
  if (!ok) { g_fail++; fprintf(stderr, "FAIL #%d: %s\n", k, what); }
}

/* --- gunluk --- */
static int g_logs;
static char g_log[512];
void log_error(const char *msg) { g_logs++; snprintf(g_log, sizeof g_log, "%s", msg); }

/* --- sarmalayicilar ---
 * Nesneler daha yeni arayuzleri de uygular (ID3D11Device5, IDXGISwapChain4): tablo kuyruguyla kopyalanir, yoksa kitapligin
 * kendi cagrilari kopyanin disina duser. */
#define TAIL 64
#define TABLE(T, NAME) static union { T v; void *all[sizeof(T) / sizeof(void *) + TAIL]; } NAME
#define COPY(TO, FROM) memcpy(&(TO), (const void *)(FROM), sizeof(TO))
static ID3D11Device *g_dev;           /* surucunun fazladan basvurusu */
static ID3D11DeviceVtbl g_real;
TABLE(ID3D11DeviceVtbl, g_mine);
static ID3D11DeviceContextVtbl g_creal;
TABLE(ID3D11DeviceContextVtbl, g_cmine);
static IDXGISwapChain1Vtbl g_sreal;
TABLE(IDXGISwapChain1Vtbl, g_smine);
static int g_made, g_break = -1;      /* kacinci kurucu basarisiz olur */
static int g_no_device, g_no_dxgi, g_no_chain, g_no_compile = -1;
static HRESULT g_map_hr, g_present_hr, g_resize_hr, g_buffer_hr;

static int broken(void) { return g_made++ == g_break; }
#define HOOK(NAME, OUT, PARAMS, ARGS) \
  static HRESULT WINAPI h_##NAME PARAMS { \
    if (broken()) { *(OUT) = NULL; return E_OUTOFMEMORY; } \
    return g_real.NAME ARGS; \
  }
HOOK(CreateBuffer, o, (ID3D11Device *d, const D3D11_BUFFER_DESC *q, const D3D11_SUBRESOURCE_DATA *i, ID3D11Buffer **o), (d, q, i, o))
HOOK(CreateTexture2D, o, (ID3D11Device *d, const D3D11_TEXTURE2D_DESC *q, const D3D11_SUBRESOURCE_DATA *i, ID3D11Texture2D **o), (d, q, i, o))
HOOK(CreateShaderResourceView, o, (ID3D11Device *d, ID3D11Resource *t, const D3D11_SHADER_RESOURCE_VIEW_DESC *q, ID3D11ShaderResourceView **o), (d, t, q, o))
HOOK(CreateRenderTargetView, o, (ID3D11Device *d, ID3D11Resource *t, const D3D11_RENDER_TARGET_VIEW_DESC *q, ID3D11RenderTargetView **o), (d, t, q, o))
HOOK(CreateInputLayout, o, (ID3D11Device *d, const D3D11_INPUT_ELEMENT_DESC *e, UINT n, const void *c, SIZE_T z, ID3D11InputLayout **o), (d, e, n, c, z, o))
HOOK(CreateVertexShader, o, (ID3D11Device *d, const void *c, SIZE_T z, ID3D11ClassLinkage *l, ID3D11VertexShader **o), (d, c, z, l, o))
HOOK(CreatePixelShader, o, (ID3D11Device *d, const void *c, SIZE_T z, ID3D11ClassLinkage *l, ID3D11PixelShader **o), (d, c, z, l, o))
HOOK(CreateBlendState, o, (ID3D11Device *d, const D3D11_BLEND_DESC *q, ID3D11BlendState **o), (d, q, o))
HOOK(CreateRasterizerState, o, (ID3D11Device *d, const D3D11_RASTERIZER_DESC *q, ID3D11RasterizerState **o), (d, q, o))
HOOK(CreateSamplerState, o, (ID3D11Device *d, const D3D11_SAMPLER_DESC *q, ID3D11SamplerState **o), (d, q, o))

static HRESULT WINAPI h_QueryInterface(ID3D11Device *d, REFIID iid, void **o) {
  if (g_no_dxgi) { *o = NULL; return E_NOINTERFACE; }
  return g_real.QueryInterface(d, iid, o);
}
static IDXGIFactory2Vtbl g_freal;
TABLE(IDXGIFactory2Vtbl, g_fmine);
static HRESULT WINAPI h_CreateSwapChainForHwnd(IDXGIFactory2 *f, IUnknown *d, HWND w, const DXGI_SWAP_CHAIN_DESC1 *q,
                                               const DXGI_SWAP_CHAIN_FULLSCREEN_DESC *u, IDXGIOutput *r, IDXGISwapChain1 **o) {
  if (g_no_chain) { *o = NULL; return DXGI_ERROR_INVALID_CALL; }
  return g_freal.CreateSwapChainForHwnd(f, d, w, q, u, r, o);
}
/* Aygitin ureteci bagdastiricinin omru boyunca ayni nesnedir: zincir kurucusu orada sarilir. Yalniz zincir hatasi istenen
 * acilista: wine kendi uretecinin yontem tablosunu sinar (assert). */
static void hook_factory(ID3D11Device *d) {
  IDXGIDevice *x;
  IDXGIAdapter *a;
  IDXGIFactory2 *f;
  if (FAILED(ID3D11Device_QueryInterface(d, &IID_IDXGIDevice, (void **)&x))) return;
  if (SUCCEEDED(IDXGIDevice_GetAdapter(x, &a))) {
    if (SUCCEEDED(IDXGIAdapter_GetParent(a, &IID_IDXGIFactory2, (void **)&f))) {
      if (f->lpVtbl != &g_fmine.v) {
        g_freal = *f->lpVtbl;
        COPY(g_fmine, f->lpVtbl);
        g_fmine.v.CreateSwapChainForHwnd = h_CreateSwapChainForHwnd;
        f->lpVtbl = &g_fmine.v;
      }
      IDXGIFactory2_Release(f);
    }
    IDXGIAdapter_Release(a);
  }
  IDXGIDevice_Release(x);
}
static HRESULT WINAPI h_Map(ID3D11DeviceContext *c, ID3D11Resource *r, UINT s, D3D11_MAP m, UINT f, D3D11_MAPPED_SUBRESOURCE *o) {
  if (FAILED(g_map_hr)) return g_map_hr;
  return g_creal.Map(c, r, s, m, f, o);
}
static HRESULT WINAPI h_Present(IDXGISwapChain1 *s, UINT i, UINT f) { return g_present_hr != S_OK ? g_present_hr : g_sreal.Present(s, i, f); }
static HRESULT WINAPI h_ResizeBuffers(IDXGISwapChain1 *s, UINT n, UINT w, UINT h, DXGI_FORMAT f, UINT l) {
  return FAILED(g_resize_hr) ? g_resize_hr : g_sreal.ResizeBuffers(s, n, w, h, f, l);
}
static HRESULT WINAPI h_GetBuffer(IDXGISwapChain1 *s, UINT i, REFIID iid, void **o) {
  if (FAILED(g_buffer_hr)) { *o = NULL; return g_buffer_hr; }
  return g_sreal.GetBuffer(s, i, iid, o);
}

static FARPROC real_proc(const char *dll, const char *name) {
  HMODULE m = LoadLibraryA(dll);
  FARPROC p = m ? GetProcAddress(m, name) : NULL;
  if (!p) { fprintf(stderr, "%s!%s yok\n", dll, name); exit(2); }
  return p;
}

HRESULT WINAPI D3D11CreateDevice(IDXGIAdapter *a, D3D_DRIVER_TYPE t, HMODULE s, UINT flags, const D3D_FEATURE_LEVEL *l, UINT n, UINT v,
                                 ID3D11Device **d, D3D_FEATURE_LEVEL *got, ID3D11DeviceContext **c) {
  if (g_no_device) return DXGI_ERROR_UNSUPPORTED;
  PFN_D3D11_CREATE_DEVICE f = (PFN_D3D11_CREATE_DEVICE)(void (*)(void))real_proc("d3d11.dll", "D3D11CreateDevice");
  HRESULT r = f(a, t, s, flags, l, n, v, d, got, c);
  if (FAILED(r)) return r;
  g_dev = *d;
  if (g_no_chain) hook_factory(g_dev);
  g_real = *g_dev->lpVtbl;
  COPY(g_mine, g_dev->lpVtbl);
  g_mine.v.CreateBuffer = h_CreateBuffer;
  g_mine.v.CreateTexture2D = h_CreateTexture2D;
  g_mine.v.CreateShaderResourceView = h_CreateShaderResourceView;
  g_mine.v.CreateRenderTargetView = h_CreateRenderTargetView;
  g_mine.v.CreateInputLayout = h_CreateInputLayout;
  g_mine.v.CreateVertexShader = h_CreateVertexShader;
  g_mine.v.CreatePixelShader = h_CreatePixelShader;
  g_mine.v.CreateBlendState = h_CreateBlendState;
  g_mine.v.CreateRasterizerState = h_CreateRasterizerState;
  g_mine.v.CreateSamplerState = h_CreateSamplerState;
  g_mine.v.QueryInterface = h_QueryInterface;
  g_dev->lpVtbl = &g_mine.v;
  g_creal = *(*c)->lpVtbl;
  COPY(g_cmine, (*c)->lpVtbl);
  g_cmine.v.Map = h_Map;
  (*c)->lpVtbl = &g_cmine.v;
  ID3D11Device_AddRef(g_dev);
  g_made = 0;
  return r;
}

static int g_compiled;
HRESULT WINAPI D3DCompile(const void *src, SIZE_T n, const char *name, const D3D_SHADER_MACRO *defs, ID3DInclude *incl, const char *entry,
                          const char *target, UINT f1, UINT f2, ID3DBlob **code, ID3DBlob **errors) {
  if (g_compiled++ == g_no_compile) { *code = NULL; return E_FAIL; }
  pD3DCompile f = (pD3DCompile)(void (*)(void))real_proc("d3dcompiler_47.dll", "D3DCompile");
  return f(src, n, name, defs, incl, entry, target, f1, f2, code, errors);
}

static void hook_chain(Gfx *g) {
  IDXGISwapChain1 *s = rig_chain(g);
  g_sreal = *s->lpVtbl;
  COPY(g_smine, s->lpVtbl);
  g_smine.v.Present = h_Present;
  g_smine.v.ResizeBuffers = h_ResizeBuffers;
  g_smine.v.GetBuffer = h_GetBuffer;
  s->lpVtbl = &g_smine.v;
}

/* Surucunun basvurusu sonuncu olmalidir: kalan 0. */
static void no_leak(const char *what, int k) {
  if (!g_dev) return;
  ULONG left = ID3D11Device_Release(g_dev);
  g_dev = NULL;
  if (left) fprintf(stderr, "  %lu basvuru kaldi\n", left);
  check(left == 0, what, k);
}

/* --- pencere --- */
static HWND g_hwnd;
static Rig *g_rig;

static void window_open(void) {
  WNDCLASSW wc;
  memset(&wc, 0, sizeof wc);
  wc.lpfnWndProc = DefWindowProcW;
  wc.hInstance = GetModuleHandleW(NULL);
  wc.lpszClassName = L"minepaint_gfx";
  RegisterClassW(&wc);
  g_hwnd = CreateWindowExW(0, wc.lpszClassName, L"gfx", WS_POPUP | WS_VISIBLE, 0, 0, 600, 400, NULL, NULL, wc.hInstance, NULL);
  if (!g_hwnd) { fprintf(stderr, "pencere yok\n"); exit(2); }
}

static void pump(void) {
  MSG m;
  while (PeekMessageW(&m, NULL, 0, 0, PM_REMOVE)) DispatchMessageW(&m);
}

void sf_fit(Gfx *g, int w, int h) {
  SetWindowPos(g_hwnd, NULL, 0, 0, w, h, SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE);
  pump();
  int r = rig_fit(NULL, g_rig, w, h, g);
  if (r) { fprintf(stderr, "goruntu boyutu %dx%d: %d %s\n", w, h, r, g_log); exit(2); }
}

static int read_back(Gfx *g, int w, int h, unsigned char *out) {
  rig_flush(g);
  ID3D11Device *d = rig_dev(g);
  IDXGISwapChain1 *s = rig_chain(g);
  ID3D11DeviceContext *c;
  ID3D11Texture2D *back, *copy;
  D3D11_TEXTURE2D_DESC q;
  D3D11_MAPPED_SUBRESOURCE m;
  if (FAILED(IDXGISwapChain1_GetBuffer(s, 0, &IID_ID3D11Texture2D, (void **)&back))) return 0;
  ID3D11Texture2D_GetDesc(back, &q);
  int ok = q.Width == (UINT)w && q.Height == (UINT)h, alpha = 0;
  q.Usage = D3D11_USAGE_STAGING; q.BindFlags = 0; q.CPUAccessFlags = D3D11_CPU_ACCESS_READ; q.MiscFlags = 0;
  ok = ok && SUCCEEDED(ID3D11Device_CreateTexture2D(d, &q, NULL, &copy));
  if (ok) {
    ID3D11Device_GetImmediateContext(d, &c);
    ID3D11DeviceContext_CopyResource(c, (ID3D11Resource *)copy, (ID3D11Resource *)back);
    ok = SUCCEEDED(ID3D11DeviceContext_Map(c, (ID3D11Resource *)copy, 0, D3D11_MAP_READ, 0, &m));
    if (ok) {
      for (int y = 0; y < h; y++) {
        const unsigned char *p = (const unsigned char *)m.pData + (size_t)y * m.RowPitch;
        for (int x = 0; x < w; x++, p += 4) { memcpy(out, p, 3); out += 3; alpha += p[3] != 255; }
      }
      ID3D11DeviceContext_Unmap(c, (ID3D11Resource *)copy, 0);
      check(alpha == 0, "arka tamponun alfasi 1", alpha);
    }
    ID3D11DeviceContext_Release(c);
    ID3D11Texture2D_Release(copy);
  }
  ID3D11Texture2D_Release(back);
  return ok;
}

void sf_read(Gfx *g, int w, int h, unsigned char *out) { check(read_back(g, w, h, out), "arka tampon okunamadi", w); }
void sf_present(Gfx *g) { rig_present(NULL, g_rig, g); pump(); }

static Gfx *start(void) {
  g_logs = 0;
  g_log[0] = 0;
  g_compiled = 0;
  Gfx *g = gfx_new();
  g_rig = rig_open(NULL, g_hwnd);
  return g;
}
static void stop(Gfx *g) { gfx_free(g); if (g_rig) rig_close(NULL, g_rig); g_rig = NULL; }

/* --- hata enjeksiyonu --- */
static unsigned char g_px[640 * 480 * 3];

#define T 4 /* (0, 0) konumundaki tile (gfx_glue.dats tiles_from) */

static void draw_some(Gfx *g) {
  gs_dab(g, T, 0, 0, 0, 100, 100, 50, 1, 0, 0, 1, 0.9f, 1, 0);
  gs_canvas(g, T + 1, 0, 640, 480, 0, 0, 1, 0, 1, 0);
  gs_ui_begin(g, 640, 480, 1);
  gs_cmd(g, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0);
  gs_cmd(g, 1, 0, 300, 300, 400, 400, 0, 0, 1, 1);
  gs_dock(g, 600, 640, 480, 640);
}

static int drawn(Gfx *g, int w, int h) {
  draw_some(g);
  if (!read_back(g, w, h, g_px)) return 0;
  const unsigned char *a = g_px + (100 * w + 100) * 3, *b = g_px + (350 * w + 350) * 3;
  return a[0] > 250 && a[1] < 5 && b[2] == 255 && b[1] == 0;
}

/* Neden loga tam bir kez yazildi, yuzey yok, cizim durumu yine de zararsiz. */
static int logged_once(const char *event, const char *reason, const char *fallback) {
  char line[256];
  snprintf(line, sizeof line, "{\"level\":\"error\",\"event\":\"%s\",\"status\":\"failed\",\"reason\":\"%s\",\"fallback\":\"%s\"}", event, reason, fallback);
  int ok = g_logs == 1 && strncmp(g_log, line, strlen(line)) == 0 && strchr(g_log, '}')[1 + (g_log[strlen(line)] == '\n')] == 0;
  if (!ok) fprintf(stderr, "  beklenen %s, loglar %d: %s\n", line, g_logs, g_log);
  return ok;
}
#define ABORTED "app_create_aborted"
static void refused(const char *event, const char *reason, int k) {
  Gfx *g = start();
  check(g_rig == NULL, event, k);
  check(logged_once(event, reason, ABORTED), "neden loga bir kez yazilir", k);
  check(gfx_tile_create(T, 1, g) == 0, "aygitsiz tile kurulmaz", k);
  draw_some(g);
  stop(g);
  no_leak("basarisiz acilis sizdirmaz", k);
}

static void faults(void) {
  HWND keep = g_hwnd;
  /* bos durum: hicbir sey acilmadan her cizim cagrisi */
  Gfx *g = gfx_new();
  draw_some(g);
  gfx_free(g);
  g_hwnd = NULL; refused("dx_device", "no_window", 0);
  g_hwnd = keep;
  g_no_chain = 1; refused("dx_swap_chain", "create_failed", 1); g_no_chain = 0;
  g_no_device = 1; refused("dx_device", "create_failed", 2); g_no_device = 0;
  g_no_dxgi = 1; refused("dx_device", "no_dxgi_factory", 3); g_no_dxgi = 0;
  for (int k = 0; k < 3; k++) { g_no_compile = k; refused("dx_shader", "compile_failed", 10 + k); }
  g_no_compile = -1;
  g = start();
  int all = g_made;
  check(g_rig != NULL && g_logs == 0, "acilis", 0);
  rig_attach(g_rig, g);
  stop(g);
  no_leak("acilis ve kapanis", 0);
  g = start(); /* hic baglanmadan kapanan yuzey */
  stop(g);
  no_leak("baglanmamis yuzey", 0);
  int refusals = 0, objects = 0, pool = 0;
  for (int k = 0; k < all; k++) {
    g_break = k;
    g = start();
    g_break = -1;
    if (!g_rig) {
      refusals++;
      /* golgelendiriciler ve duzenleri, durum nesneleri ve halka, geri al atlaslari: ucunun de satiri bilinir */
      if (strstr(g_log, "dx_undo_pool")) { pool++; check(logged_once("dx_undo_pool", "out_of_video_memory", ABORTED), "atlas satiri", 100 + k); }
      else if (strstr(g_log, "dx_objects")) { objects++; check(logged_once("dx_objects", "create_failed", ABORTED), "nesne satiri", 100 + k); }
      else check(logged_once("dx_shader", "compile_failed", ABORTED), "golgelendirici satiri", 100 + k);
    }
    else { /* pencere boyundaki nesneler: ilk boyutlandirmada yeniden kurulur */
      check(g_logs == 0, "geri gelen eksik loglanmaz", 100 + k);
      rig_attach(g_rig, g);
      check(rig_fit(NULL, g_rig, 640, 480, g) == 0 && gfx_tile_create(T, 1, g) && drawn(g, 640, 480), "acilistaki eksik ilk karede tamamlanir", 100 + k);
    }
    stop(g);
    no_leak("kurucu basarisizken sizinti", 100 + k);
  }
  check(objects >= 8 && pool == 5, "her nesne grubu denendi", objects * 100 + pool);
  fprintf(stderr, "kurucu: %d, reddedilen acilis: %d (nesne %d, atlas %d)\n", all, refusals, objects, pool);
  /* kosarken */
  g = start();
  rig_attach(g_rig, g);
  hook_chain(g);
  for (int k = 0; k < 2; k++) { /* yedegin dokusu, okuma gorunumu */
    g_made = 0; g_break = k;
    check(rig_fit(NULL, g_rig, 640, 480, g) == 1 + (k > 0), "boyut: bellek yok, bir kez bildirilir", 200 + k);
    g_break = -1;
  }
  check(rig_fit(NULL, g_rig, 640, 480, g) == 0, "bellek gelince boyut tamam", 202);
  for (int k = 0; k < 3; k++) {
    g_made = 0; g_break = k;
    check(gfx_tile_create(T, 1, g) == 0, "tile kurucusu basarisiz: tile yok", 210 + k);
    g_break = -1;
  }
  check(gfx_tile_create(T, 1, g) == 1 && drawn(g, 640, 480), "sonraki istek calisir", 213);
  g_resize_hr = E_OUTOFMEMORY;
  check(rig_fit(NULL, g_rig, 700, 500, g) == 1 && rig_fit(NULL, g_rig, 700, 500, g) == 2, "ResizeBuffers yetmedi", 220);
  check(drawn(g, 640, 480), "eski goruntu calisir", 221);
  g_resize_hr = S_OK;
  g_buffer_hr = E_OUTOFMEMORY;
  check(rig_fit(NULL, g_rig, 700, 500, g) == 2, "GetBuffer yetmedi", 222);
  draw_some(g); /* goruntu yok: cizim etkisiz */
  rig_present(NULL, g_rig, g);
  g_buffer_hr = S_OK;
  check(rig_fit(NULL, g_rig, 700, 500, g) == 0, "goruntu geri gelir", 223);
  check(rig_fit(NULL, g_rig, 0, 0, g) == 0 && rig_fit(NULL, g_rig, -5, 480, g) == 0, "bos pencere: goruntu kalir", 224);
  check(rig_fit(NULL, g_rig, 20000, 480, g) == 1 && rig_fit(NULL, g_rig, 20000, 480, g) == 2, "tavandan buyuk pencere", 225);
  check(rig_fit(NULL, g_rig, 640, 480, g) == 0 && drawn(g, 640, 480), "normale donus", 226);
  g_present_hr = DXGI_STATUS_OCCLUDED;
  rig_present(NULL, g_rig, g);
  g_present_hr = S_OK;
  check(rig_fit(NULL, g_rig, 640, 480, g) == 0 && g_logs == 0, "gorunmeyen pencere hata degildir", 227);
  g_map_hr = E_OUTOFMEMORY;
  draw_some(g);
  g_map_hr = S_OK;
  check(rig_fit(NULL, g_rig, 640, 480, g) == 0 && g_logs == 0 && drawn(g, 640, 480), "esleme basarisiz: kare eksik, sonraki tam", 228);
  stop(g);
  no_leak("kosarken hatalardan sonra sizinti", 229);
  /* aygit gider: cizimde (Map) ya da sunmada */
  for (int k = 0; k < 6; k++) {
    static const HRESULT lost[] = {DXGI_ERROR_DEVICE_REMOVED, DXGI_ERROR_DEVICE_RESET, DXGI_ERROR_DEVICE_HUNG};
    g = start();
    rig_attach(g_rig, g);
    hook_chain(g);
    rig_fit(NULL, g_rig, 640, 480, g);
    gfx_tile_create(T, 1, g);
    if (k % 2) g_present_hr = lost[k / 2]; else g_map_hr = lost[k / 2];
    draw_some(g);
    rig_present(NULL, g_rig, g);
    for (int i = 0; i < 3; i++) {
      check(rig_fit(NULL, g_rig, 640 + 10 * i, 480, g) == 0, "aygit gitti: boyut istegi zararsiz", 300 + k);
      draw_some(g);
      check(gfx_tile_create(T + 1, 1, g) == 0, "aygit gitti: tile kurulmaz", 300 + k);
      rig_present(NULL, g_rig, g);
    }
    check(logged_once("dx_device", "device_lost", "drawing_stopped"), "aygitin gittigi bir kez loglanir", 300 + k);
    g_present_hr = g_map_hr = S_OK;
    stop(g);
    no_leak("aygit gittikten sonra sizinti", 300 + k);
  }
}

/* --- sure --- */
static double now(void) {
  LARGE_INTEGER t, f;
  QueryPerformanceCounter(&t);
  QueryPerformanceFrequency(&f);
  return (double)t.QuadPart / (double)f.QuadPart;
}

static void bench(void) {
  Gfx *g = start();
  rig_attach(g_rig, g);
  rig_fit(NULL, g_rig, 640, 480, g);
  gfx_tile_create(T, 1, g);
  for (int pass = 0; pass < 3; pass++) {
    double t = now();
    for (int i = 0; i < 65536; i++)
      gs_dab(g, T, 0, 0, 0, (float)(20 + i % 600), (float)(20 + i / 160), 3, 1, 0.5f, 0, 0.3f, 0.5f, 2, (float)(i % 180));
    double sent = now();
    drawn(g, 640, 480); /* bitene dek bekler */
    double end = now();
    fprintf(stderr, "65536 dab: cagri %.1f ms (%.2f us/dab), bitis %.1f ms\n", (sent - t) * 1e3, (sent - t) * 1e6 / 65536, (end - t) * 1e3);
  }
  double t = now();
  for (int f = 0; f < 100; f++) {
    gs_canvas(g, T + 1, 0, 640, 480, 0, 0, 1, 0, 1, 0);
    gs_ui_begin(g, 640, 480, 1);
    for (int i = 0; i < 2000; i++) gs_cmd(g, 1, 0, (float)(i % 60) * 10, (float)(i / 60) * 10, (float)(i % 60) * 10 + 8, (float)(i / 60) * 10 + 8, 1, 0, 0, 0.5f);
    rig_present(NULL, g_rig, g);
  }
  fprintf(stderr, "2000 dortgenli kare: %.2f ms\n", (now() - t) * 10);
  stop(g);
  no_leak("olcumden sonra", 0);
}

int main(int argc, char **argv) {
  const char *mode = argc > 1 ? argv[1] : "faults";
  window_open();
  if (!strcmp(mode, "scene") && argc > 2) {
    Gfx *g = start();
    if (!g_rig) { fprintf(stderr, "aygit acilamadi: %s\n", g_log); return 2; }
    rig_attach(g_rig, g);
    int n = scene_run(g, argv[2]);
    check(n > 0, "sahne", n);
    stop(g);
    no_leak("sahneden sonra sizinti", 0);
    check(g_logs == 0, g_log, g_logs);
    fprintf(stderr, "gfx_dx: frames=%d\n", n);
  } else if (!strcmp(mode, "bench"))
    bench();
  else
    faults();
  fprintf(stderr, "gfx_dx: total=%d fail=%d\n", g_total, g_fail);
  return g_fail != 0;
}
