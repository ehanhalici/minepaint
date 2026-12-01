#ifndef MINEPAINT_DRIVER_CATS
#define MINEPAINT_DRIVER_CATS

/* Uygulamanin TEK sinirsiz tekrari (guvenilen dis kenar). ATS tarafinda sonlanmayan fonksiyon yoktur: her kare
   window/events.dats `app_step` (C adi minepaint_app_step) ile islenir; o fonksiyon toplamdir (icindeki her
   ozyineleme metrikli) ve 0 (cik) ya da 1 (devam) dondurur. Surucu hicbir sey sahiplenmez: dunya kutusu (World)
   ATS'te kurulur, buraya `!World` olarak odunc verilir ve surucu dondukten sonra ATS'te bozulur. Surucu kutuyu
   okumaz, kopyalamaz, serbest birakmaz; yalniz adimi kullanici cikis isteyene kadar tekrarlar (canlilik tiple degil
   duman testleriyle sinanir). Dongu yalniz burada izinlidir (scripts/check_rules.py R16_LOOP_ALLOWED). */
int minepaint_app_step(void *world);

static inline void mp_app_drive(void *world) {
  while (minepaint_app_step(world)) {
  }
}

#endif
