{ lib, ... }:

{
  # The VMware guest uses the default key name instead of the per-host
  # key_<hostname> scheme from modules/home/defaults/ssh.nix.
  programs.ssh.settings."github.com".IdentityFile = lib.mkForce "~/.ssh/id_ed25519";

  programs.git.settings.user = {
    name = lib.mkForce "MoolingBot";
    email = lib.mkForce "agent@staringplanet.top";
    signingkey = "~/.ssh/id_ed25519.pub";
  };
}
