# nix build --offline --no-link --impure --file tests/grub-menu.nix
let
  flake = builtins.getFlake (toString ../.);
  inherit (flake.nixosConfigurations) mooling-laptop vmware;
  inherit (mooling-laptop) pkgs;
  profiles = host: my: (host.extendModules {
    modules = [ { inherit my; } ];
  }).config.provide.my.bootProfiles;
  manifests = pkgs.writeText "test-profiles.json" (builtins.toJSON {
    both = mooling-laptop.config.provide.my.bootProfiles;
    gpus = profiles mooling-laptop { multipleDesktops = false; };
    desktops = profiles vmware {
      multipleDesktops = pkgs.lib.mkForce true;
      enabledDesktopLists = [ "noctalia" "dms" ];
    };
  });
in
pkgs.runCommand "grub-profile-menus" { } ''
  mkdir "$out"
  ${pkgs.python3}/bin/python -IB ${./grub-menu.py} ${../modules/system/bootloader/grub/menu.py} \
    ${manifests} ${pkgs.grub2_efi}/bin/grub-script-check "$out"
''
