// COMMITTED'in iki olgusu (FILE_SYNCED, FILE_CLOSED) soyuttur: arka ucun C baglamalari disinda kurulamaz.
// modul: sys
// beklenen: The needed term is: S2Eapp\(S2Ecst\(FILE_SYNCED\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/fs_io.sats"

prfn forge(): COMMITTED(cf_session_tmp) = COMMIT_OF{..}{null}(unit_p(), unit_p())
