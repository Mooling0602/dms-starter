{ pkgs, ely-office, ... }:

# Home-manager user space module, using by user mooling.

let
  # Re-evaluate the upstream flake with its AppImage runtime dependency added.
  # See MAINTENANCE.md for the failure and removal conditions.
  elyNixpkgs = ely-office.inputs.nixpkgs;
  system = pkgs.stdenv.hostPlatform.system;
  elyPkgs = elyNixpkgs.legacyPackages.${system};
  fixedElyPkgs = elyPkgs // {
    appimageTools = elyPkgs.appimageTools // {
      wrapType2 = args: elyPkgs.appimageTools.wrapType2 (args // {
        extraPkgs = runtimePkgs: (args.extraPkgs runtimePkgs) ++ [ runtimePkgs.libgpg-error ];
      });
    };
  };
  fixedElyNixpkgs = elyNixpkgs // {
    legacyPackages = elyNixpkgs.legacyPackages // { ${system} = fixedElyPkgs; };
  };
  elyOffice = (import "${ely-office}/flake.nix").outputs {
    self = ely-office;
    nixpkgs = fixedElyNixpkgs;
  };
in
{
  home.packages = with pkgs; [
    btop # System monitor
    lazygit # Git TUI
    gh # GitHub CLI

    # Very useful KDE softwares
    kdePackages.dolphin # KDE filesystem explorer
    kdePackages.dolphin-plugins # Plugins for Dolphin
    kdePackages.baloo
    kdePackages.baloo-widgets
    kdePackages.ffmpegthumbs
    kdePackages.kate # KDE text editor
    kdePackages.discover # KDE software store (Flatpak)
    kdePackages.systemsettings # KDE System Settings
    kdePackages.ark # Zipped file explorer
    # Used by Mooling0602/mooling-skills (request_sudo.md).
    kdePackages.ksshaskpass
    kdePackages.plasma-browser-integration # Seems useless, but just keep it
    kdePackages.gwenview # KDE Image viewer
    kdePackages.filelight # KDE storage size analyzer
    kdePackages.krdc # KDE remote desktop client for vnc and rdp protocols
    # Qt 6 FileDialog exposes selectedFile rather than fileUrl.
    (kdePackages.krecorder.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        substituteInPlace src/contents/ui/RecordingListPage.qml \
          --replace-fail 'fileUrl.toString()' 'selectedFile.toString()'
      '';
    }))

    # Font viewer and installer. Copies fonts into ~/.local/share/fonts, so
    # runtime-added ones stay out of the Nix store.
    font-manager

    # Upstream Ely Office suite, packaged from its official AppImages.
    elyOffice.packages.${system}.default

    # WPS Office, Linux Personal edition.
    #
    # WPS ships its own Qt 5.12 plus an fcitx5 input context plugin that Qt
    # never selects by itself, so CJK input needs QT_IM_MODULE here rather than
    # in the session, where the other Qt applications do not want it. Its UI
    # scale comes from Xft.dpi instead: that custom Qt has no QT_SCALE_FACTOR
    # support. Details in MAINTENANCE.md.
    (wpsoffice-cn.overrideAttrs (old: {
      nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ makeWrapper ];
      postFixup = (old.postFixup or "") + ''
        for prog in et wpp wps wpspdf; do
          wrapProgram "$out/bin/$prog" \
            --set QT_IM_MODULE fcitx
        done
      '';
    }))

    qq # Tencent QQ
    # Wayland-fixed QQ launcher, reachable as "QQ (Wayland fix)" in the app
    # menu; the plain qq entry stays for comparison. The package comes from
    # overlays/custom-packages.nix.
    linuxqq-wayland-fix
    # Select WeChat's input method without changing other Qt applications.
    (symlinkJoin {
      name = "wechat-with-fcitx5";
      paths = [ wechat ];
      nativeBuildInputs = [ makeWrapper ];
      postBuild = ''
        wrapProgram "$out/bin/wechat" --set QT_IM_MODULE fcitx5
      '';
      meta = wechat.meta;
    })
    telegram-desktop # Chat social media
    discord # Gaming social media
    # Matrix chat client.
    # Electron picks its Linux keyring backend from the desktop environment:
    # niri falls into DESKTOP_ENVIRONMENT_OTHER, so Chromium finds no backend
    # name and safeStorage reports basic_text. Element 1.12.x then refuses to
    # open its database with "System unsupported" and only offers plaintext
    # storage. Pinning libsecret makes it use the Secret Service store, which
    # modules/system/keyring.nix provides on every desktop. See MAINTENANCE.md.
    (element-desktop.override {
      commandLineArgs = "--password-store=gnome-libsecret";
    })
    # Best browser from Google.
    # On Linux Chrome picks its keyring backend from XDG_CURRENT_DESKTOP: KDE
    # goes to KWallet's "Chrome Keys/Chrome Safe Storage", everything else
    # (niri falls into DESKTOP_ENVIRONMENT_OTHER) goes to libsecret's "Chrome
    # Safe Storage". The two backends generate independent random keys yet both
    # use the v11 prefix, so after switching desktops the same profile reads
    # the other key, cannot decrypt account tokens and asks for a re-login.
    # Pinning libsecret makes both desktops share one key (the Secret Service
    # store is provided on every desktop by modules/system/keyring.nix). See
    # MAINTENANCE.md.
    (google-chrome.override {
      commandLineArgs = "--password-store=gnome-libsecret";
    })
    bilibili # Bilibili video platform
    haruna # video player
    axolotl-launcher-bin # Minecraft Launcher
    pebble-mail # Email client
    openfic # AI Novel workspace
    elyterminal # GPU-rendered terminal
    startlive # Bilibili live streaming without LiveHime
    claude-code # Coding CLI from A\
    codex # OpenAI's coding CLI
    pi # Pi Coding Agent
    dsh # DeepSeek Harness (from git source)
    dsh-desktop # DeepSeek Harness Desktop (build from git source)
    opencode # Coding agent CLI
    opencode-desktop # Coding agent GUI
    reasonix # Coding agent CLI
    qoder # AI platform
    qoder-ide # AI IDE
    clawd-on-desk # Nice AI pet in desktop
    prismlauncher # Awesome unofficial Minecraft Launcher
    rclone
    zen-browser
    localsend # Local network file share
    deskflow # Share keyboard/mouse across computers (backend: niri-input-portal)
    sleepy-launcher # an-anime-team ZZZ launcher (via aagl-gtk-on-nix overlay)
  ];
}
