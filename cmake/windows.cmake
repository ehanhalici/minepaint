# cmake/windows.cmake: MINEPAINT_WINDOW=win32 ayarlari (CMakeLists.txt C bayraklarini kurduktan sonra, project()'ten once alir).
# Cikti: Windows 10+ x86-64 tek .exe (UCRT; yalniz sistem DLL'leri). Ortam windows.nix kabugundan gelir.
foreach(_v MINEPAINT_WINCC MINEPAINT_WIN_RESOURCE_DIR MINEPAINT_MINGW_INCLUDE MINEPAINT_MINGW_LIB MINEPAINT_DLLTOOL MINEPAINT_ATS_LLP64)
  if("$ENV{${_v}}" STREQUAL "")
    message(FATAL_ERROR "${_v} tanımlı değil: nix-shell windows.nix içinde derleyin (bash compile.sh -r dx win)")
  endif()
  set(${_v} "$ENV{${_v}}")
endforeach()
if(MINEPAINT_SANITIZERS)
  message(FATAL_ERROR "MINEPAINT_SANITIZERS=ON Windows hedefinde yok: ASan calisma zamani gcc/clang'in Windows dagitimiyla gelir")
endif()

# Sarmalanmamis clang: nixpkgs sarmalayicisi ev sahibinin glibc basliklarini ekler. Basliklar yalniz MinGW'den gelir.
set(CMAKE_C_COMPILER "${MINEPAINT_WINCC}" CACHE FILEPATH "clang" FORCE)
string(PREPEND CMAKE_C_FLAGS "--target=x86_64-w64-mingw32 -resource-dir ${MINEPAINT_WIN_RESOURCE_DIR} -nostdlibinc -isystem ${MINEPAINT_MINGW_INCLUDE} -I${MINEPAINT_ATS_LLP64} ")
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)

set(_chk "${CMAKE_BINARY_DIR}/libchkstk.a")
execute_process(COMMAND "${MINEPAINT_DLLTOOL}" -m i386:x86-64 -d "${CMAKE_SOURCE_DIR}/cmake/windows_chkstk.def" -l "${_chk}" RESULT_VARIABLE _rc)
if(NOT _rc EQUAL 0)
  message(FATAL_ERROR "llvm-dlltool ${_chk} üretemedi")
endif()
set(CMAKE_EXECUTABLE_SUFFIX ".exe")
# Pencere programi: konsol acilmaz. main'i MinGW'nin WinMainCRTStartup'i cagirir.
set(MINEPAINT_WINDOWS_LINK_OPTIONS -nostdlib -fuse-ld=lld -Wl,--subsystem,windows "${MINEPAINT_MINGW_LIB}/crt2.o")
set(MINEPAINT_WINDOWS_LIBS -L${MINEPAINT_MINGW_LIB} -lmingw32 -lmingwex -lucrt "${_chk}" -lkernel32 -luser32 -lgdi32)
if(MINEPAINT_BACKEND STREQUAL "dx")
  list(APPEND MINEPAINT_WINDOWS_LIBS -ld3d11 -ldxgi -ld3dcompiler_47 -ldxguid)
endif()
