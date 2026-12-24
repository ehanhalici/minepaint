// src/surf_cpu_win32/gdi.sats
// GDI: CPU goruntusunu pencereye tasiyan uc C islevi ve baslik yapisi (surf_cpu_win32'nin TEK C yuzu; `assume` yok).
//
// Aygit baglami (HDC) dogrusaldir: GetDC basardiysa dc_v(h, l) kaniti vardir ve onu yalniz AYNI pencereyle ReleaseDC tuketir.
// Birakmamak, iki kez birakmak, baska pencereyle birakmak derlenmez (tests/negative/gdi_dc_*.dats).
staload "sys/capability.sats"
staload "win/image_box.sats"
staload "win_win32/hwnd.sats"

absview dc_v(h:addr, l:addr)

// Goruntu basligi: w x r piksellik, UST satiri once gelen (biHeight = -r), 32 bit, sikistirmasiz goruntu. Degerler TIPTEDIR:
// SetDIBitsToDevice basligin anlattigi piksel sayisini verilen diziyle karsilastirir. Pikselin bayt sirasi (mavi, yesil,
// kirmizi, bos) WinPixel'dir (win/image_box.sats): BI_RGB'de 32 bitlik sozcuk 0x00RRGGBB'dir.
typedef DibHead(w:int, r:int) = $extype_struct "BITMAPINFOHEADER" of {
    biSize = uint(40),
    biWidth = int(w),
    biHeight = int(~r),
    biPlanes = usint,
    biBitCount = usint,
    biCompression = uint(0),
    biSizeImage = uint(0),
    biXPelsPerMeter = int(0),
    biYPelsPerMeter = int(0),
    biClrUsed = uint(0),
    biClrImportant = uint(0)
}
// Renk tablosu (bmiColors) 32 bitlik BI_RGB'de okunmaz: ATS onu bilmez.
typedef DibInfo(w:int, r:int) = $extype_struct "BITMAPINFO" of { bmiHeader = DibHead(w, r) }

// Sabitler C basligiyla derleme zamaninda karsilastirilir (check_c_bindings.py B007).
macdef DIB_HEAD_SIZE = $extval(int(40), "sizeof(BITMAPINFOHEADER)")
// 16 bitlik iki alan (ATS'te 16 bit icin indeksli tamsayi yoktur; degerleri gdi.rows ispatinda).
macdef DIB_PLANES = $extval(usint, "1")
macdef DIB_BITS = $extval(usint, "32")
macdef DIB_PLAIN = $extval(int(0), "BI_RGB")
macdef DIB_COLORS = $extval(int(0), "DIB_RGB_COLORS")

// null: baglam alinamadi (birakilacak bir sey yoktur).
fun GetDC{h:agz}(
    cio: !WIN_IO(0) | w: HwndAt(h)
):<!exn,!ref,!wrt> [l:agez] (option_v(dc_v(h, l), l > null) | ptr(l)) = "mac#GetDC"
// 1: birakildi.
fun ReleaseDC{h,l:agz}(cio: !WIN_IO(0), dc: dc_v(h, l) | w: HwndAt(h), p: ptr(l)):<!exn,!ref,!wrt> int = "mac#ReleaseDC"

// Seridin (basligin anlattigi w x r goruntu) TAMAMI satir satir gonderilir; yalniz sutun araligi [x, x + c) secilir.
//
// TUZAK: ySrc ve StartScan'in kokeni belgede "sol alt kose"dir ve ustten baslayan goruntude ne demek olduklari surumden
// surume tartismalidir. Burada soru HIC dogmaz: ySrc = 0, StartScan = 0 ve yukseklik = satir sayisi = basligin yuksekligi
// (uc deger TIPTE ayni r). Kaynak dikdortgen butun satirlari kaplar, yani hangi kenardan sayilirsa sayilsin ayni satirlardir
// (ispat: tests/proofs/gdi.c gdi.rows, iki yorumla da). Kismi satir araligi bu imzayla yazilamaz.
// Donus: gonderilen satir sayisi; 0 basarisizlik.
fun SetDIBitsToDevice{h,l:agz}{w,r,m,n:int | m <= n}{x,c:int | 0 <= x; 0 < c; x + c <= w}{y:nat}{a:addr}(
    cio: !WIN_IO(0), dc: !dc_v(h, l), pixels: !array_v(WinPixel, a, n), size: MUL(r, w, m) | p: ptr(l),
    xdest: int(x),
    ydest: int(y),
    cols: ulint(c),
    rows: ulint(r),
    xsrc: int(x),
    ysrc: int(0),
    start: uint(0),
    lines: uint(r),
    bits: ptr(a),
    info: &DibInfo(w, r),
    usage: uint(0)
):<!exn,!ref,!wrt> int = "mac#SetDIBitsToDevice"
