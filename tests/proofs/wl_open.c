/* tests/proofs/wl_open.c: ekran karti geri bildiriminin istenmesi (win_wl/open_pure.dats wl_gpu_ask), patsopt'un URETTIGI C uzerinde. */
#include "proof.h"
#include "win_wl_open_pure_dats.c"
#define UNIT_REC(a) R_win_wl_open_pure__##a
typedef unsigned Buf; /* tampon yerleri bu birimde kullanilmaz */
typedef struct { void *atslab__iface, *atslab__life; int atslab__eraser, atslab__pressure; } Ent; /* yalniz obj_pure okur/yazar: burada model */
typedef R_win_wl_open_pure__name__ver Glob;
#include "wl_model.h"
typedef R_win_wl_open_pure__iface__id Obj;

/* obj_pure (wl.obj_new): bos numara ya da, tablo doluysa, yok. */
static int asked;
static unsigned got[2];
Obj wl_obj_new(atsrefarg0_type(atstkind_type(atstype_ptrk)) t, atstype_boxed f) {
  Obj o;
  MP_CHECK(t == (void *)objs && asked < 2 && f == TAG(asked == 0 ? K_dmabuf : K_feedback), "once linux-dmabuf, sonra geri bildirim");
  o.atslab__iface = f, o.atslab__id = got[asked] = nondet_bool() ? 40 + asked : 0;
  asked++;
  return o;
}
Obj wl_obj_null(atstype_boxed f) { Obj o; o.atslab__iface = f, o.atslab__id = 0; return o; }
atstkind_t0ype(atstype_bool) wl_obj_some(Obj o) { return o.atslab__id > 0; }
/* req_pure (wl.bind): en cok 72 bayt, sona eklenir. */
static int binds, feeds;
static unsigned bound_name, bound_ver, bound_id;
atstkind_t0ype(atstype_int) mp_wl_registry_bind(atsrefarg0_type(atstkind_type(atstype_ptrk)) b, atstkind_t0ype(atstype_int) m, Obj self, atstkind_t0ype(atstype_uint) name, atstkind_type(atstype_ptrk) iface, atstkind_t0ype(atstype_uint) ver, Obj id) {
  int z = nondet_int();
  MP_CHECK(b == (void *)outb && m == out_n && m + 72 <= OUT_CAP && self.atslab__id > 0, "bind on kosulu");
  MP_ASSUME_TYPE(24 <= z && z <= 72 && z % 4 == 0);
  binds++, bound_name = name, bound_ver = ver, bound_id = id.atslab__id;
  return out_n = m + z;
}

atstkind_t0ype(atstype_int) mp_zwp_linux_dmabuf_v1_get_default_feedback(atsrefarg0_type(atstkind_type(atstype_ptrk)) b, atstkind_t0ype(atstype_int) m, Obj self, Obj id) {
  MP_CHECK(b == (void *)outb && m == out_n && m + 12 <= OUT_CAP && self.atslab__id == got[0] && id.atslab__id == got[1] && got[1] > 0, "geri bildirim istegi: bagli nesneden, yeni numarayla, sona");
  feeds++;
  return out_n = m + 12;
}

void p_wl_gpu_ask(void) {
  Rec r;
  any_rec(&r);
  Rec o = r;
  int m = o.atslab__olen;
  Glob g = globs[9];
  _Bool ok = wl_gpu_ask(&r) != 0;
  int m2 = r.atslab__olen;
  MP_CHECK(m2 >= m && m2 <= m + 84 && m2 == out_n, "istekler sona eklenir, bosluk yok");
  if (g.atslab__ver < 4) MP_CHECK(!ok && m2 == m && asked == 0, "surum 4'ten eskiyse hicbir sey istenmez");
  if (binds) MP_CHECK(bound_ver == 4 && bound_name == g.atslab__name && bound_id == got[0] && r.atslab__ids.atslab__dmabuf.atslab__id == got[0], "surum 4 ile, bildirilen adla baglanir");
  MP_CHECK(ok ? binds == 1 && feeds == 1 && r.atslab__ids.atslab__feedback.atslab__id == got[1] : feeds == 0, "dogru donus = geri bildirim istendi ve nesnesi kaydedildi");
  MP_CHECK((r.atslab__gpu.atslab__done != 0) == (o.atslab__gpu.atslab__done != 0), "sonuc ancak olayla gelir");
  MP_END();
}
