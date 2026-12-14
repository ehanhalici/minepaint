/* T008 fikstur: degisken boyutlu dizi (VLA) cercevesi `dynamic`tir; kokten erisilince sinir hesaplanamaz, ihlal.
   Beklenen: sd_root kokunde iki yapilandirmada da sd_vla icin `dynamic` ihlali. */
__attribute__((noinline)) int sd_vla(int n) { volatile char v[n]; v[0] = (char)n; return v[n - 1]; }
int sd_root(int n) { return sd_vla(n) + 1; }
