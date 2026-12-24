{ lib, noDisplay, pkgs, ... }:

# Home-manager user space module, using by user mooling.

{
  home.packages = with pkgs; [
    btop # System monitor
    lazygit # Git TUI
    gh # GitHub CLI
    claude-code
    codex
    pi
    dsh
    opencode
    reasonix
    rclone
  ] ++ lib.optionals (!noDisplay) (with pkgs; [
    mission-center # GUI system monitor

    # Very useful KDE softwares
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

    # Font viewer and installer. Copies fonts into ~/.local/share/fonts, so
    # runtime-added ones stay out of the Nix store.
    font-manager

    telegram-desktop # Chat social media
    discord # Gaming social media
    bilibili # Bilibili video platform
    haruna # video player
    axolotl-launcher-bin # Minecraft Launcher
    pebble-mail # Email client
    openfic # AI Novel workspace
    elyterminal # GPU-rendered terminal
    startlive # Bilibili live streaming without LiveHime
    dsh-desktop # DeepSeek Harness Desktop (build from git source)
    opencode-desktop # Coding agent GUI
    qoder # AI platform
    qoder-ide # AI IDE
    clawd-on-desk # Nice AI pet in desktop
    prismlauncher # Awesome unofficial Minecraft Launcher
    zen-browser
    localsend # Local network file share
    deskflow # Share keyboard/mouse across computers (backend: niri-input-portal)
    sleepy-launcher # an-anime-team ZZZ launcher (via aagl-gtk-on-nix overlay)
  ]);
}
