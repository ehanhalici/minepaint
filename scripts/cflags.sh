#!/usr/bin/env bash
# scripts/cflags.sh: `source scripts/cflags.sh` doldurur
#   MP_SYSFLAGS   cmake/c_sysflags.txt'nin parcalari (-D... ve `-include X` ciftleri; TEK liste)
# Bu dosya yalniz okur; liste cmake/c_sysflags.txt'tedir (CMakeLists.txt ve scripts/cflags.py de onu okur).
_mp_cf_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
mapfile -t MP_SYSFLAGS < <(grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$_mp_cf_root/cmake/c_sysflags.txt")
unset _mp_cf_root
