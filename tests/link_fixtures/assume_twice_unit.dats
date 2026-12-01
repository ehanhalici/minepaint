// G03/G27 arac zinciri kapisi: ayni birimde ayni soyut tipin iki `assume`'u DERLENMEZ: patsopt yalniz uyarir
// ("the static constant [NzF] is not abstract at this point") ama uretilen C'de iki `ATSassume(...__NzF)` ayni global
// tanimi iki kez yapar (clang: redefinition). Bilerek ihlallidir (check_ast.py SKIP_DIRS).
// modul: sys
// baglama-reddi: evet
// beklenen: redefinition of .*sys_057_nzfloat_056_sats__NzF
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/nzfloat.sats"

assume NzF(s:int) = float
assume NzF(s:int) = float

implement main0() = println!("derlendi")
