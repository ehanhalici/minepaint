// src/gfx_cpu/edge_pure.sats
// SAF: ucgen kenarinin tamsayi sinamasi ve onun ispati. Koseler 1/256 piksele oturtulmus tamsayidir; piksel p'nin merkezi
// 256 p + 128'dir. Kenar a -> b (a yukarida: dy >= 0) ve satir y icin
//
//   p kenarin sagindadir  <->  (256 p + 128 - ax) dy > n,   n = (256 y + 128 - ay) dx.
//
// Carpimlar 64 bit tamsayidir: yuvarlama yoktur, tasmazlik tiptedir. edge_col'un donusu TIPTE sinirdir: aralikta p'den
// onceki her piksel sagda degil, p ve sonrakilerin hepsi sagdadir (col_before, col_after). Ortak kenarli iki ucgen ayni
// kenari sorar, yani her pikseli tam bir kez boyar.
staload "win/image_box.sats"

// Fiziksel piksel konumu x 256; pencere disi koseler de tutulur (|konum| <= 65536 piksel).
#define Q8_MAX 16777216
typedef Q8 = [q:int | ~Q8_MAX <= q; q <= Q8_MAX] int(q)

typedef EdgeI(ax:int, ay:int, dx:int, dy:int) = @{ax = int(ax), ay = int(ay), dx = int(dx), dy = int(dy)}
// Konum Q8, farklar iki Q8'in farki; dy >= 0.
stadef edge_in(ax:int, ay:int, dx:int, dy:int): bool =
    ~Q8_MAX <= ax && ax <= Q8_MAX && ~Q8_MAX <= ay && ay <= Q8_MAX
    && ~2 * Q8_MAX <= dx && dx <= 2 * Q8_MAX && 0 <= dy && dy <= 2 * Q8_MAX
typedef Edge = [ax,ay,dx,dy:int | edge_in(ax, ay, dx, dy)] EdgeI(ax, ay, dx, dy)

// Piksel p sagda mi (b): kesin carpim r ile.
dataprop SIDE(ax:int, dy:int, n:int, p:int, bool) = {r:int} SIDE_OF(ax, dy, n, p, r > n) of MUL(256 * p + 128 - ax, dy, r)

// p, [x0, x1] icinde sinirdir: soldaki komsusu (varsa) sagda degil, kendisi (x1 degilse) sagda.
dataprop COL(ax:int, dy:int, n:int, x0:int, x1:int, p:int) =
    COL_AT(ax, dy, n, x0, x1, p) of (BEFORE(ax, dy, n, x0, p), AFTER(ax, dy, n, x1, p))
and BEFORE(ax:int, dy:int, n:int, x0:int, p:int) =
    | BEFORE_NONE(ax, dy, n, x0, x0)
    | {x0 < p} BEFORE_ONE(ax, dy, n, x0, p) of SIDE(ax, dy, n, p - 1, false)
and AFTER(ax:int, dy:int, n:int, x1:int, p:int) =
    | AFTER_NONE(ax, dy, n, x1, x1)
    | {p < x1} AFTER_ONE(ax, dy, n, x1, p) of SIDE(ax, dy, n, p, true)

// Sinama p'de tekduzedir: sinir butun araligi belirler.
prfun col_before{ax,dy,n,x0,x1,p,q:int | 0 <= dy; x0 <= q; q < p}(pf: COL(ax, dy, n, x0, x1, p)): SIDE(ax, dy, n, q, false)
prfun col_after{ax,dy,n,x0,x1,p,q:int | 0 <= dy; p <= q; q < x1}(pf: COL(ax, dy, n, x0, x1, p)): SIDE(ax, dy, n, q, true)

// Satir y'de [x0, x1] icindeki sinir (sagda piksel yoksa x1). n kenar denkleminin sag yanidir (MUL).
fun edge_col{ax,ay,dx,dy:int | edge_in(ax, ay, dx, dy)}{y:nat | y < IMAGE_SIDE}{x0,x1:nat | x0 <= x1; x1 <= IMAGE_SIDE}(
    e: EdgeI(ax, ay, dx, dy),
    y: int(y),
    x0: int(x0),
    x1: int(x1)
):<> [n,p:int | x0 <= p; p <= x1] (MUL(256 * y + 128 - ay, dx, n), COL(ax, dy, n, x0, x1, p) | int(p))

// Iki kat isaretli alan (1/65536 piksel^2): (bx - ax) (cy - ay) - (cx - ax) (by - ay), KESIN. b ve c a'dan yukarida degildir.
// Iki carpim ve |alan| <= 2^51 tiptedir: binary64'te her adim kesindir (mul2double_exact), sonuc p - q'nun kendisidir.
#define AREA_MAX 2251799813685248
fun area2{ax,ay,bx,by,cx,cy:int | edge_in(ax, ay, bx - ax, by - ay); edge_in(ax, ay, cx - ax, cy - ay)}(
    ax: int(ax),
    ay: int(ay),
    bx: int(bx),
    by: int(by),
    cx: int(cx),
    cy: int(cy)
):<>
    [p,q:int | ~AREA_MAX <= p - q; p - q <= AREA_MAX] (MUL(bx - ax, cy - ay, p), MUL(cx - ax, by - ay, q) | double)
