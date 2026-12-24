// G03: boyutu yeni degismis yuzeyde (SURFACE_RESIZED) dock kopyasi kullanilamaz ve alinamaz: surucunun tamponu hala eski boydadir.
// O karede kurulabilen tek karar DockDirect'tir.
// modul: window
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(1\); S2Eintinf\(0\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "ui/ui.sats"

fn bad(g: DockGeom): DockPlan(SURFACE_RESIZED) = @{cache = DockReuse(), g = g}
