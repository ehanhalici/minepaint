// G09/G27: pozitif kayan sabit yalniz FLit tablosundan ve statik indeksi pozitifse kurulur: 0 literali (FL_0 = 0/1)
// PosF olamaz (yaricap/yakinlastirma tabani ya da bolen olarak verilemez). Indeks <-> literal metni G03f'tedir.
// modul: sys
// beklenen: unsolved constraint: .*S2Ecst\(>\); S2EVar\([0-9]+->S2Eintinf\(0\)\), S2Eintinf\(0\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/nzfloat.sats"

fn bad(): NzF(1) = posf_lit(FL_0())
