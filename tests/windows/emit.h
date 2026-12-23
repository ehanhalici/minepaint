/* tests/windows/emit.h: driver.dats'in C yuzu. Drv dogrusal kutudur; drv_open Option_vt(Drv) dondurur: NULL ya da Drv tasiyan hucre. */
#ifndef MP_WIN_EMIT_H
#define MP_WIN_EMIT_H
void *drv_open(int w, int h);
int drv_drain(void *d, double now);
void drv_close(void *d);
void drv_line(const char *s);
extern int drv_q, drv_verdict;
void drv_dynload(void);   /* ATS birimlerinin acilis kodu (betigin urettigi dl.h) */
#endif
