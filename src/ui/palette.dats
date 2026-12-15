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

implement pal_get_color{i}(i, u) = @{r = pal_get(i, 0, u), g = pal_get(i, 1, u), b = pal_get(i, 2, u)}

// Yazilan kanal degeri [0, 1]'e oturtulur (unitf_clamp: tipli birim kurucu; oturum yuklemesi aralik disini zaten
// reddeder).
implement pal_set{i,c}(i, c, v, u) = arrayptr_set_at(u.pal, 3 * i + c, nzf_val(unitf_clamp(v)))

// Olcu 36 - i.
fun pal_same_from{i:nat | i <= 36} .<36-i>. (i: int(i), u: &UiState):<> bool =
    if i < 36 then
        (arrayptr_get_at(u.pal, i) = arrayptr_get_at(u.dock_pal, i)) && pal_same_from(i + 1, u)
    else
        true

implement pal_snapshot_same(u) = pal_same_from(0, u)

// Olcu 36 - i.
fun pal_take_from{i:nat | i <= 36} .<36-i>. (i: int(i), u: &UiState):<!wrt> void =
    if i < 36 then (
        arrayptr_set_at(u.dock_pal, i, arrayptr_get_at(u.pal, i));
        pal_take_from(i + 1, u)
    ) else
        ()

implement pal_snapshot_take(u) = pal_take_from(0, u)
