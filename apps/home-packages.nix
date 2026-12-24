{ lib, noDisplay, pkgs, ... }:

# Shared Home Manager application packages.

{
  home.packages = with pkgs; [
    # Base tools such as python3, gcc, and pulseaudio are declared once in
    # modules/system/packages.nix and are already on every user's PATH.
    uv

    zellij
    fastfetch
    yazi

    # archives
    zip
    xz
    unzip
    p7zip
    # Ark's kerfuffle CLI plugins only register a format when their helper
    # binary is on PATH. CliUnarchiver reads RAR and LHA through unar and
    # lsar, but nixpkgs builds that plugin without wrapping ark with them,
    # so opening a .rar fails with the missing-plugin error. unrar (unfree)
    # would drive CliRar instead; unar is free and also covers LHA.
    unar

    # utils
    ripgrep
    jq
    yq-go
    fzf
    ty
    ruff

    # networking tools
    mtr
    iperf3
    dnsutils
    ldns
    aria2
    socat
    nmap
    miniupnpc
    ipcalc

    # dev tools
    android-tools
    (lib.lowPrio jdk8)
    jdk25
    # Rust. rustfmt, clippy and rust-analyzer are separate nixpkgs attributes
    # rather than components of a single toolchain, so they are listed
    # alongside rustc and cargo instead of arriving with them. All five come
    # from the same rustc release, which keeps lint and format output in step
    # with the compiler.
    rustc
    cargo
    rustfmt
    clippy
    rust-analyzer
    nodejs
    bun
    pnpm

    # misc
    file
    which
    tree
    gnutar
    zstd

    # productivity
    hugo
    glow

    iotop
    iftop

    # system call monitoring
    strace
    lsof

    # system tools
    sysstat
    lm_sensors
    ethtool
    pciutils
    usbutils
    libinput
  ] ++ lib.optionals (!noDisplay) (with pkgs; [
    seahorse
    xrdb
    gpu-screen-recorder
    wl-clipboard
  ]);

  home.file.".local/share/jdks/jdk8".source = pkgs.jdk8;
}
