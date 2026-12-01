#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"

#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "ui/state.sats"
staload "ui/ui.sats"
staload "sys/nzfloat.sats"
staload "ui/palette.sats"

// Palet satiri i (0..11) ve kanal c (0..2) tipte araliktadir: ret yolu yok; erisim 3*i + c < 36 statik kanitli.
implement pal_get{i,c}(i, c, u) = arrayptr_get_at(u.pal, 3 * i + c)

implement pal_get_color{i}(i, u) = @(pal_get(i, 0, u), pal_get(i, 1, u), pal_get(i, 2, u))

// Yazilan kanal degeri [0, 1]'e oturtulur (unitf_clamp: tipli birim kurucu; oturum yuklemesi aralik disini zaten
// reddeder).
implement pal_set{i,c}(i, c, v, u) = arrayptr_set_at(u.pal, 3 * i + c, nzf_val(unitf_clamp(v)))
