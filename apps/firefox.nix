{ config, lib, ... }:

# First web browser for new Linux users. Install it!

{
  programs.firefox.enable = lib.mkDefault (!config.my.noDisplay);
}
