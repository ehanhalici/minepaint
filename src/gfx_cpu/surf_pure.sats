// src/gfx_cpu/surf_pure.sats
// SAF (`:<!wrt>`): pencere goruntusu ve dock yedegi. Ikisi ayni w x h boyutundadir ve pencereyle birlikte degisir; boy
// (n = h w) kurucuda kanitlidir, satir erisimleri o kanittan turer (row_at). Yeni boyutun bellegini kabuk ister
// (cpu_store.dats surf_fit); burada tahsis yoktur.
staload "x11/image_box.sats"
staload "gfx_cpu/px.sats"
staload "gfx_cpu/frame_pure.sats"

datavtype Surf =
    | {w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:pos | n <= IMAGE_N} SURF of (
        ImageDim(w, h, n), ImagePx(n), ImagePx(n)
    )

// Pencerenin goruntu boyutu: [1, IMAGE_SIDE]'a oturtulur, boy h w carpimi kanitiyla (n <= IMAGE_N tipte).
typedef DimAny = [w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE][n:pos | n <= IMAGE_N] @(ImageDim(w, h, n), size_t(n))
fun dim_of(w: int, h: int):<> DimAny
fun dim_same{w,h,n:int}{v,k,m:int}(a: ImageDim(w, h, n), b: ImageDim(v, k, m)):<> bool(w == v && h == k)
