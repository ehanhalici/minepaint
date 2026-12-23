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
# Dagitilabilir ikili: derleyen makineye degil, islemci tabanina (cmake/c_sysflags.txt -mfma: x86-64-v3) gore.
string(REPLACE "-march=native" "-march=x86-64-v3" CMAKE_C_FLAGS_RELEASE "${CMAKE_C_FLAGS_RELEASE}")
if(NOT CMAKE_C_FLAGS_RELEASE MATCHES "-march=x86-64-v3")
  message(FATAL_ERROR "musl: CMAKE_C_FLAGS_RELEASE içinde -march=native bulunamadı")
endif()
# project() derleyici denemesi baglama yapmaz (baslangic nesneleri yalniz asil hedefe verilir).
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)

set(_l "${MINEPAINT_SYSROOT}/lib")
set(MINEPAINT_MUSL_LINK_OPTIONS -static -nostdlib -fuse-ld=lld "${_l}/crt1.o" "${_l}/crti.o")
# Sira: kullanan once (statik arsivler); libc.a ve libgcc.a en sonda, ardindan crtn.o.
set(MINEPAINT_X_STATIC "${_l}/libXi.a" "${_l}/libXext.a" "${_l}/libXfixes.a" "${_l}/libX11.a" "${_l}/libxcb.a" "${_l}/libXau.a"
    "${_l}/libXdmcp.a" "${_l}/libc.a" "${MINEPAINT_LIBGCC}" "${_l}/crtn.o")
