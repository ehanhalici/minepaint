cmake_minimum_required(VERSION 3.16)

if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
  set(CMAKE_BUILD_TYPE Debug CACHE STRING "Debug veya Release" FORCE)
endif()

find_program(MINEPAINT_CLANG clang REQUIRED)
set(CMAKE_C_COMPILER "${MINEPAINT_CLANG}" CACHE FILEPATH "clang" FORCE)
set(CMAKE_EXE_LINKER_FLAGS "" CACHE STRING "" FORCE)
# Sistem basliklari ve ozellik makrolari (_GNU_SOURCE, GL_GLEXT_PROTOTYPES, -include <baslik>): TEK liste
# cmake/c_sysflags.txt (scripts/cflags.sh ve cflags.py de onu okur); cprelude.h'den ONCE -include edilir.
file(STRINGS "${CMAKE_SOURCE_DIR}/cmake/c_sysflags.txt" MINEPAINT_SYSFLAGS_LIST REGEX "^[^#]")
list(FILTER MINEPAINT_SYSFLAGS_LIST EXCLUDE REGEX "^[ \t]*$")
string(REPLACE ";" " " MINEPAINT_SYSFLAGS "${MINEPAINT_SYSFLAGS_LIST}")
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${CMAKE_SOURCE_DIR}/cmake/c_sysflags.txt")
set(CMAKE_C_FLAGS "-Wall -Wextra -Wshadow -pedantic -I${CMAKE_SOURCE_DIR}/src ${MINEPAINT_SYSFLAGS} -include ${CMAKE_SOURCE_DIR}/src/sys/cprelude.h -U_FORTIFY_SOURCE" CACHE STRING "" FORCE)
set(CMAKE_C_FLAGS_DEBUG "-O0 -g" CACHE STRING "" FORCE)
set(CMAKE_C_FLAGS_RELEASE "-O3 -flto=thin -march=native -funroll-loops -fomit-frame-pointer -fvectorize -fslp-vectorize -DNDEBUG" CACHE STRING "" FORCE)

project(minepaint C)

set(CMAKE_C_STANDARD 99)

set(PATSHOME $ENV{PATSHOME})
if("${PATSHOME}" STREQUAL "")
  message(FATAL_ERROR "HATA: PATSHOME ortam değişkeni bulunamadı. nix-shell içinde olduğunuzdan emin olun.")
endif()

include_directories("${PATSHOME}" "${PATSHOME}/ccomp/runtime")

find_package(X11 REQUIRED)
if(NOT X11_Xi_FOUND OR NOT EXISTS "${X11_Xi_LIB}")
  file(GLOB _CANDIDATES "/nix/store/*libxi*/lib/libXi.so")
  foreach(_cand IN LISTS _CANDIDATES)
    execute_process(COMMAND file -b -L ${_cand} OUTPUT_VARIABLE _cand_type)
    if(_cand_type MATCHES "x86-64")
      set(X11_Xi_LIB "${_cand}" CACHE FILEPATH "libXi" FORCE)
      break()
    endif()
  endforeach()
  file(GLOB _INC_CANDIDATES "/nix/store/*libxi*-dev/include")
  find_path(X11_Xi_INCLUDE_PATH NAMES X11/extensions/XInput2.h PATHS ${X11_INCLUDE_DIR} ${_INC_CANDIDATES})
endif()
file(GLOB _XFIXES_INC_HINTS "/nix/store/*libxfixes*-dev/include")
find_path(X11_Xfixes_INCLUDE_PATH NAMES X11/extensions/Xfixes.h PATHS ${X11_INCLUDE_DIR} ${_XFIXES_INC_HINTS})

set(OpenGL_GL_PREFERENCE LEGACY)
find_package(OpenGL REQUIRED)
if(OPENGL_gl_LIBRARY MATCHES "libOpenGL")
  get_filename_component(_gl_dir "${OPENGL_gl_LIBRARY}" DIRECTORY)
  if(EXISTS "${_gl_dir}/libGL.so")
    set(OPENGL_gl_LIBRARY "${_gl_dir}/libGL.so")
    set(OPENGL_LIBRARIES "${_gl_dir}/libGL.so")
  endif()
endif()

include_directories(
  ${X11_INCLUDE_DIR}
  ${X11_Xi_INCLUDE_PATH}
  ${X11_Xfixes_INCLUDE_PATH}
  ${OPENGL_INCLUDE_DIR}
  ${CMAKE_CURRENT_SOURCE_DIR}/src/draw_engine
)

file(GLOB_RECURSE ATS_SOURCES CONFIGURE_DEPENDS "${CMAKE_SOURCE_DIR}/src/*.dats")
list(SORT ATS_SOURCES)
file(GLOB_RECURSE ATS_SATS CONFIGURE_DEPENDS "${CMAKE_SOURCE_DIR}/src/*.sats")
list(SORT ATS_SATS)
file(GLOB_RECURSE ATS_HEADERS CONFIGURE_DEPENDS "${CMAKE_SOURCE_DIR}/src/*.sats" "${CMAKE_SOURCE_DIR}/src/*.hats" "${CMAKE_SOURCE_DIR}/src/*.cats" "${CMAKE_SOURCE_DIR}/src/sys/cprelude.h")
if(NOT ATS_SOURCES)
  message(FATAL_ERROR "src altında .dats bulunamadı")
endif()

# G30: once `patsopt -tc` (her .sats ve .dats; damga dosyalari), sonra C uretimi (cmake/ATSCompile.cmake).
include(${CMAKE_SOURCE_DIR}/cmake/ATSCompile.cmake)
ats_typecheck_sats(ATS_SATS_STAMPS ${ATS_SATS})

set(GENERATED_C_SOURCES "")
set(SEEN_BASE "")

foreach(ATS_FILE ${ATS_SOURCES})
  get_filename_component(BASE_NAME ${ATS_FILE} NAME_WE)
  if(BASE_NAME IN_LIST SEEN_BASE)
    message(FATAL_ERROR "Aynı ada sahip iki .dats var, C çıktısı çakışır: ${BASE_NAME}")
  endif()
  list(APPEND SEEN_BASE ${BASE_NAME})
  ats_compile_dats(C_OUT ${ATS_FILE} "${ATS_SATS_STAMPS}")
  list(APPEND GENERATED_C_SOURCES ${C_OUT})
endforeach()

# G25: ATS_MEMALLOC_USER. ATS_MALLOC/ATS_CALLOC/ATS_REALLOC/ATS_MFREE ve sys/libc.dats heap_new/heap_free
# tek sayan ayiriciya gider: src/sys/memalloc.c (tek C birimi; bildirimler cprelude.h). X11/GL tahsisleri
# bu ayiricinin disindadir. MINEPAINT_MEMCHECK=1 kapanista canli blok/bayt satirini yazar (sys/mem_io.sats).
set(MINEPAINT_ALLOC_C_SOURCES "${CMAKE_SOURCE_DIR}/src/sys/memalloc.c")

add_executable(minepaint ${GENERATED_C_SOURCES} ${MINEPAINT_ALLOC_C_SOURCES})
target_compile_definitions(minepaint PRIVATE ATS_MEMALLOC_USER)
# G20: kanitli int ilkelleri (sys/bounded_int.hats) prelude'un atspre_g0int_*_int32 C islevlerine, kanitli kayan bolme
# (sys/nzfloat.dats) atspre_g0float_div_*'a dogrudan baglanir; baglama kapisi YOKTUR. Kanitsiz prelude int/kayan
# bolme islemi uretilen C'de bulunmamali: tek kapi scripts/check_tailcall.py T003/T004'tur.
# (-I src, cmake/c_sysflags.txt ve -include src/sys/cprelude.h CMAKE_C_FLAGS'tedir; MP_NORETURN oradan gelir.)

# G30 -Werror: ELLE YAZILMIS C uyarisizdir ve uyari hatadir. memalloc.c dogrudan; uretilen birimlere giren elle
# yazilmis basliklar (cprelude.h, x11/*.cats) cmake/hand_c_probe.c sondasiyla
# (ATS calisma zamani/prelude basliklari orada susturulur). Ikisinde de ayrica -Wconversion -Wsign-conversion
# -Wfloat-conversion: elle yazilmis C'de ortuk daraltma ve float->int donusumu yoktur. Uretilen C (patsopt ciktisi)
# -Werror ALMAZ: patsopt'un kod bicimi -Wunused-label, -Wstrict-prototypes, -Wunused-parameter, -Wunused-function,
# -Wpedantic (ayni tipe yapi cast'i) ve prelude CATS -Wunused-but-set-variable/-Wzero-length-array uyarilari uretir.
set(MINEPAINT_HAND_C_WERROR -Werror -Wconversion -Wsign-conversion -Wfloat-conversion)
set_source_files_properties(${MINEPAINT_ALLOC_C_SOURCES} PROPERTIES COMPILE_OPTIONS "${MINEPAINT_HAND_C_WERROR}")
add_library(minepaint_hand_c_probe OBJECT "${CMAKE_SOURCE_DIR}/cmake/hand_c_probe.c")
target_compile_definitions(minepaint_hand_c_probe PRIVATE ATS_MEMALLOC_USER)
target_compile_options(minepaint_hand_c_probe PRIVATE ${MINEPAINT_HAND_C_WERROR})
add_dependencies(minepaint minepaint_hand_c_probe)

# G30 sanitizer yapilandirmalari (varsayilan KAPALI).
#  MINEPAINT_SANITIZERS=ON: ASan + UBSan, -fno-sanitize-recover=all. ASan altinda GLX sifir fbconfig dondurur,
#    yani uygulama pencere acamaz (`app_create` reddi). Bu yapilandirma bagimsiz testler (tests/alloc,
#    tests/runtime: `cmake --build <dizin> --target alloc_tests`) ve GL'siz kod yollari icindir.
#  MINEPAINT_UBSAN=ON: yalniz UBSan, -fno-sanitize-recover=all; gercek uygulamayla (GLX) calisir.
#    Ilk tanimsiz davranista surec durur; UBSAN_OPTIONS=print_stacktrace=1 yigin izi verir.
option(MINEPAINT_SANITIZERS "ASan+UBSan (yalniz bagimsiz testler / GL'siz yollar)" OFF)
option(MINEPAINT_UBSAN "Yalniz UBSan (gercek uygulamayla kullanilabilir)" OFF)
#  Her ikisinde `-fno-sanitize=function` vardir: ATS2 kapanis cagrisi (ATSfunclo_clo) kapanis govdesini
#  `int (*)(void *, ...)` gibi genel bir isaretciye cevirip cagirir; clang'in -fsanitize=function denetimi bunu
#  her kapanis cagrisinda durdurur (tests/alloc/balanced.dats ile goruldu). Bu ATS2 kod uretiminin kalibidir,
#  proje C'sinin degil; ABI'de zararsizdir ama C standardinda tanimsizdir. Gormek icin bayragi kaldirin.
set(MINEPAINT_SANITIZE_FLAGS "")
if(MINEPAINT_SANITIZERS)
  set(MINEPAINT_SANITIZE_FLAGS -fsanitize=address,undefined -fno-sanitize=function -fno-sanitize-recover=all -fno-omit-frame-pointer)
elseif(MINEPAINT_UBSAN)
  set(MINEPAINT_SANITIZE_FLAGS -fsanitize=undefined -fno-sanitize=function -fno-sanitize-recover=all -fno-omit-frame-pointer)
endif()
if(MINEPAINT_SANITIZE_FLAGS)
  target_compile_options(minepaint PRIVATE ${MINEPAINT_SANITIZE_FLAGS})
  target_link_options(minepaint PRIVATE ${MINEPAINT_SANITIZE_FLAGS})
endif()

# G25 ayirici testleri (tests/alloc/run.sh): ayni bayraklar + secili sanitizer. verify.sh'e baglanmadi
# (scripts/ bu dosyanin sahibi degil); elle: `cmake --build <dizin> --target alloc_tests`.
string(REPLACE ";" " " _alloc_test_san "${MINEPAINT_SANITIZE_FLAGS}")
add_custom_target(alloc_tests
  COMMAND ${CMAKE_COMMAND} -E env "ALLOC_TEST_SANITIZE=${_alloc_test_san}" bash ${CMAKE_SOURCE_DIR}/tests/alloc/run.sh
  WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
  USES_TERMINAL
  VERBATIM)
# G27 calisma zamani durma/sinir testleri (tests/runtime, scripts/negative_tests.sh --runtime): uygulama ile ayni
# ayirici (ATS_MEMALLOC_USER + memalloc.c) ve bayraklar + secili sanitizer. Elle:
# `cmake -B build-san -DMINEPAINT_SANITIZERS=ON && cmake --build build-san --target runtime_tests`.
add_custom_target(runtime_tests
  COMMAND ${CMAKE_COMMAND} -E env "RUNTIME_TEST_SANITIZE=${_alloc_test_san}" bash ${CMAKE_SOURCE_DIR}/scripts/negative_tests.sh --runtime
  WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
  USES_TERMINAL
  VERBATIM)

# Firca motoru altin testi (tests/engine/run.sh; verify.sh'te de kosar): saf motor + katalog + sys birimleri, GL/X11
# kutuphanesiz kaydedici surucu (tests/engine/engine_trace.c); dab izi tests/engine/golden.txt ile ayni olmali.
# Secili sanitizer ile: `cmake --build <dizin> --target engine_tests`.
add_custom_target(engine_tests
  COMMAND ${CMAKE_COMMAND} -E env "ENGINE_TEST_SANITIZE=${_alloc_test_san}" bash ${CMAKE_SOURCE_DIR}/tests/engine/run.sh
  WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
  USES_TERMINAL
  VERBATIM)
# Canvas GL iz testi (tests/canvas/run.sh; verify.sh'te de kosar): gercek canvas + motor birimleri, kaydedici GL
# (tests/canvas/gl_record.c, libGL yok); GL izi tests/canvas/golden.txt ile ayni olmali, dab tavani spesifikasyonu
# (tests/canvas/dab_limit.c). Secili sanitizer ile: `cmake --build <dizin> --target canvas_tests`.
add_custom_target(canvas_tests
  COMMAND ${CMAKE_COMMAND} -E env "CANVAS_TEST_SANITIZE=${_alloc_test_san}" bash ${CMAKE_SOURCE_DIR}/tests/canvas/run.sh
  WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
  USES_TERMINAL
  VERBATIM)
# ui testleri (tests/ui/run.sh; verify.sh'te de kosar): kenar cubugu GL izi (tum ui birimleri + ortak kaydedici GL
# tests/canvas/gl_record.c; libGL ve canvas birimi yok) tests/ui/golden.txt ile ayni olmali; GL'siz yerlesim testi
# (tests/ui/layout_test.dats + layout_main.c). Secili sanitizer ile: `cmake --build <dizin> --target ui_tests`.
add_custom_target(ui_tests
  COMMAND ${CMAKE_COMMAND} -E env "UI_TEST_SANITIZE=${_alloc_test_san}" bash ${CMAKE_SOURCE_DIR}/tests/ui/run.sh
  WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
  USES_TERMINAL
  VERBATIM)
# Olay dongusunun saf adimi icin basliksiz altin test (tests/app/run.sh; verify.sh'te de kosar): saf adim + girdi +
# XI2 saf kararlari + saf ui birimleri; X/GL/canvas/yorumlayici yok. `cmake --build <dizin> --target app_tests`.
add_custom_target(app_tests
  COMMAND ${CMAKE_COMMAND} -E env "APP_TEST_SANITIZE=${_alloc_test_san}" bash ${CMAKE_SOURCE_DIR}/tests/app/run.sh
  WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
  USES_TERMINAL
  VERBATIM)
# XI2 kalem yolu kosum takimi (scripts/xi2_tests.sh): gercek xi2/xi2_axis/input birimleri + sahte libX11/libXi
# (tests/x11/xi2_harness.c); X sunucusu gerekmez. Secili sanitizer ile: `cmake --build <dizin> --target xi2_tests`.
add_custom_target(xi2_tests
  COMMAND ${CMAKE_COMMAND} -E env "XI2_TEST_SANITIZE=${_alloc_test_san}" bash ${CMAKE_SOURCE_DIR}/scripts/xi2_tests.sh
  WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
  USES_TERMINAL
  VERBATIM)
# Oturum G/C hata enjeksiyonu (scripts/fault_tests.sh): gercek ikili Xvfb uzerinde, LD_PRELOAD shim
# (tests/fault/fault_shim.c). Xvfb/xdotool yoksa betik atlar.
add_custom_target(fault_tests
  COMMAND bash ${CMAKE_SOURCE_DIR}/scripts/fault_tests.sh $<TARGET_FILE:minepaint>
  DEPENDS minepaint
  WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
  USES_TERMINAL
  VERBATIM)

set(MINEPAINT_RPATH_DIRS "")
foreach(lib IN LISTS X11_LIBRARIES X11_Xi_LIB OPENGL_LIBRARIES)
  if(IS_ABSOLUTE "${lib}")
    get_filename_component(libdir "${lib}" DIRECTORY)
    list(APPEND MINEPAINT_RPATH_DIRS "${libdir}")
  endif()
endforeach()
list(REMOVE_DUPLICATES MINEPAINT_RPATH_DIRS)
foreach(dir IN LISTS MINEPAINT_RPATH_DIRS)
  target_link_options(minepaint PRIVATE "-Wl,-rpath,${dir}" "-Wl,--disable-new-dtags")
endforeach()

target_link_libraries(minepaint m ${X11_LIBRARIES} ${X11_Xi_LIB} ${OPENGL_LIBRARIES})

if(CMAKE_BUILD_TYPE STREQUAL "Release")
  target_link_options(minepaint PRIVATE -flto=thin -fuse-ld=lld)
endif()
