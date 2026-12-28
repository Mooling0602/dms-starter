{ username, hostname, noDisplay }:

# Home layer. That's try Home-Manager from here.

let
  optionalImports = import ../../utils/optional_import.nix;
in
{
  # Desktop-specific modules are not imported here: the active desktop layer
  # pulls in its Home Manager implementation via home-manager.sharedModules
  # (see modules/desktop/<name>/system.nix). Only desktop-independent
  # configuration lives here.
  imports = optionalImports [
    ../../apps/home-packages.nix
    ../../apps/ltrace.nix
    ../../apps/nixos-rebuild-nom.nix
    ./defaults/ssh.nix
    ./defaults/xdg.nix
    ./${username}/default.nix
    ./${username}/git.nix
    ./${username}/packages.nix
    ../../hosts/${hostname}/users/${username}.nix
  ] ++ (if noDisplay then [ ] else optionalImports [
    ./defaults/theme.nix
    ./defaults/terminal.nix
    ./defaults/file-manager.nix
    ./defaults/text-editor.nix
    ./defaults/ide.nix
    ./${username}/avatar.nix
  ]);

  home.username = username;
  home.homeDirectory = "/home/${username}";
  home.stateVersion = "26.11";
}
