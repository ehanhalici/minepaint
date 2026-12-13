// src/sys/narrow.sats
// Daraltan sayisal donusumlerin tek sahibi (Faz 6 madde 2; kullanici karari D3: narrow.hats + nzfloat + airlock + fmath).
// Gerceklemesi sys/narrow.hats'tadir: kullanan birim o dosyayi #include eder; bu .sats tek basina ice alinmaz. Sahip
// disinda uretilen C'de daraltan prelude donusumu bulunamaz: scripts/check_tailcall.py T007 (NARROW_OWNERS).

// binary32'nin kesin tamsayi araligi: |i| <= 2^24 her int binary32'de tam temsil edilir.
stadef F32_EXACT_INT = 16777216

// int -> float, KESIN: |i| <= 2^24 tipte; donusum yuvarlamaz (deger korunur).
fun{} int2float_exact{i:int | ~F32_EXACT_INT <= i; i <= F32_EXACT_INT}(i: int(i)):<> float
// int -> float, YUVARLAR: aralik tipte bilinmeyen yer icin; |i| > 2^24 iken en yakin binary32'ye (esitlikte cift)
// yuvarlar (IEEE 754 varsayilan kip; C int -> float donusumu).
fun{} int2float_round(i: int):<> float
// double -> float, YUVARLAR: projede double degerin araligi tipte tasinmaz (indeksli double yok), bu yuzden tek bicim
// budur. IEEE 754 varsayilan kip: en yakin binary32'ye (esitlikte cift); |x| binary32 araligini asarsa +-inf, NaN ->
// NaN (C double -> float donusumu, tek cvtsd2ss).
fun{} double2float_round(x: double):<> float
