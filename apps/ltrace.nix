{ pkgs, ... }:

{
  # ltrace 0.7.91's demangle test trips -Wvolatile under GCC 16, and the test
  # framework treats any compiler output as a build failure; see
  # MAINTENANCE.md.
  home.packages = [
    (pkgs.ltrace.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        sed -i 's/^volatile int Fv_Vi/int Fv_Vi/' testsuite/ltrace.minor/demangle-lib.cpp
        sed -i 's/^extern volatile int Fv_Vi/extern int Fv_Vi/' testsuite/ltrace.minor/demangle.cpp
      '';
    }))
  ];
}
