/* tests/windows/gfx_scene.h: uc arka ucun ortak piksel sahnesi. Surucu (gfx_<arka uc>_main.c) sf_* islevlerini verir. */
#ifndef MINEPAINT_GFX_SCENE_H
#define MINEPAINT_GFX_SCENE_H
typedef struct Gfx Gfx;
typedef struct Undo Undo;

Gfx *gfx_new(void);
void gfx_free(Gfx *g);
int gfx_tile_create(int t, int need, Gfx *g);
int gs_dab(Gfx *g, int t, int tx, int ty, int erase, float x, float y, float radius, float r, float gg, float b, float opq,
           float hard, float aspect, float angle);
Undo *gs_undo_new(void);
void gs_undo_free(Undo *u);
void gs_patch(Gfx *g, Undo *u, int swap, int slot, int t, int bx, int by);
void gs_canvas(Gfx *g, int n, int vx, int w, int h, float cx, float cy, float zoom, float r, float gg, float b);
void gs_ui_begin(Gfx *g, int w, int h, float scale);
void gs_cmd(Gfx *g, int tag, int prim, float x0, float y0, float x1, float y1, float r, float gg, float b, float a);
void gs_dock(Gfx *g, int px0, int px1, int ph, int w);

/* Pencere w x h olur ve goruntu ona getirilir. */
void sf_fit(Gfx *g, int w, int h);
/* Biten kare (sunulmadan once) RGB olarak out'a okunur: w * h * 3 bayt, 0. satir pencerenin ustu. */
void sf_read(Gfx *g, int w, int h, unsigned char *out);
void sf_present(Gfx *g);

/* Butun sahneler; her karenin pikselleri dir/<ad>.rgb dosyasina yazilir (int w, h; sonra RGB). Donus: kare sayisi; bir iddia tutmadiysa eksi. */
int scene_run(Gfx *g, const char *dir);
#endif
