// src/gfx_cpu/edge_pure.dats
// SAF: kenar sinamasi (edge_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "win/image_box.sats"
staload "gfx_cpu/edge_pure.sats"

// Carpanlarin siniri 2^25'tir (256 * 8192 + 128 + Q8_MAX < 2^25), carpiminki 2^50.
#define SPAN 33554432
#define SPAN2 1125899906842624

// u <= v ve k >= 0 ise u k <= v k.
prfn mul_up{u,v,k:int | u <= v; 0 <= k}{p,q:int}(pf: MUL(u, k, p), qf: MUL(v, k, q)): [p <= q] void = let
    prval df = mul_istot{v - u,k}()
    prval () = mul_nat_nat_nat(df)
    prval () = mul_isfun(mul_distribute2(pf, df), qf)
in
    ()
end

// |u| <= SPAN ve 0 <= k <= SPAN ise |u k| <= SPAN2.
prfn mul_box{u,k:int | ~SPAN <= u; u <= SPAN; 0 <= k; k <= SPAN}{p:int}(pf: MUL(u, k, p)): [~SPAN2 <= p; p <= SPAN2] void = let
    prval lo = mul_make{~SPAN,k}()
    prval () = mul_elim(lo)
    prval hi = mul_make{SPAN,k}()
    prval () = mul_elim(hi)
    prval () = mul_up(lo, pf)
    prval () = mul_up(pf, hi)
in
    ()
end

// Ikinci carpan isaretli.
prfn mul_box2{u,k:int | ~SPAN <= u; u <= SPAN; ~SPAN <= k; k <= SPAN}{p:int}(pf: MUL(u, k, p)): [~SPAN2 <= p; p <= SPAN2] void =
    sif k >= 0 then mul_box(pf) else mul_box(mul_negate2(pf))

// p <= q: p sagdaysa q da sagdadir.
prfn side_up{ax,dy,n,p,q:int | 0 <= dy; p <= q}(pf: SIDE(ax, dy, n, p, true)): SIDE(ax, dy, n, q, true) = let
    prval SIDE_OF(m) = pf
    prval k = mul_istot{256 * q + 128 - ax,dy}()
    prval () = mul_up(m, k)
in
    SIDE_OF(k)
end

prfn side_down{ax,dy,n,p,q:int | 0 <= dy; q <= p}(pf: SIDE(ax, dy, n, p, false)): SIDE(ax, dy, n, q, false) = let
    prval SIDE_OF(m) = pf
    prval k = mul_istot{256 * q + 128 - ax,dy}()
    prval () = mul_up(k, m)
in
    SIDE_OF(k)
end

primplement col_before{ax,dy,n,x0,x1,p,q}(pf) = let
    prval COL_AT(l, _) = pf
in
    case+ l of
    | BEFORE_ONE(s) => side_down{ax,dy,n,p - 1,q}(s)
end

primplement col_after{ax,dy,n,x0,x1,p,q}(pf) = let
    prval COL_AT(_, r) = pf
in
    case+ r of
    | AFTER_ONE(s) => side_up{ax,dy,n,p,q}(s)
end

fn right_of{ax,dy,n:int | ~Q8_MAX <= ax; ax <= Q8_MAX; 0 <= dy; dy <= 2 * Q8_MAX}{p:nat | p < IMAGE_SIDE}(
    ax: int(ax),
    dy: int(dy),
    n: llint(n),
    p: int(p)
):<> [r:int] (MUL(256 * p + 128 - ax, dy, r) | bool(r > n)) = let
    prval m = mul_istot{256 * p + 128 - ax,dy}()
    prval () = mul_box(m)
    val r = wide_mul(m | 256 * p + 128 - ax, dy)
in
    (m | r > n)
end

// Ikili arama; degismez: lo'nun solu sagda degil, hi (x1 degilse) sagda.
fun col_search
    {ax,dy,n:int | ~Q8_MAX <= ax; ax <= Q8_MAX; 0 <= dy; dy <= 2 * Q8_MAX}
    {x0,x1,lo,hi:nat | x0 <= lo; lo <= hi; hi <= x1; x1 <= IMAGE_SIDE}
    .<hi-lo>.
(
    l: BEFORE(ax, dy, n, x0, lo), r: AFTER(ax, dy, n, x1, hi) | ax: int(ax),
    dy: int(dy),
    n: llint(n),
    lo: int(lo),
    hi: int(hi)
):<> [p:int | lo <= p; p <= hi] (COL(ax, dy, n, x0, x1, p) | int(p)) =
    if lo < hi then let
        val mid = (lo + hi) / 2
        val (m | right) = right_of(ax, dy, n, mid)
    in
        if right then
            col_search(l, AFTER_ONE(SIDE_OF(m)) | ax, dy, n, lo, mid)
        else
            col_search(BEFORE_ONE(SIDE_OF(m)), r | ax, dy, n, mid + 1, hi)
    end else
        (COL_AT(l, r) | lo)

implement edge_col{ax,ay,dx,dy}{y}{x0,x1}(e, y, x0, x1) = let
    prval m = mul_istot{256 * y + 128 - ay,dx}()
    prval () = mul_box2(m)
    val n = wide_mul(m | 256 * y + 128 - e.ay, e.dx)
    val (c | p) = col_search(BEFORE_NONE(), AFTER_NONE() | e.ax, e.dy, n, x0, x1)
in
    (m, c | p)
end

implement area2{ax,ay,bx,by,cx,cy}(ax, ay, bx, by, cx, cy) = let
    prval pf = mul_istot{bx - ax,cy - ay}()
    prval qf = mul_istot{cx - ax,by - ay}()
    prval () = mul_box(pf)
    prval () = mul_box(qf)
    val p = mul2double_exact(pf | bx - ax, cy - ay)
    val q = mul2double_exact(qf | cx - ax, by - ay)
in
    (pf, qf | g0float_sub_double(p, q))
end
