# cmake/march.cmake: MINEPAINT_MARCH degerini sinar ve CMAKE_C_FLAGS_{DEBUG,RELEASE} icindeki -march=native'in yerine koyar.
# Bayrak satirlari CMakeLists.txt'te duz metin kalir (scripts/check_tailcall.py T008 onlari okur ve ayni degisimi yapar).
if(NOT MINEPAINT_MARCH MATCHES "^[A-Za-z0-9._-]+$")
  message(FATAL_ERROR "MINEPAINT_MARCH=${MINEPAINT_MARCH}: geçersiz işlemci adı")
endif()
execute_process(COMMAND "${CMAKE_C_COMPILER}" "-march=${MINEPAINT_MARCH}" -dM -E -x c /dev/null
                RESULT_VARIABLE _rc OUTPUT_VARIABLE _macros ERROR_VARIABLE _err)
if(NOT _rc EQUAL 0)
  message(FATAL_ERROR "-march=${MINEPAINT_MARCH}: clang kabul etmedi\n${_err}")
endif()
# Taban x86-64-v3 (SKILL.md "Hedef islemci tabani"): -mfma her derlemede vardir, daha dusuk hedef eski islemcide calismaz.
if(NOT (_macros MATCHES "__AVX2__" AND _macros MATCHES "__FMA__" AND _macros MATCHES "__BMI2__"))
  message(WARNING "-march=${MINEPAINT_MARCH} x86-64-v3 tabanının altında: ikili yine de FMA'lı işlemci ister (cmake/c_sysflags.txt -mfma)")
endif()
foreach(_c DEBUG RELEASE)
  string(REPLACE "-march=native" "-march=${MINEPAINT_MARCH}" CMAKE_C_FLAGS_${_c} "${CMAKE_C_FLAGS_${_c}}")
endforeach()
