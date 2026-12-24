/* T008 fikstur: COM yontem cagrisi (scripts/check_tailcall.py com_method). com_ok basligin sarmalayicisindan gecer: dis kenar,
   dolayli 0. Oteki uc kok yine dolaylidir: yanlis adli sarmalayici, tablo olmayan gosterici, kendi C'mizdeki ayni kalip. */
#include "com/d3d11.h"
int com_ok(Dev *d) { return Dev_Draw(d, 1); }
int com_bad_name(Dev *d) { return Dev_Other(d, 1); }
int com_bad_raw(Dev *d) { return Dev_raw(d, 1); }
int com_bad_ours(Dev *d) { return d->lpVtbl->Draw(d, 1); }
