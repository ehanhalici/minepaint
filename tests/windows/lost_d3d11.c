/* tests/windows/lost_d3d11.c: vekil d3d11.dll (yalniz sinama; e2e.py aygit_kaybi). Gercek d3d11'i acar; calisma dizininde
 * aygit_gitti adli dosya belirince Map "aygit kaldirildi" doner: surucunun sifirlanmasi, butun programda, wine'da. */
#include <windows.h>
#include <d3d11.h>
#include <string.h>

/* Nesne daha yeni arayuzleri de uygular: tablo kuyruguyla kopyalanir (gfx_dx_main.c ile ayni). */
enum { TAIL = 64 };
static union { ID3D11DeviceContextVtbl v; void *all[sizeof(ID3D11DeviceContextVtbl) / sizeof(void *) + TAIL]; } g_mine;
static ID3D11DeviceContextVtbl g_real;

static HRESULT WINAPI lost_map(ID3D11DeviceContext *c, ID3D11Resource *r, UINT s, D3D11_MAP m, UINT f, D3D11_MAPPED_SUBRESOURCE *o) {
  if (GetFileAttributesA("aygit_gitti") != INVALID_FILE_ATTRIBUTES) return DXGI_ERROR_DEVICE_REMOVED;
  return g_real.Map(c, r, s, m, f, o);
}

/* dllexport yok: basligin bildirimiyle ayni kalir; lld, hicbir sey isaretlenmemisse butun dis adlari disa verir. */
HRESULT WINAPI D3D11CreateDevice(IDXGIAdapter *a, D3D_DRIVER_TYPE t, HMODULE w, UINT flags, const D3D_FEATURE_LEVEL *l, UINT n, UINT v,
                                 ID3D11Device **d, D3D_FEATURE_LEVEL *got, ID3D11DeviceContext **c) {
  HMODULE m = LoadLibraryA("C:\\windows\\system32\\d3d11.dll");
  PFN_D3D11_CREATE_DEVICE f = m ? (PFN_D3D11_CREATE_DEVICE)(void (*)(void))GetProcAddress(m, "D3D11CreateDevice") : NULL;
  if (!f || f == D3D11CreateDevice) return E_FAIL;
  HRESULT r = f(a, t, w, flags, l, n, v, d, got, c);
  if (FAILED(r)) return r;
  g_real = *(*c)->lpVtbl;
  memcpy(&g_mine, (const void *)(*c)->lpVtbl, sizeof g_mine);
  g_mine.v.Map = lost_map;
  (*c)->lpVtbl = &g_mine.v;
  return r;
}
