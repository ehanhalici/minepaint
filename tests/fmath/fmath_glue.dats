// tests/fmath/fmath_glue.dats
// modul: sys
// sys/fmath islevlerinin C surucusu (tests/fmath/fmath_main.c) icin ince sarmalayicilar: her islev bir C adiyla disa
// verilir; surucu onlari MPFR ile karsilastirir (tests/fmath/run.sh). Alan tipli islevler (fm_logf, fm_fmodf, powf_unit)
// icin girdi sinifi, alanda KIMLIK olan nzfloat kurucularindan alinir: nnf_floor0 (x >= 0, -0, +inf ve NaN icin x'in
// kendisi), posf_le_test (x > 0, +inf ve NaN icin false kolunda x'in kendisi), unitf_clamp (0 <= x <= 1, -0 ve NaN icin
// x'in kendisi). Surucu yalniz alandaki girdiyi verir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/nzfloat.sats"
staload "sys/fmath.sats"

extern fun t_fm_fabsf(x: float):<> float = "ext#t_fm_fabsf"
extern fun t_fm_floorf(x: float):<> float = "ext#t_fm_floorf"
extern fun t_fm_expf(x: float):<> float = "ext#t_fm_expf"
extern fun t_fm_sqrtf(x: float):<> float = "ext#t_fm_sqrtf"
extern fun t_fm_logf(x: float):<> float = "ext#t_fm_logf"
extern fun t_fm_fmodf(x: float, y: float):<> float = "ext#t_fm_fmodf"
extern fun t_fm_hypotf(x: float, y: float):<> float = "ext#t_fm_hypotf"
extern fun t_powf_unit(x: float, y: float):<> float = "ext#t_powf_unit"

implement t_fm_fabsf(x) = fm_fabsf(x)

implement t_fm_floorf(x) = fm_floorf(x)

implement t_fm_expf(x) = fm_expf(x)

implement t_fm_sqrtf(x) = fm_sqrtf(x)

implement t_fm_logf(x) = fm_logf(nnf_floor0(x))

// y <= 0 alan disidir (surucu vermez); o kolda NaN yerine 0 doner ve surucu farki gorur.
implement t_fm_fmodf(x, y) = let
    val @(nonpos, yp) = posf_le_test(y, FL_0())
in
    if nonpos then
        0.0f
    else
        fm_fmodf(nnf_floor0(x), yp)
end

implement t_fm_hypotf(x, y) = fm_hypotf(x, y)

// UnitF: unitf_clamp alanda (0 <= . <= 1, -0, NaN) kimliktir.
implement t_powf_unit(x, y) = nzf_val(powf_unit(unitf_clamp(x), unitf_clamp(y)))
