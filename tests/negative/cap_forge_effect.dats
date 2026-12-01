// G21/G27: FS_IO etki kaniti yalniz sys/effect_root.dats env_open'da uretilir; CAP_AUTH_ENV baska her yerde
// soyuttur, dolayisiyla kanitsiz bir modul kendi FS_IO'sunu uretemez (M006'nin tip karsiligi).
// modul: sys
// beklenen: The needed term is: S2Ecst\(CAP_AUTH_ENV\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/fs_io.sats"

fn forge(): (FS_IO | void) = (cap_mint(OWN_FS(), unit_p()) | ())
