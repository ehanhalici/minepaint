// G23/G27: tutamacin temsili yalniz sahip dosyada (canvas/canvas.dats `assume CanvasId`) aciktir: disarida ciplak bir
// tamsayi canvas tutamaci yerine gecmez (tutamac uydurulamaz), tutamac uzerinde aritmetik de yapilamaz.
// modul: window
// beklenen: The needed term is: S2Eapp\(S2Ecst\(CanvasId\)
staload "canvas/canvas.sats"

fn forge(): void = cv_on_wheel(0, 10, 10, 1)
