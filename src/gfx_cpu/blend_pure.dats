// src/gfx_cpu/blend_pure.dats
// SAF: blend_pure.sats'in kanit lemmasi (uretilen kod yoktur).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gfx_cpu/blend_pure.sats"

// (hi - c) k = d >= 0 ve dagilma: hi k = c k + d.
primplement mul_mono{c,hi}{k}{p,q}(pf, qf) = let
    prval df = mul_istot{hi - c,k}()
    prval () = mul_nat_nat_nat(df)
    prval () = mul_nat_nat_nat(pf)
    prval sf = mul_distribute2(pf, df)
    prval () = mul_isfun(sf, qf)
in
    ()
end
