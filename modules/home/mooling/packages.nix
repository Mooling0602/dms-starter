{ lib, noDisplay, pkgs, ... }:

# Home-manager user space module, using by user mooling.

let
  x86Only = lib.optionals pkgs.stdenv.hostPlatform.isx86_64;
in
{
  home.packages = with pkgs; [
    btop # System monitor
    lazygit # Git TUI
    gh # GitHub CLI
  ] ++ x86Only [
    claude-code
    codex
  ] ++ [ pi ] ++ x86Only [ dsh ] ++ [
    opencode
    rclone
  ] ++ lib.optionals (!noDisplay) ([
    mission-center # GUI system monitor

    # Very useful KDE softwares
    kdePackages.dolphin-plugins # Plugins for Dolphin
    kdePackages.baloo
    kdePackages.baloo-widgets
    kdePackages.ffmpegthumbs
    kdePackages.discover # KDE software store (Flatpak)
    kdePackages.systemsettings # KDE System Settings
    kdePackages.ark # Zipped file explorer
    # Used by Mooling0602/mooling-skills (request_sudo.md).
    kdePackages.ksshaskpass
    kdePackages.gwenview # KDE Image viewer
    kdePackages.filelight # KDE storage size analyzer
    kdePackages.krdc # KDE remote desktop client for vnc and rdp protocols

    # Font viewer and installer. Copies fonts into ~/.local/share/fonts, so
    # runtime-added ones stay out of the Nix store.
    font-manager

    telegram-desktop # Chat social media
  ] ++ x86Only [
    discord # Gaming social media
  ] ++ [
    bilibili # Bilibili video platform
    haruna # video player
    axolotl-launcher # Minecraft Launcher
  ] ++ x86Only [
    pebble-mail # Email client
    openfic # AI Novel workspace
    elyterminal # GPU-rendered terminal
  ] ++ [ startlive ] ++ x86Only [
    dsh-desktop # DeepSeek Harness Desktop (build from git source)
    qoder # AI platform
    qoder-ide # AI IDE
    clawd-on-desk # Nice AI pet in desktop
  ] ++ [
    prismlauncher # Awesome unofficial Minecraft Launcher
  ] ++ x86Only [ zen-browser ] ++ [
    localsend # Local network file share
    deskflow # Share keyboard/mouse across computers (backend: niri-input-portal)
  ] ++ x86Only [
    sleepy-launcher # an-anime-team ZZZ launcher (via aagl-gtk-on-nix overlay)
  ]);
}
