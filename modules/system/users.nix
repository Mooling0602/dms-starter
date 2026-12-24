{ config, lib, pkgs, ... }:

let
  requestedUsers = if config.my.userlist == [ ] then [ config.my.username ] else config.my.userlist;
  usernames = builtins.filter (username: username != "root") requestedUsers;
  isGraphical = !config.my.noDisplay;
  isAdmin = username: builtins.elem username config.my.admins;
  hasInputAccess = username: builtins.elem username config.my.inputAccessUsers;
in

{
  hardware.uinput.enable = !config.my.noDisplay;

  systemd.services.greetd.serviceConfig.UMask = lib.mkIf (!config.my.noDisplay) "0007";

  users.users = lib.genAttrs usernames (username: {
    isNormalUser = true;
    description = username;
    group = "users";
    extraGroups = [
      "networkmanager"
    ] ++ lib.optionals (isGraphical && hasInputAccess username) [
      "input"
      "uinput"
    ] ++ lib.optionals (isGraphical && username == config.my.username) [
      "video"
      "render"
    ] ++ lib.optional (isAdmin username) "wheel";
    shell = pkgs.fish;
  });

  programs.fish.enable = true;

  # my.passwordlessSudo is owner-only. Additional admins use the normal
  # NixOS wheel sudo rule and do not inherit a NOPASSWD rule here.
  # Be careful with it, system admins
  # But sharing sudo with AI agents is as addictive as a drug~
  security.sudo = {
    enable = true;
    extraRules = [
      {
        users = [ config.my.username ];
        commands = [
          {
            command = "ALL";
            options = lib.optional config.my.passwordlessSudo "NOPASSWD";
          }
        ];
      }
    ];
  };
}
