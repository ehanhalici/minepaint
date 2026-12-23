// src/gfx_dx/mix_pure.dats
// SAF: karisim satirlari (mix_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/units.sats"
staload "gfx_dx/mix_pure.sats"

implement mix_of(eq) =
    case+ eq of
    | BlendPremulOver() => MixOver()
    | BlendEraseScale() => MixErase()
    | BlendPremulOnto() => MixOnto()
    | BlendStraightOnto() => MixStraight()

implement mix_row(m) =
    case+ m of
    | MixOver() => @{src = FactorOne(), dst = FactorInvSrcAlpha(), alpha = true}
    | MixErase() => @{src = FactorZero(), dst = FactorInvSrcAlpha(), alpha = true}
    | MixOnto() => @{src = FactorOne(), dst = FactorInvSrcAlpha(), alpha = false}
    | MixStraight() => @{src = FactorSrcAlpha(), dst = FactorInvSrcAlpha(), alpha = false}
