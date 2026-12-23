cmake_minimum_required(VERSION 3.16)

if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
  set(CMAKE_BUILD_TYPE Debug CACHE STRING "Debug veya Release" FORCE)
endif()

find_program(MINEPAINT_CLANG clang REQUIRED)
set(CMAKE_C_COMPILER "${MINEPAINT_CLANG}" CACHE FILEPATH "clang" FORCE)
set(CMAKE_EXE_LINKER_FLAGS "" CACHE STRING "" FORCE)
# Cizim arka ucu (derleme zamani secimi; calisma zamaninda dal yok): src/gfx_<arka uc> derlenir, oteki dizin derlenmez.
set(MINEPAINT_BACKEND "gl" CACHE STRING "Cizim arka ucu: gl (OpenGL), dx (Direct3D 11; Windows) ya da cpu (surucusuz)")
set_property(CACHE MINEPAINT_BACKEND PROPERTY STRINGS gl cpu dx)
if(NOT MINEPAINT_BACKEND MATCHES "^(gl|cpu|dx)$")
  message(FATAL_ERROR "MINEPAINT_BACKEND=${MINEPAINT_BACKEND}: gl, cpu ya da dx olmalı")
endif()
# Pencere arka ucu (derleme zamani secimi, cizimden bagimsiz): src/win_<ad> ve src/surf_<cizim>_<ad> derlenir, oteki
# pencere dizinleri derlenmez. Yeni bir pencere sistemi buraya bir ad, scripts/cflags.{sh,py}'ye bir satir ekler.
set(MINEPAINT_WINDOW "x11" CACHE STRING "Pencere arka ucu: x11 (Xlib), wayland (kutuphanesiz) ya da win32 (Windows)")
set_property(CACHE MINEPAINT_WINDOW PROPERTY STRINGS x11 wayland win32)
set(_os posix)
if(MINEPAINT_WINDOW STREQUAL "x11")
  set(MINEPAINT_WIN "x11")
elseif(MINEPAINT_WINDOW STREQUAL "wayland")
  set(MINEPAINT_WIN "wl")
elseif(MINEPAINT_WINDOW STREQUAL "win32")
  set(MINEPAINT_WIN "win32")
  set(_os win)
else()
  message(FATAL_ERROR "MINEPAINT_WINDOW=${MINEPAINT_WINDOW}: x11, wayland ya da win32 olmalı")
endif()
set(MINEPAINT_SURF "${MINEPAINT_BACKEND}_${MINEPAINT_WIN}")
if(NOT IS_DIRECTORY "${CMAKE_SOURCE_DIR}/src/surf_${MINEPAINT_SURF}")
  message(FATAL_ERROR "MINEPAINT_BACKEND=${MINEPAINT_BACKEND} ile MINEPAINT_WINDOW=${MINEPAINT_WINDOW} birlikte desteklenmiyor (src/surf_${MINEPAINT_SURF} yok)")
endif()
# Isletim sistemi arka ucu: src/os_<ad> (saat, uyku, ayar dosyalari, gunluk). Pencere sistemi onu belirler (win32 -> win,
# otekiler posix); yeni bir isletim sistemi kendi dizinini ve cmake/c_sysflags_<ad>.txt'ini getirir.
set(MINEPAINT_OS "${_os}" CACHE STRING "Isletim sistemi arka ucu: posix ya da win")
set_property(CACHE MINEPAINT_OS PROPERTY STRINGS posix win)
if(NOT MINEPAINT_OS STREQUAL "${_os}")
  message(FATAL_ERROR "MINEPAINT_OS=${MINEPAINT_OS}: MINEPAINT_WINDOW=${MINEPAINT_WINDOW} icin ${_os} olmalı")
endif()
# Sistem basliklari ve ozellik makrolari (_XOPEN_SOURCE, -include <baslik>): TEK liste cmake/c_sysflags.txt +
# _<os>.txt + _<cizim>.txt + _<pencere>.txt + _<cizim>_<pencere>.txt (scripts/cflags.sh ve cflags.py de onlari okur; -DATS_MEMALLOC_LIBC dahil).
set(MINEPAINT_SYSFLAGS_FILES "${CMAKE_SOURCE_DIR}/cmake/c_sysflags.txt" "${CMAKE_SOURCE_DIR}/cmake/c_sysflags_${MINEPAINT_OS}.txt" "${CMAKE_SOURCE_DIR}/cmake/c_sysflags_${MINEPAINT_BACKEND}.txt"
  "${CMAKE_SOURCE_DIR}/cmake/c_sysflags_${MINEPAINT_WIN}.txt" "${CMAKE_SOURCE_DIR}/cmake/c_sysflags_${MINEPAINT_SURF}.txt")
set(MINEPAINT_SYSFLAGS_LIST "")
foreach(_f IN LISTS MINEPAINT_SYSFLAGS_FILES)
  file(STRINGS "${_f}" _lines REGEX "^[^#]")
  list(APPEND MINEPAINT_SYSFLAGS_LIST ${_lines})
endforeach()
list(FILTER MINEPAINT_SYSFLAGS_LIST EXCLUDE REGEX "^[ \t]*$")
string(REPLACE ";" " " MINEPAINT_SYSFLAGS "${MINEPAINT_SYSFLAGS_LIST}")
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS ${MINEPAINT_SYSFLAGS_FILES})
set(CMAKE_C_FLAGS "-Wall -Wextra -Wshadow -pedantic -I${CMAKE_SOURCE_DIR}/src ${MINEPAINT_SYSFLAGS} -U_FORTIFY_SOURCE" CACHE STRING "" FORCE)
set(CMAKE_C_FLAGS_DEBUG "-O0 -g -march=native" CACHE STRING "" FORCE)
set(CMAKE_C_FLAGS_RELEASE "-O3 -flto=thin -march=native -funroll-loops -fomit-frame-pointer -fvectorize -fslp-vectorize -DNDEBUG" CACHE STRING "" FORCE)
# Hedef islemci (compile.sh -march=<ad>): yukaridaki -march=native'in yerine gecer; her arka uc, musl, Debug ve Release.
set(MINEPAINT_MARCH "native" CACHE STRING "clang -march degeri: native, x86-64-v3, znver4, ...")
include("${CMAKE_SOURCE_DIR}/cmake/march.cmake")
# musl'e statik tek ikili (yalniz CPU arka ucu): yukaridaki bayraklari musl icin degistirir; ayarlar ve gerekceler
# cmake/musl-static.cmake, ortam musl.nix.
option(MINEPAINT_MUSL "musl ile statik tek ikili (MINEPAINT_BACKEND=cpu ister)" OFF)
if(MINEPAINT_MUSL)
  include("${CMAKE_SOURCE_DIR}/cmake/musl-static.cmake")
elseif(MINEPAINT_OS STREQUAL "win")
  include("${CMAKE_SOURCE_DIR}/cmake/windows.cmake")
endif()

project(minepaint C)

set(CMAKE_C_STANDARD 99)

set(PATSHOME $ENV{PATSHOME})
if("${PATSHOME}" STREQUAL "")
  message(FATAL_ERROR "HATA: PATSHOME ortam değişkeni bulunamadı. nix-shell içinde olduğunuzdan emin olun.")
endif()

# ATS calisma zamani basliklari; Windows'ta size_t'si duzeltilmis esi (windows.nix atsLlp64) onun YERINE gecer.
set(ATS_RUNTIME_DIR "${PATSHOME}/ccomp/runtime")
if(MINEPAINT_OS STREQUAL "win")
  set(ATS_RUNTIME_DIR "${MINEPAINT_ATS_LLP64}")
endif()
include_directories("${PATSHOME}" "${ATS_RUNTIME_DIR}")

if(MINEPAINT_MUSL OR NOT MINEPAINT_WIN STREQUAL "x11")
  # musl: yollar tek dizindedir (MINEPAINT_SYSROOT), ev sahibinin X11'i aranmaz. Wayland: X kutuphanesi baglanmaz.
  set(X11_LIBRARIES "")
  set(X11_Xi_LIB "")
  set(X11_Xi_FOUND TRUE)
  set(X11_INCLUDE_DIR "")
  set(X11_Xi_INCLUDE_PATH "")
  set(X11_Xfixes_INCLUDE_PATH "")
else()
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
endif()

if(MINEPAINT_OS STREQUAL "win")
  # Windows: kitapliklar cmake/windows.cmake'tedir.
  set(OPENGL_LIBRARIES "")
  set(OPENGL_INCLUDE_DIR "")
elseif(MINEPAINT_BACKEND STREQUAL "gl" AND NOT MINEPAINT_WIN STREQUAL "x11")
  # Wayland + GL: baglam EGL'den, tamponlar GBM'den (src/surf_gl_wl). libGL GLX'i, o da X kutuphanelerini cekerdi: yalniz
  # libOpenGL (GLX'siz) baglanir.
  set(OPENGL_INCLUDE_DIR "")
  set(OPENGL_LIBRARIES "")
  foreach(_name OpenGL EGL gbm)
    find_library(MINEPAINT_LIB_${_name} NAMES ${_name})
    if(NOT MINEPAINT_LIB_${_name})
      message(FATAL_ERROR "lib${_name} bulunamadı: MINEPAINT_BACKEND=gl ile MINEPAINT_WINDOW=${MINEPAINT_WINDOW} için gerekli (nix-shell)")
    endif()
    list(APPEND OPENGL_LIBRARIES "${MINEPAINT_LIB_${_name}}")
  endforeach()
elseif(MINEPAINT_BACKEND STREQUAL "gl")
  set(OpenGL_GL_PREFERENCE LEGACY)
  find_package(OpenGL REQUIRED)
  if(OPENGL_gl_LIBRARY MATCHES "libOpenGL")
    get_filename_component(_gl_dir "${OPENGL_gl_LIBRARY}" DIRECTORY)
    if(EXISTS "${_gl_dir}/libGL.so")
      set(OPENGL_gl_LIBRARY "${_gl_dir}/libGL.so")
      set(OPENGL_LIBRARIES "${_gl_dir}/libGL.so")
    endif()
  endif()
else()
  set(OPENGL_LIBRARIES "")
  set(OPENGL_INCLUDE_DIR "")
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
file(GLOB_RECURSE ATS_HEADERS CONFIGURE_DEPENDS "${CMAKE_SOURCE_DIR}/src/*.sats" "${CMAKE_SOURCE_DIR}/src/*.hats" "${CMAKE_SOURCE_DIR}/src/*.cats")
# Secilmeyen arka uclarin dizinleri (scripts/cflags.sh mp_src_files ile ayni secim).
file(GLOB _backend_dirs RELATIVE "${CMAKE_SOURCE_DIR}/src" "${CMAKE_SOURCE_DIR}/src/gfx_*" "${CMAKE_SOURCE_DIR}/src/win_*" "${CMAKE_SOURCE_DIR}/src/surf_*" "${CMAKE_SOURCE_DIR}/src/os_*")
list(REMOVE_ITEM _backend_dirs "gfx_${MINEPAINT_BACKEND}" "win_${MINEPAINT_WIN}" "surf_${MINEPAINT_SURF}" "os_${MINEPAINT_OS}")
foreach(_other IN LISTS _backend_dirs)
  foreach(_list ATS_SOURCES ATS_SATS ATS_HEADERS)
    list(FILTER ${_list} EXCLUDE REGEX "/src/${_other}/")
  endforeach()
endforeach()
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
  # CPU arka ucunun piksel dongulari Debug'da da iyilestirilir: -O0'da bir kare 100 ms'yi asar (Release'te birkac ms) ve
  # pencere olaylara yarim saniye gec yanit verir. Sanitizer bayraklari bu birimlerde de gecerlidir.
  if(ATS_FILE MATCHES "/src/gfx_cpu/.*_pure\\.dats$")
    set_property(SOURCE ${C_OUT} APPEND PROPERTY COMPILE_OPTIONS "$<$<CONFIG:Debug>:-O2>")
  endif()
  list(APPEND GENERATED_C_SOURCES ${C_OUT})
endforeach()

# Ayirici: ATS calisma zamaninin libc ayiricisi (cmake/c_sysflags.txt -DATS_MEMALLOC_LIBC;
# $PATSHOME/ccomp/runtime/pats_ccomp_memalloc_libc.h). src/ altinda elle yazilmis C YOKTUR: yalniz patsopt ciktisi
# derlenir. Sizinti denetimi LeakSanitizer'dir (MINEPAINT_LSAN, asagida); "dongude tahsis yok" ise
# scripts/check_tailcall.py T006'nin cagri cizgesi kanitidir.
add_executable(minepaint ${GENERATED_C_SOURCES})
# G20: kanitli int ilkelleri (sys/bounded_int.hats) prelude'un atspre_g0int_*_int32 C islevlerine, kanitli kayan bolme
# (sys/nzfloat.dats) atspre_g0float_div_*'a dogrudan baglanir; baglama kapisi YOKTUR. Kanitsiz prelude int/kayan
# bolme islemi uretilen C'de bulunmamali: tek kapi scripts/check_tailcall.py T003/T004'tur.
# (-I src ve cmake/c_sysflags.txt CMAKE_C_FLAGS'tedir.)

# G30: uretilen C (patsopt ciktisi) -Werror ALMAZ: patsopt'un kod bicimi -Wunused-label, -Wstrict-prototypes,
# -Wunused-parameter, -Wunused-function, -Wpedantic (ayni tipe yapi cast'i) ve prelude CATS
# -Wunused-but-set-variable/-Wzero-length-array uyarilari uretir. src/ altinda elle yazilmis C kalmadigi icin -Werror'lu
# birim yoktur.

# G30 sanitizer yapilandirmalari (varsayilan KAPALI).
#  MINEPAINT_SANITIZERS=ON: ASan (LeakSanitizer dahil) + UBSan, -fno-sanitize-recover=all. Bu arac zincirinde ve Mesa
#    surucusuyle ikili Xvfb uzerinde pencere acar (scripts/verify.sh onu build-verify-asan'a derler ve
#    scripts/app_smoke.sh (e), (f2), (g) sizinti denetimini onunla yapar; ucuncu taraf kutuphane sizintilari
#    tests/lsan.supp). Bagimsiz testler (tests/alloc: `cmake --build <dizin> --target alloc_tests`) ve GL'siz kod
#    yollari icin de kullanilir.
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

# Bellek testleri (tests/alloc/run.sh): ayni bayraklar + ASan/LeakSanitizer (+ secili ek sanitizer). verify.sh de kosar;
# elle: `cmake --build <dizin> --target alloc_tests`.
string(REPLACE ";" " " _alloc_test_san "${MINEPAINT_SANITIZE_FLAGS}")
add_custom_target(alloc_tests
  COMMAND ${CMAKE_COMMAND} -E env "ALLOC_TEST_SANITIZE=${_alloc_test_san}" bash ${CMAKE_SOURCE_DIR}/tests/alloc/run.sh
  WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
  USES_TERMINAL
  VERBATIM)
# G27 calisma zamani durma/sinir testleri (tests/runtime, scripts/negative_tests.sh --runtime): uygulama ile ayni
# bayraklar (ATS libc ayiricisi) + secili sanitizer. Elle:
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

# libm baglanmaz: uygulamanin kullandigi matematik islevleri sys/fmath.dats ATS gerceklemeleridir (fma/sqrt
# derleyici yerlesigi).
if(MINEPAINT_MUSL)
  target_link_options(minepaint PRIVATE ${MINEPAINT_MUSL_LINK_OPTIONS})
  target_link_libraries(minepaint ${MINEPAINT_STATIC_LIBS})
elseif(MINEPAINT_OS STREQUAL "win")
  target_link_options(minepaint PRIVATE ${MINEPAINT_WINDOWS_LINK_OPTIONS})
  target_link_libraries(minepaint ${MINEPAINT_WINDOWS_LIBS})
else()
  target_link_libraries(minepaint ${X11_LIBRARIES} ${X11_Xi_LIB} ${OPENGL_LIBRARIES})
endif()

if(CMAKE_BUILD_TYPE STREQUAL "Release")
  target_link_options(minepaint PRIVATE -flto=thin -fuse-ld=lld)
endif()
