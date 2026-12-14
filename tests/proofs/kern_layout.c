/* tests/proofs/kern_layout.c: src/ui/layout.dats isabet testleri (uretilen C; sys/nzfloat ayri birim). Girdi imlec
   konumu tamsayidir: LocalPx ([-131070, 131070]) x ScreenPos ([-65535, 65535]) tip degismezi. Cizilen kutu kayan
   dikdortgendir (tamsayi yerlesimden turetilmis). */
#include "proof.h"
#include "ui_layout_dats.c"

typedef __typeof__(ui_swatch_rect(0.0f, 0)) rect;
typedef __typeof__(ui_hit_swatch(0, 0)) bint;

static int local_px(void) {
  int i = nondet_int();
  MP_ASSUME_TYPE(i >= -131070 && i <= 131070); /* LocalPx */
  return i;
}
static int screen_pos(void) {
  int i = nondet_int();
  MP_ASSUME_TYPE(i >= -65535 && i <= 65535); /* ScreenPos */
  return i;
}
static int inside(int mx, int my, rect r) {
  float fx = (float)mx, fy = (float)my;
  return fx >= r.atslab__x && fx <= r.atslab__x + r.atslab__w && fy >= r.atslab__y && fy <= r.atslab__y + r.atslab__h;
}

/* hit_swatch <-> swatch_rect: her LocalPx x ScreenPos imlecte isabet (true, i) ise i. kutu imleci icerir ve daha kucuk
   indeksli kutu icermez; ret ise hicbir kutu icermez (cizilen kayan kutu = tiklanan tamsayi kutu). */
void p_hit_swatch(void) {
  int mx = local_px(), my = screen_pos();
  bint h = ui_hit_swatch(mx, my);
  int first = -1;
  for (int i = 0; i < 12; i++)
    if (first < 0 && inside(mx, my, ui_swatch_rect(0.0f, i))) first = i;
  MP_CHECK(h.atslab__0 ? (h.atslab__1 == first) : (first < 0 && h.atslab__1 == 0), "hit_swatch == ilk kapsayan kutu");
  MP_END();
}

/* track_frac_w (sw = DOCK_W = 250) / sv_value_at: LocalPx / ScreenPos imlecte [0, 1] (NaN yok). */
void p_track_sv(void) {
  int m = local_px(), v = screen_pos();
  float a = ui_track_frac_w(m, 250), b = ui_sv_value_at(v);
  MP_CHECK(a >= 0.0f && a <= 1.0f && b >= 0.0f && b <= 1.0f, "imlec -> [0, 1]");
  MP_END();
}

/* --- Izgara hucreleri (layout.dats grid_irect: TEK satir-oncelikli sarma kurali; karolar, sekmeler, renk ornekleri) ---
   Cizim dikdortgeni kokte (ox = 0) tamsayi kenarlidir; karsilastirmalar tamsayidadir. */
#define DOCK_W_C 250
#define LIST_TOP_C 620
typedef struct { int x, y, w, h; } icell;
static icell to_icell(rect r) {
  icell c;
  c.x = (int)r.atslab__x, c.y = (int)r.atslab__y, c.w = (int)r.atslab__w, c.h = (int)r.atslab__h;
  return c;
}
static int disjoint(icell a, icell b) {
  return a.x + a.w <= b.x || b.x + b.w <= a.x || a.y + a.h <= b.y || b.y + b.h <= a.y;
}
/* (a) dock icinde, top'un altinda; (b) i != j ortusmez; (c) i < j -> satir-oncelikli sira. */
static void grid_pair_props(icell a, icell b, int i, int j, int top) {
  MP_CHECK(a.x >= 0 && a.x + a.w <= DOCK_W_C && a.y >= top && a.w > 0 && a.h > 0, "hucre dock icinde, top altinda");
  MP_CHECK(b.x >= 0 && b.x + b.w <= DOCK_W_C && b.y >= top && b.w > 0 && b.h > 0, "hucre dock icinde, top altinda (j)");
  if (i != j) MP_CHECK(disjoint(a, b), "farkli hucreler ortusmez");
  if (i < j) MP_CHECK(a.y < b.y || (a.y == b.y && a.x < b.x), "satir-oncelikli sira");
}

/* Karolar: her sh (ScreenExtent) icin, her i, j < list_slots(sh). */
void p_grid_tile(void) {
  int sh = nondet_int();
  MP_ASSUME_TYPE(sh >= 0 && sh <= 65535); /* ScreenExtent */
  int n = ui_list_slots(sh);
  int i = nondet_int(), j = nondet_int();
  __CPROVER_assume(i >= 0 && i < n && j >= 0 && j < n);
  grid_pair_props(to_icell(ui_brush_tile_rect(0.0f, i)), to_icell(ui_brush_tile_rect(0.0f, j)), i, j, LIST_TOP_C);
  MP_END();
}

/* (d) Karo satiri 4'ten az hucreliyse son satirdir: i. hucrenin satir basi base = i - sutun; base + 3 >= n ise
   (satir dolu degil) son hucre n - 1 ayni satirdadir (y esit), yani sonraki satir yok. */
void p_grid_tile_rows(void) {
  int sh = nondet_int();
  MP_ASSUME_TYPE(sh >= 0 && sh <= 65535);
  int n = ui_list_slots(sh);
  int i = nondet_int();
  __CPROVER_assume(i >= 0 && i < n);
  icell a = to_icell(ui_brush_tile_rect(0.0f, i)), last = to_icell(ui_brush_tile_rect(0.0f, n - 1));
  int col = (a.x - 16) / 54;
  MP_CHECK(col >= 0 && col < 4 && (a.x - 16) % 54 == 0, "sutun 0..3, adim 54");
  int base = i - col;
  MP_CHECK(base >= 0, "satir basi hucre var");
  MP_CHECK(to_icell(ui_brush_tile_rect(0.0f, base)).y == a.y, "satir basi ayni satirda");
  if (base + 3 >= n) MP_CHECK(last.y == a.y, "dolu olmayan satir son satirdir");
  else MP_CHECK(to_icell(ui_brush_tile_rect(0.0f, base + 3)).y == a.y, "dolu satirin 4. hucresi ayni satirda");
  MP_END();
}

/* (e) hit/cizim: hucre i'nin merkezinde hit_brush_row_w (kaydirma 0, n = 3609) tam i'yi verir. */
void p_grid_tile_hit(void) {
  int sh = nondet_int();
  MP_ASSUME_TYPE(sh >= 0 && sh <= 65535);
  int n = ui_list_slots(sh);
  int i = nondet_int();
  __CPROVER_assume(i >= 0 && i < n);
  icell a = to_icell(ui_brush_tile_rect(0.0f, i));
  bint h = ui_hit_brush_row_w(a.x + a.w / 2, a.y + a.h / 2, sh, 0, 3609);
  MP_CHECK(h.atslab__0 && h.atslab__1 == i, "hit_brush_row_w(merkez(i)) == i");
  MP_END();
}

/* Sekmeler: t < 8 icin (sekme sayisi sabit; tum ciftler). Hit/cizim: k.hit_tab ayri degil, hit_tab_w merkezi. */
void p_grid_tab(void) {
  int i = nondet_int(), j = nondet_int();
  __CPROVER_assume(i >= 0 && i < 8 && j >= 0 && j < 8);
  grid_pair_props(to_icell(ui_tab_rect(0.0f, i)), to_icell(ui_tab_rect(0.0f, j)), i, j, 0);
  icell a = to_icell(ui_tab_rect(0.0f, i));
  MP_CHECK((a.x - 16) % 55 == 0 && (a.x - 16) / 55 == i % 4 && a.y == 568 + (i / 4) * 26, "sekme t: sutun t % 4, satir t / 4");
  MP_END();
}

/* Renk ornekleri: 12 hucre, 6 sutun. */
void p_grid_swatch(void) {
  int i = nondet_int(), j = nondet_int();
  __CPROVER_assume(i >= 0 && i < 12 && j >= 0 && j < 12);
  grid_pair_props(to_icell(ui_swatch_rect(0.0f, i)), to_icell(ui_swatch_rect(0.0f, j)), i, j, 0);
  icell a = to_icell(ui_swatch_rect(0.0f, i));
  MP_CHECK((a.x - 75) % 27 == 0 && (a.x - 75) / 27 == i % 6 && a.y == 55 + (i / 6) * 25, "renk ornegi i: sutun i % 6, satir i / 6");
  MP_END();
}

/* --- Ayarlar penceresi izgaralari (layout.dats set_nav_irect / set_side_irect: grid_irect, pencere koklu) ---
   Kurucu etiketleri bildirim sirasidir (layout.sats): SetPart SpNav0 2, SpNav1 3, SpDockL 5, SpDockR 6; SetHit
   SetHitPanel 1, SetHitNav0 3, SetHitNav1 4, SetHitDockL 5, SetHitDockR 6. */
#define SP_NAV0 2
#define SP_DOCKL 5
#define SH_PANEL 1
#define SH_NAV0 3
#define SH_DOCKL 5
static int set_inside(icell a, int ox, int oy) {
  return a.x >= ox && a.y >= oy && a.x + a.w <= ox + 560 && a.y + a.h <= oy + 300 && a.w > 0 && a.h > 0;
}

/* Her pencere boyutu (ScreenExtent; panelden kucukse kok 0), her sayfa ve her i, j < 2: kategori hucresi i
   (x 16, y 56 + 28 i, 140 x 24) ve dock konumu hucresi i (x 366 + 90 i, y 64, 80 x 24) panel icinde, i != j ortusmez,
   listeler birbiriyle ortusmez, i < j satir-oncelikli sira; hucre merkezinde settings_hit hucrenin kodunu verir
   (kategori her iki sayfada, dock konumu yalniz sayfa 0'da; sayfa 1'de panel). */
void p_grid_set(void) {
  int ww = nondet_int(), wh = nondet_int(), page = nondet_int(), i = nondet_int(), j = nondet_int();
  MP_ASSUME_TYPE(ww >= 0 && ww <= 65535 && wh >= 0 && wh <= 65535); /* ScreenExtent */
  MP_ASSUME_TYPE(page >= 0 && page <= 1);                            /* SetPage */
  __CPROVER_assume(i >= 0 && i < 2 && j >= 0 && j < 2);
  int ox = ui_settings_origin(ww, 560), oy = ui_settings_origin(wh, 300);
  icell n = to_icell(ui_set_rect(TAG(SP_NAV0 + i), (float)ox, (float)oy));
  icell m = to_icell(ui_set_rect(TAG(SP_NAV0 + j), (float)ox, (float)oy));
  icell s = to_icell(ui_set_rect(TAG(SP_DOCKL + i), (float)ox, (float)oy));
  icell t = to_icell(ui_set_rect(TAG(SP_DOCKL + j), (float)ox, (float)oy));
  MP_CHECK(n.x == ox + 16 && n.y == oy + 56 + 28 * i && n.w == 140 && n.h == 24, "kategori i: 1 sutun, adim 28");
  MP_CHECK(s.x == ox + 366 + 90 * i && s.y == oy + 64 && s.w == 80 && s.h == 24, "dock konumu i: 2 sutun, adim 90");
  MP_CHECK(set_inside(n, ox, oy) && set_inside(s, ox, oy), "hucreler panel icinde");
  MP_CHECK(disjoint(n, s), "kategori ve dock konumu ortusmez");
  if (i != j) MP_CHECK(disjoint(n, m) && disjoint(s, t), "farkli hucreler ortusmez");
  if (i < j) MP_CHECK(n.y < m.y && s.y == t.y && s.x < t.x, "satir-oncelikli sira");
  MP_CHECK(ui_settings_hit(n.x + n.w / 2, n.y + n.h / 2, ww, wh, page) == TAG(SH_NAV0 + i),
           "settings_hit(kategori merkezi i) == SetHitNav_i");
  MP_CHECK(ui_settings_hit(s.x + s.w / 2, s.y + s.h / 2, ww, wh, page) == (page == 0 ? TAG(SH_DOCKL + i) : TAG(SH_PANEL)),
           "settings_hit(dock konumu merkezi i) == SetHitDock_i (sayfa 0) / SetHitPanel (sayfa 1)");
  MP_END();
}
