// src/win_x11/devlist.sats
// XI2 cihaz listesi (`XIDeviceInfo *` dizisi) sahipli C tutamacidir: XIQueryDevice uretir (`[l:agez]`),
// XIFreeDeviceInfo tuketir (`{l:agz}`); NULL tutamac devlist_drop_null ile dusurulur (win_x11/x_io.sats). `assume` YOKTUR.
// Elemanlar win_x11/xlib_copy.sats ile, sayisi XIQueryDevice'in bildirdigi n iken tipte `i < n` indeksle kopyalanir.
absvtype DevListAt(l:addr) = ptr(l)
vtypedef DevList = [l:agz] DevListAt(l)
