# nix build --offline --no-link --impure -L --file tests/grub-native.nix
let
  flake = builtins.getFlake (toString ../.);
  laptop = flake.nixosConfigurations.mooling-laptop;
  inherit (laptop) pkgs;
  inherit (pkgs) lib;
  installer = desktop: multipleDesktops: let
    host = laptop.extendModules {
      modules = [ {
        my.bootloader = lib.mkForce "grub";
        disabledModules = [ (flake.outPath + "/hosts/mooling-laptop/desktop/default.nix") ];
        imports = [ (import (flake.outPath + "/modules/desktop/selection.nix") {
          my = {
            inherit desktop multipleDesktops;
            enabledDesktopLists = [ "noctalia" "dms" ];
          };
          variants = import (flake.outPath + "/hosts/mooling-laptop/desktop/variants.nix");
        }) ];
      } ];
    };
  in host.config.system.build.installBootLoader;
in
pkgs.runCommand "grub-native-menus" {
  nativeBuildInputs = with pkgs; [ dosfstools grub2_efi python3 ];
  kernel = pkgs.writeText "test-linux" "kernel marker";
  initrd = pkgs.writeText "test-initrd" "initrd marker";
} ''
  mkdir "$out"
  mkfs.fat -C -F 32 -i 12345678 esp.img 65536
  python -IB ${./grub-native.py} ${installer "noctalia" true} \
    ${installer "dms" true} ${installer "noctalia" false}
''
