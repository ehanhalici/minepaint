# cmake/ATSCompile.cmake
# G30 cift asamali ATS derlemesi: hicbir ATS birimi tip denetiminden gecmeden C'ye cevrilmez.
#   1. asama: her .sats ve her .dats icin `patsopt -tc` -> damga dosyasi (<ikili>/ats_tc/*.tc).
#   2. asama: `patsopt -o <ad>_dats.c -d <kaynak>`; DEPENDS hem kendi .dats damgasini hem butun .sats
#      damgalarini icerir, yani tip denetimi kirmiziysa C uretimi hic calismaz.
# patsopt ayni calisma dizininden (kaynak koku) ve goreli yolla cagrilir: #dynload "src/..." yollari
# (src/main.dats) -d argumaniyla birebir eslesmelidir.
# Not: .hats dosyalari tek basina burada denetlenmez (include edenlerle birlikte denetlenir);
# tek basina denetim scripts/verify.sh'tadir.

if(NOT DEFINED PATSHOME OR "${PATSHOME}" STREQUAL "")
  message(FATAL_ERROR "ATSCompile.cmake: PATSHOME tanimli degil")
endif()

find_program(ATS_PATSOPT patsopt REQUIRED)

set(ATS_INCLUDE_FLAGS
  -IATS ${CMAKE_SOURCE_DIR}/src
  -IATS ${CMAKE_SOURCE_DIR}/src/draw_engine
  -IATS ${CMAKE_SOURCE_DIR}/src/gfx_${MINEPAINT_BACKEND}
  -IATS ${CMAKE_SOURCE_DIR}/src/win_${MINEPAINT_WIN}
  -IATS ${CMAKE_SOURCE_DIR}/src/surf_${MINEPAINT_SURF}
  -IATS ${PATSHOME}
  -IATS ${PATSHOME}/share)

set(ATS_TC_DIR "${CMAKE_CURRENT_BINARY_DIR}/ats_tc")
file(MAKE_DIRECTORY "${ATS_TC_DIR}")

# Ortak patsopt -tc kurali. MODE: -s (.sats) ya da -d (.dats). OUT_STAMP: uretilen damga yolu.
function(ats_typecheck OUT_STAMP MODE SRC_FILE)
  file(RELATIVE_PATH _rel "${CMAKE_SOURCE_DIR}" "${SRC_FILE}")
  string(MAKE_C_IDENTIFIER "${_rel}" _id)
  set(_stamp "${ATS_TC_DIR}/${_id}.tc")
  add_custom_command(
    OUTPUT ${_stamp}
    COMMAND ${ATS_PATSOPT} -tc ${ATS_INCLUDE_FLAGS} ${MODE} ${_rel}
    COMMAND ${CMAKE_COMMAND} -E touch ${_stamp}
    WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
    DEPENDS ${SRC_FILE} ${ARGN}
    COMMENT "[ATS -tc] ${_rel}"
    VERBATIM)
  set(${OUT_STAMP} ${_stamp} PARENT_SCOPE)
endfunction()

# Butun .sats yuzlerini denetler; damga listesini OUT_STAMPS'e yazar.
function(ats_typecheck_sats OUT_STAMPS)
  set(_stamps "")
  foreach(_sats IN LISTS ARGN)
    ats_typecheck(_st -s ${_sats} ${ATS_HEADERS})
    list(APPEND _stamps ${_st})
  endforeach()
  set(${OUT_STAMPS} ${_stamps} PARENT_SCOPE)
endfunction()

# .dats -> -tc damgasi -> <ad>_dats.c. SATS_STAMPS: ats_typecheck_sats ciktisi. OUT_C: uretilen C yolu.
function(ats_compile_dats OUT_C DATS_FILE SATS_STAMPS)
  get_filename_component(_base ${DATS_FILE} NAME_WE)
  file(RELATIVE_PATH _rel "${CMAKE_SOURCE_DIR}" "${DATS_FILE}")
  ats_typecheck(_tc -d ${DATS_FILE} ${ATS_HEADERS})
  set(_c "${CMAKE_CURRENT_BINARY_DIR}/${_base}_dats.c")
  add_custom_command(
    OUTPUT ${_c}
    COMMAND ${ATS_PATSOPT} --debug --debug2 ${ATS_INCLUDE_FLAGS} -o ${_c} -d ${_rel}
    WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
    DEPENDS ${DATS_FILE} ${ATS_HEADERS} ${_tc} ${SATS_STAMPS}
    COMMENT "[ATS] ${_rel} -> ${_base}_dats.c"
    VERBATIM)
  set(${OUT_C} ${_c} PARENT_SCOPE)
endfunction()
