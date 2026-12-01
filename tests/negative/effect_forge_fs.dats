// G21/G27: FS_IO etki kaniti (ENV_IO(2)) yalniz sys/effect_root.dats env_open'da uretilir: ENV_IO baska her yerde
// soyuttur ve genel bir kanit uretme islevi (eski cap_mint) yoktur; kanitsiz bir modul kendi FS_IO'sunu
// uretemez (M006'nin tip karsiligi).
// modul: sys
// beklenen: The needed term is: S2Eapp\(S2Ecst\(ENV_IO\); S2Eintinf\(2\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/fs_io.sats"

fn forge(): (FS_IO | void) = (unit_v() | ())
