/* tests/proofs/gdi.c: Win32 + CPU yuzeyinin gonderimi (src/surf_cpu_win32/{gdi_send,gdi_pure}.dats), patsopt'un URETTIGI C uzerinde.
   GUVENILEN TABAN: uc GDI islevi, C sembol duzeyinde BELGELENMIS sozlesmesiyle modellenir (on kosul IDDIA, donus belirlenimsiz).
   SetDIBitsToDevice'in belirsiz noktasi modelde IKI YONLUDUR: ySrc ve StartScan'in ustten mi alttan mi sayildigi ayri ayri
   belirlenimsizdir; ispat dort yorumun hepsinde ayni pikselin gittigini soyler.
   Pikselin DEGERI degil YERI izlenir; bu yuzden gdi.rows ve gdi.fate boyu sinirlamaz (tipin izin verdigi 1..8192 x 1..8192).
   Okunan satirlarin dizinin icinde kaldigi TIPTEDIR (gdi.sats: array_v uzunlugu, MUL kaniti); gdi.bounds onu kucuk boylarda
   bellek modeliyle de sinar. */
#include "proof.h"

/* wingdi.h'in kullanilan kismi (LLP64: LONG ve DWORD 32 bit). Gercek baslikla alan alan karsilastirma: check_c_bindings.py B007, B008. */
typedef int32_t LONG;
typedef uint32_t DWORD;
typedef uint16_t WORD;
typedef struct { DWORD biSize; LONG biWidth; LONG biHeight; WORD biPlanes; WORD biBitCount; DWORD biCompression; DWORD biSizeImage;
                 LONG biXPelsPerMeter; LONG biYPelsPerMeter; DWORD biClrUsed; DWORD biClrImportant; } BITMAPINFOHEADER;
typedef struct { BITMAPINFOHEADER bmiHeader; DWORD bmiColors[1]; } BITMAPINFO;
#define BI_RGB 0L
#define DIB_RGB_COLORS 0

static void *g_win, *g_dc;          /* gecerli pencere; verilen baglam (NULL: verilmedi) */
static int g_get, g_rel, g_sends;
static int g_bad_rows, g_bad_rel;   /* bir gonderim eksik donus verdi; birakma 1 donmedi */
static int g_x, g_y;                /* izlenen ekran pikseli */
static _Bool g_hit;                 /* o piksele yazildi */
static const unsigned char *g_bits; /* yazan gonderimin ilk pikseli; kaynak piksel oradan g_row satir, g_col sutun otededir */
static int g_row, g_col, g_stride;
#ifndef SIDE
#define SIDE 8192                   /* en buyuk boy */
#endif

void *GetDC(void *w) {
  MP_CHECK(w == g_win && w != NULL, "GetDC: pencerenin kendisi");
  g_get++;
  g_dc = nondet_bool() ? NULL : malloc(1);
  return g_dc;
}

int ReleaseDC(void *w, void *dc) {
  MP_CHECK(w == g_win && dc == g_dc && dc != NULL, "ReleaseDC: ayni pencere, alinan baglam");
  MP_CHECK(g_get == 1 && g_rel == 0, "ReleaseDC: baglam tam bir kez birakilir");
  g_rel++;
  int r = nondet_int();
  g_bad_rel = r != 1;
  return r;
}

int SetDIBitsToDevice(void *dc, int xd, int yd, DWORD w, DWORD h, int xs, int ys, unsigned start, unsigned lines, const void *bits,
                      const BITMAPINFO *bi, unsigned use) {
  const BITMAPINFOHEADER *b = &bi->bmiHeader;
  MP_CHECK(dc == g_dc && dc != NULL && g_rel == 0, "SetDIBitsToDevice: birakilmamis baglam");
  MP_CHECK(b->biSize == sizeof(BITMAPINFOHEADER) && b->biPlanes == 1 && b->biBitCount == 32 && b->biCompression == BI_RGB &&
           b->biSizeImage == 0 && b->biClrUsed == 0 && b->biClrImportant == 0 && b->biXPelsPerMeter == 0 && b->biYPelsPerMeter == 0,
           "baslik: 32 bit, sikistirmasiz, tek duzlem, renk tablosuz");
  MP_CHECK(use == DIB_RGB_COLORS, "renkler dogrudan RGB");
  MP_CHECK(b->biWidth >= 1 && b->biWidth <= 8192 && b->biHeight <= -1 && b->biHeight >= -8192, "ust satir once, boy sinirda");
  int rows = -b->biHeight, stride = b->biWidth; /* 32 bitte satir dolgusu yoktur */
  MP_CHECK(lines >= 1 && start <= (unsigned)rows && lines <= (unsigned)rows - start, "satir araligi basligin icinde");
  MP_CHECK(xs >= 0 && w >= 1 && w <= (unsigned)stride && (unsigned)xs <= (unsigned)stride - w, "sutunlar basligin icinde");
  MP_CHECK(h >= 1 && ys >= 0 && h <= (unsigned)rows && (unsigned)ys <= (unsigned)rows - h, "satirlar basligin icinde");
#ifdef BOUNDS
  MP_CHECK(__CPROVER_r_ok(bits, (size_t)lines * (size_t)stride * 4), "okunan satirlarin hepsi goruntu dizisinin icinde");
#endif
  /* Iki yorum: sayma ustten ya da alttan. */
  int top = nondet_bool() ? ys : rows - ys - (int)h;                /* kaynak dikdortgenin ust satiri */
  int band = nondet_bool() ? (int)start : rows - (int)start - (int)lines; /* bits'in ilk satiri */
  if (xd <= g_x && g_x < xd + (int)w && yd <= g_y && g_y < yd + (int)h) {
    int row = top + (g_y - yd) - band;
    MP_CHECK(row >= 0 && row < (int)lines, "istenen satir verilen satirlarin icinde");
    g_hit = 1, g_bits = bits, g_row = row, g_col = xs + (g_x - xd), g_stride = stride;
  }
  g_sends++;
  int r = nondet_int();
  if (r != (int)lines) g_bad_rows = 1;
  return r;
}

#include "surf_cpu_win32_gdi_send_dats.c"
atstype_bool gdi_fate_shown(atstype_boxed f);

typedef __typeof__(gdi_send(0, 0, *(R_surf_cpu_win32_gdi_send__1__2 *)0, *(R_surf_cpu_win32_gdi_send__x0__y1 *)0, *(R_surf_cpu_win32_gdi_send__x0__y1 *)0)) Fate;
typedef R_surf_cpu_win32_gdi_send__x0__y1 Clip;
enum { IDLE, DONE, NODC, SHORT, DCKEPT }; /* gdi_pure.sats SendFate sirasi */
#define F(k) ((Fate)TAG(k))

static Clip any_clip(void) {
  Clip c;
  c.atslab__x0 = nondet_int(), c.atslab__x1 = nondet_int(), c.atslab__y0 = nondet_int(), c.atslab__y1 = nondet_int();
  MP_ASSUME_TYPE(0 <= c.atslab__x0 && c.atslab__x0 <= c.atslab__x1 && c.atslab__x1 <= 8192);
  MP_ASSUME_TYPE(0 <= c.atslab__y0 && c.atslab__y0 <= c.atslab__y1 && c.atslab__y1 <= 8192);
  return c;
}
static _Bool in(Clip c, int w, int h) {
  return c.atslab__x0 <= g_x && g_x < c.atslab__x1 && g_x < w && c.atslab__y0 <= g_y && g_y < c.atslab__y1 && g_y < h;
}
static _Bool none(Clip c) { return c.atslab__x0 >= c.atslab__x1 || c.atslab__y0 >= c.atslab__y1; }

static Fate run(int *w, int *h, unsigned char **px, Clip *a, Clip *b) {
  *w = nondet_int(), *h = nondet_int();
  MP_ASSUME_TYPE(1 <= *w && *w <= SIDE && 1 <= *h && *h <= SIDE);
#ifdef BOUNDS
  *px = malloc((size_t)*w * (size_t)*h * 4); /* ImagePx(n), n = h w (ImageDim kaniti) */
#else
  size_t bytes = nondet_size_t(); /* en az en buyuk goruntu kadar (sabit boyu CBMC bit bit acardi) */
  __CPROVER_assume(bytes >= (size_t)SIDE * SIDE * 4 && bytes <= (size_t)1 << 30);
  *px = malloc(bytes);
#endif
  __CPROVER_assume(*px != NULL);
  g_win = nondet_bool() ? NULL : malloc(1);
  g_x = nondet_int(), g_y = nondet_int();
  __CPROVER_assume(0 <= g_x && g_x < 8192 && 0 <= g_y && g_y < 8192);
  R_surf_cpu_win32_gdi_send__1__2 d;
  d.atslab__1 = *w, d.atslab__2 = *h;
  *a = any_clip(), *b = any_clip();
  return gdi_send(g_win, *px, d, *a, *b);
}

/* Izlenen piksel: dikdortgenlerden birinin (goruntuye kirpik) icindeyse goruntunun AYNI yerindeki piksel yazilir, degilse
   dokunulmaz; dort yorumun hepsinde. */
void p_gdi_rows(void) {
  int w, h;
  unsigned char *px;
  Clip a, b;
  run(&w, &h, &px, &a, &b);
  MP_CHECK(g_hit == (g_dc != NULL && (in(a, w, h) || in(b, w, h))), "tam olarak dikdortgenlerin icindeki pikseller yazilir");
  if (g_hit) {
    int first = g_y - g_row; /* gonderimin ilk satirinin goruntudeki yeri */
    MP_CHECK(g_stride == w && g_col == g_x, "satir boyu goruntununki, sutun ayni");
    MP_CHECK(0 <= first && first <= g_y && g_y < h, "satir goruntunun icinde");
    MP_CHECK(g_bits == px + (size_t)first * (size_t)w * 4, "ilk piksel first w: yani kaynak goruntunun (x, y) pikselidir");
  }
  MP_END();
}

/* Kucuk boylarda gercek boyutlu dizi: hicbir okuma disina tasmaz (-D BOUNDS -D SIDE=..). */
void p_gdi_bounds(void) {
  int w, h;
  unsigned char *px;
  Clip a, b;
  run(&w, &h, &px, &a, &b);
  MP_CHECK(px != NULL, "goruntu yerinde");
  MP_END();
}

/* Baglam dengesi ve sonuc. */
void p_gdi_fate(void) {
  int w, h;
  unsigned char *px;
  Clip a, b;
  Fate f = run(&w, &h, &px, &a, &b);
  _Bool idle = none(a) && none(b);
  MP_CHECK(g_get == (!idle && g_win != NULL), "is varsa baglam tam bir kez istenir");
  MP_CHECK(g_rel == (g_dc != NULL), "alinan her baglam tam bir kez birakilir");
  MP_CHECK(g_sends <= 2, "en cok iki dikdortgen");
  MP_CHECK((f == F(IDLE)) == idle, "SendIdle: iki dikdortgen de bos");
  if (!idle) {
    MP_CHECK((f == F(NODC)) == (g_dc == NULL), "SendNoDc: pencere ya da baglam yok");
    if (g_dc != NULL) {
      MP_CHECK((f == F(SHORT)) == (g_bad_rows != 0), "SendShort: donus satir sayisina esit degil (0, eksik, negatif, fazla)");
      MP_CHECK((f == F(DCKEPT)) == (!g_bad_rows && g_bad_rel), "SendDcKept: goruntu gitti, birakma 1 donmedi");
      MP_CHECK((f == F(DONE)) == (!g_bad_rows && !g_bad_rel), "SendDone: gerisi");
    }
  }
  /* Eksik kalan karede sonraki kare butun pencereyi ister. */
  MP_CHECK(gdi_fate_shown(f) == (idle || (g_dc != NULL && !g_bad_rows)), "fate_shown: goruntu pencerede mi");
  MP_END();
}
