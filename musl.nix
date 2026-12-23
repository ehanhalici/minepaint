# musl ile statik tek ikili (MINEPAINT_MUSL=ON, yalniz CPU arka ucu): nix-shell musl.nix --run 'bash compile.sh -r musl'
# (compile.sh bu kabugu kendisi acar). Statik X kutuphaneleri nix onbelleginde yoktur, ilk seferde kaynaktan derlenir.
#
# Derleyici sarmalanmamis clang'dir: nixpkgs sarmalayicisi glibc basliklarini ve kutuphane yollarini kendisi ekler. Basliklar ve
# kutuphaneler yalniz MINEPAINT_SYSROOT'tan gelir (cmake/musl-static.cmake -nostdlibinc / -nostdlib): glibc karisamaz.
{ pkgs ? import <nixpkgs> {} }:
let
  static = pkgs.pkgsStatic;   # x86_64-unknown-linux-musl, yalniz .a
  clang = pkgs.llvmPackages.clang-unwrapped;
  xlibs = with static; [ libx11 libxext libxfixes libxi libxcb libxau libxdmcp ];
  sysroot = pkgs.symlinkJoin {
    name = "minepaint-musl-sysroot";
    paths = pkgs.lib.concatMap (p: [ (pkgs.lib.getDev p) (pkgs.lib.getLib p) ]) ([ static.musl static.xorgproto ] ++ xlibs);
  };
in
pkgs.mkShellNoCC {
  nativeBuildInputs = [ pkgs.cmake pkgs.ats2 clang pkgs.lld pkgs.llvmPackages.bintools-unwrapped pkgs.file ];
  MINEPAINT_SYSROOT = "${sysroot}";
  # libxcb gcc ile derlenir ve derleyici calisma zamanindan __popcountdi2 ister.
  MINEPAINT_LIBGCC = "${static.stdenv.cc.cc}/lib/gcc/${static.stdenv.hostPlatform.config}/${static.stdenv.cc.cc.version}/libgcc.a";
  # clang'in kendi basliklari (stddef.h, stdarg.h ...)
  MINEPAINT_CLANG_RESOURCE_DIR = "${pkgs.lib.getLib clang}/lib/clang/${pkgs.lib.versions.major clang.version}";
  shellHook = ''
    export PATSHOME=$(ls -d ${pkgs.ats2}/lib/ats2-postiats-* 2>/dev/null | head -n 1)
    export PATSHOMERELOC=$PATSHOME
  '';
}
