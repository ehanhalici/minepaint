# Windows (x86-64) derleme ve sinama ortami: nix-shell windows.nix  (compile.sh -r windows [dx|cpu] bu kabugu kendisi acar).
# shell.nix'in ustune MinGW-w64 baslik ve kitapliklari (nix onbelleginden, ~15 MB) ve sinama icin wine64 + dxvk eklenir.
# gcc YOKTUR: derleyici sarmalanmamis clang, baglayici lld'dir (nixpkgs sarmalayicisi glibc basliklarini ekler). Yigin
# denetimi yardimcisi (libgcc'nin ___chkstk_ms'i) ntdll.dll'den gelir: cmake/windows_chkstk.def.
{ pkgs ? import <nixpkgs> {} }:
let
  mingw = pkgs.pkgsCross.mingwW64.windows;
  clang = pkgs.llvmPackages.clang-unwrapped;
  # ATS2 calisma zamani size_t'yi `unsigned long` sayar; Windows'ta o 32 bittir (LLP64). Basligin iki satiri C'nin kendi
  # size_t / ptrdiff_t'sine cevrilir. Dizin ccomp/runtime'in tam karsiligidir: CMake yalniz bunu verir, sira onemsizdir
  # (kapi: check_c_bindings.py B007).
  atsLlp64 = pkgs.runCommand "minepaint-ats-llp64" {} ''
    mkdir $out
    ln -s ${pkgs.ats2}/lib/ats2-postiats-*/ccomp/runtime/* $out/
    src=$(readlink $out/pats_ccomp_typedefs.h)
    rm $out/pats_ccomp_typedefs.h
    sed -e 's/^typedef atstype_lint atstype_ssize ;$/typedef __PTRDIFF_TYPE__ atstype_ssize ;/' \
        -e 's/^typedef atstype_ulint atstype_size ;$/typedef __SIZE_TYPE__ atstype_size ;/' $src > $out/pats_ccomp_typedefs.h
    [ "$(diff $src $out/pats_ccomp_typedefs.h | grep -c '^>')" = 2 ]
  '';
in
(import ./shell.nix { inherit pkgs; }).overrideAttrs (old: {
  nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.xdotool pkgs.xwd ];
  MINEPAINT_WINCC = "${clang}/bin/clang";
  MINEPAINT_WIN_RESOURCE_DIR = "${pkgs.lib.getLib clang}/lib/clang/${pkgs.lib.versions.major clang.version}";
  MINEPAINT_MINGW_INCLUDE = "${mingw.mingw_w64_headers}/include";
  MINEPAINT_MINGW_LIB = "${mingw.mingw_w64}/lib";
  MINEPAINT_DLLTOOL = "${pkgs.llvmPackages.bintools-unwrapped}/bin/llvm-dlltool";
  MINEPAINT_ATS_LLP64 = "${atsLlp64}";
  MINEPAINT_WINE = "${pkgs.wine64}/bin/wine";
  # dxvk (Direct3D 11 -> Vulkan) DLL'lerinin yeri yalniz paketin kurulum betiginde yazilidir.
  shellHook = old.shellHook + ''
    export MINEPAINT_DXVK="$(sed -n 's/^ *dxvk64_dir=//p' ${pkgs.dxvk}/bin/setup_dxvk.sh)"
  '';
})
