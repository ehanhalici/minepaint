# cmake/musl-static.cmake: MINEPAINT_MUSL=ON ayarlari (CMakeLists.txt C bayraklarini kurduktan sonra, project()'ten once
# alir). Cikti: musl'e statik bagli tek ikili; NEEDED yok. Ortam musl.nix kabugundan gelir: MINEPAINT_SYSROOT (musl +
# statik X kutuphaneleri: include/, lib/), MINEPAINT_CLANG_RESOURCE_DIR, MINEPAINT_LIBGCC (derleyici calisma zamani).
if(NOT MINEPAINT_BACKEND STREQUAL "cpu")
  message(FATAL_ERROR "MINEPAINT_MUSL=ON yalnız MINEPAINT_BACKEND=cpu ile: libGL (GPU sürücüsü) statik bağlanamaz")
endif()
foreach(_v MINEPAINT_SYSROOT MINEPAINT_CLANG_RESOURCE_DIR MINEPAINT_LIBGCC)
  if("$ENV{${_v}}" STREQUAL "")
    message(FATAL_ERROR "${_v} tanımlı değil: nix-shell musl.nix içinde derleyin (bash compile.sh -r musl)")
  endif()
  set(${_v} "$ENV{${_v}}")
endforeach()

# Baslik ve kutuphane yalniz MINEPAINT_SYSROOT'tan: ev sahibinin glibc'si arama yolunda degildir.
string(PREPEND CMAKE_C_FLAGS "--target=x86_64-unknown-linux-musl -resource-dir ${MINEPAINT_CLANG_RESOURCE_DIR} -nostdlibinc -isystem ${MINEPAINT_SYSROOT}/include ")
# project() derleyici denemesi baglama yapmaz (baslangic nesneleri yalniz asil hedefe verilir).
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)

set(_l "${MINEPAINT_SYSROOT}/lib")
set(MINEPAINT_MUSL_LINK_OPTIONS -static -nostdlib -fuse-ld=lld "${_l}/crt1.o" "${_l}/crti.o")
# Sira: kullanan once (statik arsivler); libc.a ve libgcc.a en sonda, ardindan crtn.o.
set(MINEPAINT_STATIC_LIBS "")
if(MINEPAINT_WIN STREQUAL "x11")
  list(APPEND MINEPAINT_STATIC_LIBS "${_l}/libXi.a" "${_l}/libXext.a" "${_l}/libXfixes.a" "${_l}/libX11.a" "${_l}/libxcb.a" "${_l}/libXau.a"
       "${_l}/libXdmcp.a")
elseif(EXISTS "${MINEPAINT_SYSROOT}/include/X11" OR EXISTS "${_l}/libX11.a")
  message(FATAL_ERROR "MINEPAINT_WINDOW=${MINEPAINT_WINDOW}: sysroot'ta X kütüphanesi var; nix-shell musl.nix --argstr window ${MINEPAINT_WINDOW}")
endif()
list(APPEND MINEPAINT_STATIC_LIBS "${_l}/libc.a" "${MINEPAINT_LIBGCC}" "${_l}/crtn.o")
