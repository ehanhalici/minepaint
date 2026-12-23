// src/win_x11/image.sats
// Bellekteki goruntunun (win/image_box.sats) pencereye gonderimi: libGL'siz cizim arka ucunun X yarisi; ham X yuzunu ice
// alamayan arka uc bunu kullanir (check_modules M005).
staload "sys/capability.sats"
staload "win_x11/display_box.sats"
staload "win_x11/visual_box.sats"
staload "win/image_box.sats"
staload "win_x11/gc_box.sats"

// 24 bit, 0xff0000/0xff00/0xff maskeli TrueColor gorsel; yoksa None_vt. Istemci tarafi okumadir (kanitsiz).
fun truecolor_visual(d: !Display):<!exn,!ref,!wrt> Option_vt(Vis) = "ext#truecolor_visual"
fun gc_open(xio: !WIN_IO(0) | d: !Display, win: ulint):<!exn,!ref,!wrt> Option_vt(GcBox) = "ext#gc_open"
fun gc_close(xio: !WIN_IO(0) | d: !Display, gc: GcBox):<!exn,!ref,!wrt> bool = "ext#gc_close"

// Goruntunun [x0, x1) x [y0, y1) dikdortgeni pencerede ayni yere gonderilir. Dikdortgenin goruntu icinde kaldigi ve
// dizinin w h piksel oldugu (ImageDim kaniti) TIPTEDIR. Donus: Xlib beklenen degeri verdi mi.
fun image_put{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:nat}{x0,x1,y0,y1:nat | x0 < x1; x1 <= w; y0 < y1; y1 <= h}(
    xio: !WIN_IO(0) | d: !Display,
    win: ulint,
    gc: !GcBox,
    px: !ImagePx(n),
    d: ImageDim(w, h, n),
    x0: int(x0),
    y0: int(y0),
    x1: int(x1),
    y1: int(y1)
):<!exn,!ref,!wrt> bool = "ext#image_put"
