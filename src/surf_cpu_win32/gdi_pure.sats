// src/surf_cpu_win32/gdi_pure.sats
// SAF: gonderilecek dikdortgenin goruntudeki yeri ve gonderimin sonucu (surf_cpu_win32.dats kabugunun kararlari).
staload "win/image_box.sats"

// Goruntunun [y0, y1) satirlari tek basina w x r piksellik bir goruntudur (r = y1 - y0): ilk pikseli dizinin off = y0 w
// ogesidir ve m = r w pikselinin hepsi dizidedir (off + m <= n). Uc olgu da TIPTEDIR.
// Satir sayisi uc C turunde istenir: LONG (baslik), UINT ve DWORD (cagri).
stadef band_rows(y0:int, y1:int) = y1 - y0
typedef Band(w:int, n:int, x0:int, x1:int, y0:int, y1:int) = [o:nat;m:pos | o + m <= n] @(
    MUL(y0, w, o), MUL(band_rows(y0, y1), w, m) | @{
        off = int(o),
        rows = int(band_rows(y0, y1)),
        lines = uint(band_rows(y0, y1)),
        tall = ulint(band_rows(y0, y1)),
        cols = ulint(x1 - x0)
    }
)
fun band_of{w,h:pos | w <= IMAGE_SIDE; h <= IMAGE_SIDE}{n:pos | n <= IMAGE_N}{x0,x1,y0,y1:nat |
    x0 < x1;
    x1 <= w;
    y0 < y1;
    y1 <= h
}(d: ImageDim(w, h, n), x0: int(x0), x1: int(x1), y0: int(y0), y1: int(y1)):<> Band(w, n, x0, x1, y0, y1) = "ext#gdi_band_of"

// Karenin gonderimi.
datatype SendFate =
    | SendIdle      // gonderilecek piksel yoktu
    | SendDone      // hepsi gitti
    | SendNoDc      // aygit baglami alinamadi: hicbir sey gitmedi
    | SendShort     // Windows satirlarin hepsini almadi
    | SendDcKept    // hepsi gitti ama baglam birakilamadi
// sent: gonderilen satir sayisi iki dikdortgende de istenen sayiya ESITTI. Belgesiz "kismi" donus basari sayilmaz: butun
// pencereyi yeniden gondermek zararsizdir, eksik satir birakmak degildir.
fun send_fate(sent: bool, released: bool):<> SendFate = "ext#gdi_send_fate"
// Goruntu pencerede mi (false: sonraki kare butun pencereyi gonderir).
fun fate_shown(f: SendFate):<> bool = "ext#gdi_fate_shown"

// Son gonderimin izi: hata her karede degil, ARIZA BASINA bir kez loglanir (basarili gonderim izi temizler).
typedef SendTrail = @{last = SendFate, told = bool}
fun trail_new():<> SendTrail = "ext#gdi_trail_new"
fun trail_next(t: SendTrail, f: SendFate):<> SendTrail = "ext#gdi_trail_next"
fun trail_due(t: SendTrail):<> bool = "ext#gdi_trail_due"
fun trail_told(t: SendTrail):<> SendTrail = "ext#gdi_trail_told"
// Log satiri. SendIdle ve SendDone loglanmaz (trail_due false); toplamlik icin bos dizgedir.
fun fate_line(f: SendFate):<> string = "ext#gdi_fate_line"
