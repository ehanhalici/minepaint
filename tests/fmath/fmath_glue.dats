// tests/fmath/fmath_glue.dats
// modul: sys
// sys/fmath portlarinin C surucusu (tests/fmath/fmath_main.c) icin ince sarmalayicilar: her port bir C adiyla disa
// verilir; surucu onlari tum 2^32 binary32 girdide host libm ile bit bit karsilastirir (tests/fmath/run.sh).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/fmath.sats"

extern fun t_fm_fabsf(x: float):<> float = "ext#t_fm_fabsf"
extern fun t_fm_floorf(x: float):<> float = "ext#t_fm_floorf"
extern fun t_fm_expf(x: float):<> float = "ext#t_fm_expf"
extern fun t_fm_sqrtf(x: float):<> float = "ext#t_fm_sqrtf"

implement t_fm_fabsf(x) = fm_fabsf(x)

implement t_fm_floorf(x) = fm_floorf(x)

implement t_fm_expf(x) = fm_expf(x)

implement t_fm_sqrtf(x) = fm_sqrtf(x)
