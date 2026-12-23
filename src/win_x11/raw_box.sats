// src/win_x11/raw_box.sats
// XI2 ham olay verisi (cerezin `data` alani) Xlib'in bellegidir: XGetEventData True dondurunce gecerlidir,
// XFreeEventData ile birakilir. RAW_LIVE, XGetEventData baglamasinin (win_x11/x_io.sats) True kolunda verdigi soyut bir
// yetkidir (bellek gorunumu DEGILDIR: hicbir bayt iddia etmez); XFreeEventData tuketir. Okuyucular `!RAW_LIVE` ister,
// yani serbest birakilmis veriyi okumak derleme hatasidir. Verinin kendisi win_x11/xlib_copy.sats ile ATS degiskenine
// (XIRawEvent) kopyalanarak okunur. Kurucusu ATS'te yoktur (assume yok, dataview yok).
absview RAW_LIVE
