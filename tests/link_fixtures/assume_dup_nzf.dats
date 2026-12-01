// G03/G27 arac zinciri kapisi: soyut tipin ikinci `assume`'u BAGLANAMAZ. patsopt her `assume X`'i uretilen C'de
// `ATSassume(<sats yolu>__X)` olarak yazar ve pats_ccomp_basics.h bunu ilklendirilmis global bir tanima acar
// (`void *flag = (void*)0`; _ATS_CCOMP_ASSUME_CHECK_NONE_ tanimli degil): ayni tipin iki birimdeki assume'u ayni
// ikiliye baglaninca baglayici "multiple definition" verir. Bu birim sys/nzfloat.dats ile (negative_tests.sh ortak
// birimleri) baglanir; NzF'yi sahibin disinda ikinci kez gerceklemeye calisir.
// Bilerek ihlallidir: check_ast.py (SKIP_DIRS) ve check_rules.py (yalniz src/) bu dizini taramaz.
// modul: sys
// baglama-reddi: evet
// beklenen: multiple definition of .*sys_057_nzfloat_056_sats__NzF
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/nzfloat.sats"

assume NzF(s:int) = float

fn forge(): NzF(1) = 0.0f

implement main0() = println!("baglandi: ", nzf_val(forge()))
