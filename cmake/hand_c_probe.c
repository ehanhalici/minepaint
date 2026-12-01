/* cmake/hand_c_probe.c
   G30 -Werror sondasi: elle yazilmis C'nin uretilen birimlere giren kismi (src/sys/cprelude.h -include; onun ice
   aldigi x11/event.cats, x11/xi2_raw.cats, window/driver.cats; _ATS_CCOMP_PRELUDE_USER_ = sys/checked_int.cats)
   uygulama bayraklari + -Werror -Wconversion -Wsign-conversion -Wfloat-conversion ile derlenir (CMakeLists.txt
   minepaint_hand_c_probe hedefi; scripts/verify.sh). ATS calisma zamani ve prelude CATS basliklari (patsopt'un
   urettigi C ile gelen, projenin yazmadigi kod) yalniz burada uyarisiz tutulur; uretilen C'nin kendi uyari siniflari
   G30'dadir. Birim hicbir sey tanimlamaz, yalniz derlenir (ikiliye baglanmaz). */
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Weverything"
#include "pats_ccomp_config.h"
#include "pats_ccomp_basics.h"
#include "pats_ccomp_typedefs.h"
#include "pats_ccomp_instrset.h"
#include "pats_ccomp_memalloc.h"
#include "pats_ccomp_memalloca.h"
#include "pats_ccomp_exception.h"
#include "prelude/CATS/basics.cats"
#include "prelude/CATS/integer.cats"
#include "prelude/CATS/pointer.cats"
#include "prelude/CATS/integer_long.cats"
#include "prelude/CATS/integer_size.cats"
#include "prelude/CATS/integer_short.cats"
#include "prelude/CATS/bool.cats"
#include "prelude/CATS/char.cats"
#include "prelude/CATS/float.cats"
#include "prelude/CATS/integer_ptr.cats"
#include "prelude/CATS/integer_fixed.cats"
#include "prelude/CATS/memory.cats"
#include "prelude/CATS/string.cats"
#include "prelude/CATS/strptr.cats"
#include "prelude/CATS/fprintf.cats"
#include "prelude/CATS/filebas.cats"
#include "prelude/CATS/list.cats"
#include "prelude/CATS/option.cats"
#include "prelude/CATS/array.cats"
#include "prelude/CATS/arrayptr.cats"
#include "prelude/CATS/arrayref.cats"
#include "prelude/CATS/matrix.cats"
#include "prelude/CATS/matrixptr.cats"
#pragma clang diagnostic pop
#include "sys/checked_int.cats"
int mp_hand_c_probe(void);
int mp_hand_c_probe(void) { return 0; }
