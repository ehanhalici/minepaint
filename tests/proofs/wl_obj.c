/* tests/proofs/wl_obj.c: Wayland nesne tablosu (win_wl/obj_pure.dats), patsopt'un URETTIGI C uzerinde. Tablo icerigi KEYFIDIR
   (her numaranin her yasam durumu). Kanitlanan: canli ya da yok edilisi onaylanmamis bir numara yeniden verilmez. */
#include "proof.h"
#include "win_wl_obj_pure_dats.c"

#define CAP 64
#define ALL 96
#define IFACES 26
enum { FREE, LIVE, ZOMBIE }; /* obj_pure.sats ObjLife kurucu sirasi */
typedef R_win_wl_obj_pure__iface__pressure Ent;
typedef R_win_wl_obj_pure__iface__id Obj;

void *nondet_ptr(void);
static int life(const Ent *e) { return (int)(size_t)e->atslab__life; }

static void any_table(Ent *t) {
  for (int i = 0; i < ALL; i++) {
    int l = nondet_int(), f = nondet_int();
    MP_ASSUME_TYPE(l >= 0 && l <= 2 && f >= 0 && f < IFACES);
    t[i].atslab__life = TAG(l);
    t[i].atslab__iface = TAG(f);
  }
}

/* Numara -> yer: birebir; istemci [0, 64), sunucu 0xff000000 + [0, 32). */
void p_wl_obj_ix(void) {
  unsigned a = nondet_uint(), b = nondet_uint();
  int i = wl_obj_ix(a), j = wl_obj_ix(b);
  int want = a < 64u ? (int)a : a >= 0xff000000u && a < 0xff000020u ? (int)(a - 0xff000000u) + 64 : -1;
  MP_CHECK(i == want, "obj_ix tanimi");
  MP_CHECK(!(i >= 0 && i == j) || a == b, "obj_ix birebir");
  MP_END();
}

void p_wl_obj_new(void) {
  Ent t[ALL], old[ALL];
  any_table(t);
  int k = nondet_int(), f = nondet_int();
  MP_ASSUME_TYPE(k >= 0 && k < ALL && f >= 0 && f < IFACES);
  for (int i = 0; i < ALL; i++) old[i] = t[i];
  Obj o = wl_obj_new(t, TAG(f));
  unsigned id = o.atslab__id;
  int free_below = 0, any = 0;
  for (int i = 1; i < CAP; i++) {
    if (life(&old[i]) == FREE) any++;
    if (life(&old[i]) == FREE && (unsigned)i < id) free_below = 1;
  }
  MP_CHECK((id == 0) == (any == 0), "NULL <-> bos istemci numarasi yok");
  MP_CHECK(id < CAP && !free_below, "en kucuk bos numara (protokol aralik istemez)");
  if (id > 0) {
    MP_CHECK(life(&old[id]) == FREE, "verilen numara canli ya da onay bekler DEGILDI");
    MP_CHECK(life(&t[id]) == LIVE && t[id].atslab__iface == TAG(f) && !t[id].atslab__eraser && !t[id].atslab__pressure, "yeni kayit canli ve kendi arayuzunde");
  }
  if ((unsigned)k != id || id == 0) MP_CHECK(life(&t[k]) == life(&old[k]) && t[k].atslab__iface == old[k].atslab__iface, "baska kayit degismez");
  MP_END();
}

/* obj_room dogruysa ardisik iki obj_new de basarilidir (present_pure.dats put_pool: alinip duyurulmayan numara olmaz). */
void p_wl_obj_room(void) {
  Ent t[ALL];
  any_table(t);
  int any = 0;
  for (int i = 1; i < CAP; i++) any += life(&t[i]) == FREE;
  MP_CHECK((wl_obj_room(t) != 0) == (any >= 2), "obj_room <-> en az iki bos numara");
  MP_END();
}

/* Yok etme ve delete_id: Live -> Zombie -> Free; delete_id canli numarayi bosaltamaz. */
void p_wl_obj_life(void) {
  Ent t[ALL], old[ALL];
  any_table(t);
  unsigned w = nondet_uint();
  int k = nondet_int(), f = nondet_int(), op = nondet_int();
  MP_ASSUME_TYPE(k >= 0 && k < ALL && f >= 0 && f < IFACES);
  for (int i = 0; i < ALL; i++) old[i] = t[i];
  int i = wl_obj_ix(w), before = i >= 0 ? life(&old[i]) : -1, after;
  if (op == 0) {
    MP_ASSUME_TYPE(w > 0);
    Obj o;
    o.atslab__iface = TAG(f), o.atslab__id = w;
    wl_obj_retire(t, o);
    after = ZOMBIE;
  } else if (op == 1) {
    wl_obj_deleted(t, w);
    after = before == ZOMBIE ? FREE : before;
  } else {
    wl_obj_server_new(t, w, TAG(f));
    after = i >= CAP ? LIVE : before;
  }
  if (i >= 0) MP_CHECK(life(&t[i]) == after, "gecis: retire -> onay bekler, delete_id yalniz onay bekleyeni bosaltir, sunucu nesnesi canli");
  if (k != i) MP_CHECK(life(&t[k]) == life(&old[k]) && t[k].atslab__iface == old[k].atslab__iface, "baska kayit degismez");
  MP_END();
}
