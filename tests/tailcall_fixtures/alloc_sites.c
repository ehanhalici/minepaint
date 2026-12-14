/* T009 fikstur: tahsis sitesi tablosu. ATSLIB_056_prelude__... adi bir prelude sablon ornegi gibi seffaftir (site
   onu cagirandir). Beklenen (oz-sinama tablosu {as_ctor_new, as_stale}): as_rogue tablo disi site, as_stale bayat
   satir; as_ctor_new (tabloda), as_caller (kurucuyu cagirir, kendisi site degil) ve prelude ornegi sessiz. */
static void *ATSLIB_056_prelude__array_ptr_alloc__1__1(unsigned long n) { return malloc(n); }
void *as_ctor_new(unsigned long n) { return ATSLIB_056_prelude__array_ptr_alloc__1__1(n); }
void *as_rogue(unsigned long n) { return calloc(1, n); }
void *as_caller(void) { return as_ctor_new(8); }
