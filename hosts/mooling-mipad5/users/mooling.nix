{ hostname, ... }:

{
  # Follow the shared per-host key scheme from
  # modules/home/defaults/ssh-hosts.nix: ~/.ssh/key_<hostname>.
  programs.git.settings.user.signingkey = "~/.ssh/key_${hostname}.pub";
}
