// G21/G27: etki kaniti turu statik indekstir: FS_IO (ENV_IO(2)) kaniti LOG_IO (ENV_IO(0)) isteyen isleme verilemez.
// modul: sys
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(2\); S2Eintinf\(0\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "sys/fs_io.sats"
staload "sys/log_io.sats"

fn bad(fs: !FS_IO | ): void = log_error(fs | "x")
