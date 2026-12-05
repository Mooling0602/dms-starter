{ hostname, ... }:

{
  # Same naming scheme as the IdentityFile in modules/home/defaults/ssh.nix, and
  # the name the private key actually has in ~/.ssh.
  programs.git.settings.user.signingkey = "~/.ssh/key_${hostname}.pub";
}
