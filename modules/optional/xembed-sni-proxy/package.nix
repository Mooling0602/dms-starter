{
  stdenv,
  cmake,
  ninja,
  pkg-config,
  kdePackages,
  qt6,
  libx11,
  libxext,
  libxi,
  libxtst,
  libxcb,
  libxcb-image,
  libxcb-util,
  libxcb-wm,
}:

stdenv.mkDerivation {
  pname = "xembedsniproxy";
  inherit (kdePackages.plasma-workspace) version src;

  patches = [ ../../../patches/plasma-workspace-xembed-sni-proxy-bounding-shape.patch ];

  # Keep the upstream subdirectory, shared headers and D-Bus code generation.
  postPatch = ''
    cp ${./CMakeLists.txt} CMakeLists.txt
  '';

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    kdePackages.extra-cmake-modules
    qt6.wrapQtAppsHook
  ];

  buildInputs = [
    qt6.qtbase
    kdePackages.kcoreaddons
    kdePackages.kcrash
    kdePackages.kdbusaddons
    kdePackages.kwindowsystem
    libx11
    libxext
    libxi
    libxtst
    libxcb
    libxcb-image
    libxcb-util
    libxcb-wm
  ];

  cmakeFlags = [
    "-DQT_MAJOR_VERSION=6"
    "-DWORKSPACE_VERSION=${kdePackages.plasma-workspace.version}"
  ];
}
