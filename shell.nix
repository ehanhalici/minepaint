{ pkgs ? import <nixpkgs> {} }:

pkgs.mkShell {
  hardeningDisable = [ "fortify" ];

  nativeBuildInputs = with pkgs; [
    cmake
    pkg-config
    ats2
    clang
    lld
    # tests/proofs: bit-kesin C model denetleyicisi (IEEE-754 kayan anlami tam)
    cbmc
  ];

  buildInputs = with pkgs; [
    libGL
    libx11
    libxext
    libxfixes
    libxi
    # Wayland + GL (src/surf_gl_wl): ekran karti tamponlari
    libgbm
    # tests/fmath: dogru yuvarlanmis referans (fm_fmodf, fm_hypotf, fm_powf MPFR'a karsi)
    mpfr
    gmp
    # tests/refdiff: referans fark testi (gercek libmypaint 1.6.1; run.sh baska surumu reddeder)
    libmypaint
    # tests/wayland: tus haritasi ayristiricisinin karsilastirma referansi (uygulama baglamaz)
    libxkbcommon
    # scripts/weston_smoke.sh: gercek Wayland bilesimcisi (yalniz test)
    weston
  ];

  shellHook = ''
    # ATS2 ortam değişkenleri
    export PATSHOME=$(ls -d ${pkgs.ats2}/lib/ats2-postiats-* 2>/dev/null | head -n 1)
    if [ -z "$PATSHOME" ]; then
      export PATSHOME=$(ls -d ${pkgs.ats2}/share/ats2-postiats-* 2>/dev/null | head -n 1)
    fi
    export PATSHOMERELOC=$PATSHOME

    # Wayland protokol tanimlari (scripts/check_wayland.py) ve klavye duzenleri (tests/wayland); yalniz kapi ve test okur
    export WAYLAND_XML="${pkgs.wayland-scanner}/share/wayland/wayland.xml"
    export WAYLAND_PROTOCOLS="${pkgs.wayland-protocols}/share/wayland-protocols"
    export XKB_CONFIG_ROOT="${pkgs.xkeyboard-config}/share/X11/xkb"

    # Donanım hızlandırmalı OpenGL sürücü yolu
    export LD_LIBRARY_PATH="/run/opengl-driver/lib:${pkgs.libGL}/lib:$LD_LIBRARY_PATH"
    # NVIDIA: EGL'in Wayland ve GBM eklentilerinin yeri; verilmezse o kartta GL + Wayland acilmaz (egl_display_failed).
    if [ -z "''${__EGL_EXTERNAL_PLATFORM_CONFIG_DIRS:-}" ] && [ -d /run/opengl-driver/share/egl/egl_external_platform.d ]; then
      export __EGL_EXTERNAL_PLATFORM_CONFIG_DIRS=/run/opengl-driver/share/egl/egl_external_platform.d
    fi

    unset NIX_ENFORCE_NO_NATIVE
    export NIX_HARDENING_ENABLE="''${NIX_HARDENING_ENABLE//fortify/}"


    echo "========================================="
    echo "ATS2 Geliştirme Ortamı Hazır."
    echo "Gerçek PATSHOME = $PATSHOME"
    patsopt --version
    echo "Clang:"
    clang --version | head -n 1
    echo "Debug:   bash compile.sh -d"
    echo "Release: bash compile.sh -r"
    echo "Windows: bash compile.sh -r windows"
    echo "========================================="

 '';
}
