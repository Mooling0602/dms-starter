# Evaluate without switching a system:
# nix eval --offline --impure --json --expr 'import ./tests/architecture-eval.nix { flake = builtins.getFlake ("path:" + toString ./.); }'
{ flake }:

let
  lib = flake.inputs.nixpkgs.lib;
  base = flake.nixosConfigurations.vmware;
  laptop = flake.nixosConfigurations.mooling-laptop;
  withoutNyanpasuService = host: (host.extendModules {
    modules = [ { programs.clash-nyanpasu.service.enable = lib.mkForce false; } ];
  }).config;
  checkNyanpasu = host: bypass:
    let
      inherit (host) config;
      cfg = config.programs.clash-nyanpasu;
      services = config.systemd.services;
      disabled = withoutNyanpasuService host;
    in
    assert cfg.enable && cfg.service.enable;
    assert cfg.service.user == config.my.username;
    assert config.users.groups.nyanpasu.members == [ config.my.username ];
    assert lib.hasInfix (builtins.unsafeDiscardStringContext "${cfg.package}/bin/nyanpasu-service")
      services.elaina-nyanpasu-service.serviceConfig.ExecStart;
    assert config.networking.firewall.checkReversePath == "loose";
    assert services.${bypass}.wantedBy == [ "multi-user.target" ];
    assert !(services ? clash-verge) && !(config.security.wrappers ? clash-verge);
    assert disabled.programs.clash-nyanpasu.enable;
    assert !(disabled.users.groups ? nyanpasu);
    assert !(disabled.systemd.services ? elaina-nyanpasu-service);
    assert !(builtins.hasAttr bypass disabled.systemd.services);
    true;
  multi = base.extendModules {
    modules = [ { my.userlist = [ "mooling" "guest" ]; } ];
  };
  multiWithGuestDevices = multi.extendModules {
    modules = [ { users.users.guest.extraGroups = [ "input" "uinput" ]; } ];
  };
  multiWithAdditionalAdmin = multi.extendModules {
    modules = [ { my.admins = [ "mooling" "guest" ]; } ];
  };
  multiWithAdditionalInputAccess = multi.extendModules {
    modules = [ { my.inputAccessUsers = [ "mooling" "guest" ]; } ];
  };
  adminMissingOwner = multi.extendModules {
    modules = [ { my.admins = [ "guest" ]; } ];
  };
  adminUnknownUser = multi.extendModules {
    modules = [ { my.admins = [ "mooling" "unknown" ]; } ];
  };
  inputAccessMissingOwner = multi.extendModules {
    modules = [ { my.inputAccessUsers = [ "guest" ]; } ];
  };
  inputAccessUnknownUser = multi.extendModules {
    modules = [ { my.inputAccessUsers = [ "mooling" "unknown" ]; } ];
  };
  missingOwner = base.extendModules {
    modules = [ { my.userlist = [ "guest" ]; } ];
  };
  rootUser = base.extendModules {
    modules = [ { my.userlist = [ "mooling" "root" ]; } ];
  };
  english = base.extendModules {
    modules = [ { my.locale = lib.mkForce "en_US.UTF-8"; } ];
  };
  explicitZone = base.extendModules {
    modules = [ { my.timeZone = "Europe/London"; } ];
  };
  headless = lib.nixosSystem {
    system = "x86_64-linux";
    specialArgs = {
      hostname = "headless";
      inputs = flake.inputs;
    };
    modules = [
      flake.inputs.home-manager.nixosModules.home-manager
      ../modules/core.nix
      ../definition/default.nix
      ../modules/system/i18n.nix
      ../modules/system/users.nix
      ../modules/system/networking.nix
      ../modules/system/packages.nix
      ../modules/system/services.nix
      ../modules/system/keyring.nix
      ../apps/firefox.nix
      {
        my.hostname = "headless";
        my.username = "mooling";
        my.noDisplay = true;
        system.stateVersion = "26.11";
      }
    ];
  };
  headlessUnevaluatedGraphics = headless.extendModules {
    modules = [ {
      my.desktop = lib.mkForce (throw "headless desktop was evaluated");
      my.multipleDesktops = lib.mkForce (throw "headless desktop mode was evaluated");
      my.enabledDesktopLists = lib.mkForce (throw "headless desktop list was evaluated");
      my.desktopLayer = lib.mkForce (throw "headless desktopLayer was evaluated");
      my.displayProtocol = lib.mkForce (throw "headless displayProtocol was evaluated");
      my.compositor = lib.mkForce (throw "headless compositor was evaluated");
      my.compositors = lib.mkForce (throw "headless compositor list was evaluated");
      my.loginManager = lib.mkForce (throw "headless loginManager was evaluated");
      provide.my.compositorCandidates = lib.mkForce (throw "headless compositorCandidates were evaluated");
      provide.my.loginManagerCandidates = lib.mkForce (throw "headless loginManagerCandidates were evaluated");
      provide.my.compositorDisplayProtocol = lib.mkForce (throw "headless compositor protocol was evaluated");
      provide.my.loginManagerDisplayProtocol = lib.mkForce (throw "headless login manager protocol was evaluated");
      provide.my.x11Monitor = lib.mkForce (throw "headless x11Monitor was evaluated");
      provide.my.displayBindings = lib.mkForce (throw "headless displayBindings were evaluated");
      my.displayScale = lib.mkForce (throw "headless displayScale was evaluated");
    } ];
  };
  userAssertionMessage = "my.userlist must include my.username and must not include root.";
  adminsAssertionMessage = "my.admins must include my.username, and every entry must belong to the managed user list.";
  inputAccessAssertionMessage = "my.inputAccessUsers must include my.username, and every entry must belong to the managed user list.";
  rejectedWith = message: system: builtins.any (a: !a.assertion && a.message == message) system.config.assertions;
  rejected = rejectedWith userAssertionMessage;
  graphicalDeviceGroups = [ "input" "video" "render" "uinput" ];
  declaredInputs = (import ../flake.nix).inputs;
  fragmentInputs = import ../inputs.nix "x86_64-linux";
in
{
  single-desktop =
    assert !base.config.my.multipleDesktops && base.config.my.desktop == "noctalia";
    assert base.config.my.desktopLayer == base.config.my.desktop;
    assert base.config.specialisation == { } && base.config.provide.my.bootProfiles == [ ];
    true;
  input-declarations =
    if declaredInputs == fragmentInputs then
      true
    else
      throw "flake.nix inputs must match inputs.nix and its owner-local input.nix fragments; run nix run .#write-flake after changing inputs";
  binary-cache-inputs =
    let
      dsh = flake.inputs.deepseek-harness-linux.packages.${base.pkgs.stdenv.hostPlatform.system};
    in
    assert !(declaredInputs.umbriel ? inputs.nixpkgs.follows);
    assert !(declaredInputs.deepseek-harness-linux ? inputs.nixpkgs.follows);
    assert base.pkgs.dsh.drvPath == dsh.deepseek-harness-git.drvPath;
    assert base.pkgs.dsh-desktop.drvPath == dsh.deepseek-harness-desktop.drvPath;
    assert builtins.elem "https://mooling.cachix.org" base.config.nix.settings.extra-substituters;
    true;
  multi-user =
    assert multi.config.users.users.guest.group == "users";
    assert !(builtins.elem "wheel" multi.config.users.users.guest.extraGroups);
    assert builtins.elem "wheel" multi.config.users.users.mooling.extraGroups;
    assert builtins.all (group: builtins.elem group multi.config.users.users.mooling.extraGroups) graphicalDeviceGroups;
    assert builtins.all (group: !(builtins.elem group multi.config.users.users.guest.extraGroups)) graphicalDeviceGroups;
    assert builtins.elem "input" multiWithGuestDevices.config.users.users.guest.extraGroups;
    assert builtins.elem "uinput" multiWithGuestDevices.config.users.users.guest.extraGroups;
    assert !(builtins.elem "video" multiWithGuestDevices.config.users.users.guest.extraGroups);
    assert multi.config.home-manager.users.guest.home.username == "guest";
    assert multi.config.home-manager.users.mooling.home.username == "mooling";
    assert multi.config.home-manager.users.mooling.programs.codexDesktopLinux.enable;
    assert !(builtins.hasAttr "codexDesktopLinux" multi.config.home-manager.users.guest.programs);
    assert multi.config.home-manager.users.mooling.programs.nvchad.enable;
    assert !(builtins.hasAttr "nvchad" multi.config.home-manager.users.guest.programs);
    assert builtins.any (package: lib.getName package == lib.getName multi.pkgs.kdePackages.dolphin) multi.config.home-manager.users.guest.home.packages;
    true;
  additional-admin =
    assert builtins.elem "wheel" multiWithAdditionalAdmin.config.users.users.guest.extraGroups;
    assert multiWithAdditionalAdmin.config.users.groups.nyanpasu.members == [ "mooling" ];
    assert !(builtins.elem "nyanpasu" multiWithAdditionalAdmin.config.users.users.guest.extraGroups);
    assert builtins.all (group: !(builtins.elem group multiWithAdditionalAdmin.config.users.users.guest.extraGroups)) graphicalDeviceGroups;
    true;
  additional-input-access =
    assert builtins.elem "input" multiWithAdditionalInputAccess.config.users.users.guest.extraGroups;
    assert builtins.elem "uinput" multiWithAdditionalInputAccess.config.users.users.guest.extraGroups;
    assert !(builtins.elem "wheel" multiWithAdditionalInputAccess.config.users.users.guest.extraGroups);
    assert !(builtins.elem "video" multiWithAdditionalInputAccess.config.users.users.guest.extraGroups);
    assert !(builtins.elem "render" multiWithAdditionalInputAccess.config.users.users.guest.extraGroups);
    true;
  admin-validation =
    assert rejectedWith adminsAssertionMessage adminMissingOwner;
    assert rejectedWith adminsAssertionMessage adminUnknownUser;
    true;
  input-access-validation =
    assert rejectedWith inputAccessAssertionMessage inputAccessMissingOwner;
    assert rejectedWith inputAccessAssertionMessage inputAccessUnknownUser;
    true;
  missing-owner-rejected = assert rejected missingOwner; true;
  root-user-rejected = assert rejected rootUser; true;
  locale-time-zone =
    assert base.config.time.timeZone == "Asia/Shanghai";
    assert english.config.time.timeZone == headless.config.time.timeZone;
    assert explicitZone.config.time.timeZone == "Europe/London";
    true;
  nyanpasu-laptop = checkNyanpasu laptop "mihomo-upnp-bypass";
  nyanpasu-vmware = checkNyanpasu base "mihomo-ipv6-bypass";
  nyanpasu-absent =
    let
      # A host can keep its routing module when the optional app is missing.
      bare = headless.extendModules {
        modules = [ ../hosts/mooling-laptop/mihomo-bypass.nix ../hosts/vmware/mihomo-bypass.nix ];
      };
    in
    assert !(bare.config.systemd.services ? mihomo-upnp-bypass);
    assert !(bare.config.systemd.services ? mihomo-ipv6-bypass);
    true;
  headless =
    assert !headless.config.provide.my.desktopImplementationLoaded;
    assert !headless.config.programs.firefox.enable;
    assert !(headless.config.programs.clash-nyanpasu.enable or false);
    assert !(headless.config.systemd.services ? elaina-nyanpasu-service);
    assert !headless.config.i18n.inputMethod.enable;
    assert !headless.config.services.flatpak.enable;
    assert !headless.config.services.pipewire.enable;
    assert builtins.all (group: !(builtins.elem group headless.config.users.users.mooling.extraGroups)) graphicalDeviceGroups;
    assert headless.config.home-manager.users.mooling.programs.nvchad.enable;
    assert !(builtins.hasAttr "codexDesktopLinux" headless.config.home-manager.users.mooling.programs);
    assert !headless.config.home-manager.users.mooling.programs.ghostty.enable;
    true;
  headless-graphics-lazy =
    assert headlessUnevaluatedGraphics.config.home-manager.users.mooling.home.username == "mooling";
    assert !headlessUnevaluatedGraphics.config.provide.my.desktopImplementationLoaded;
    assert builtins.isList headlessUnevaluatedGraphics.config.warnings;
    true;
  mime-defaults =
    let
      user = laptop.config.home-manager.users.mooling;
      defaults = user.xdg.mimeApps.defaultApplications;
      added = user.xdg.mimeApps.associations.added;
      guest = multi.config.home-manager.users.guest.xdg.mimeApps;
      webSchemes = [ "http" "https" "about" "unknown" ];
      opencode = [ "ai.opencode.desktop.desktop" ];
      customFileManager = (laptop.extendModules {
        modules = [ { my.fileManager.useCustom = true; } ];
      }).config.home-manager.users.mooling;
    in
    assert user.xdg.mimeApps.enable;
    assert defaults."inode/directory" == [ "org.kde.dolphin.desktop" ];
    assert defaults."text/*" == [ "org.kde.kate.desktop" ];
    assert defaults."text/html" == [ "com.google.Chrome.desktop" ];
    assert builtins.all (scheme: defaults."x-scheme-handler/${scheme}" == defaults."text/html") webSchemes;
    assert added."x-scheme-handler/about" == defaults."text/html";
    assert added."x-scheme-handler/unknown" == defaults."text/html";
    assert defaults."x-scheme-handler/opencode" == opencode;
    assert added."x-scheme-handler/opencode" == opencode;
    assert builtins.all (scheme:
      !(guest.defaultApplications ? "x-scheme-handler/${scheme}")
      && !(guest.associations.added ? "x-scheme-handler/${scheme}")
    ) (webSchemes ++ [ "opencode" ]);
    assert defaults."application/json" == [ "org.kde.kate.desktop" ];
    assert defaults."application/yaml" == [ "org.kde.kate.desktop" ];
    assert defaults."application/javascript" == [ "org.kde.kate.desktop" ];
    assert defaults."application/vnd.dart" == [ "org.kde.kate.desktop" ];
    assert defaults."text/yaml" == [ "org.kde.kate.desktop" ];
    assert builtins.any (package: lib.getName package == "kate") user.home.packages;
    assert !(customFileManager.xdg.mimeApps.defaultApplications ? "inode/directory");
    assert !(builtins.any (package: lib.getName package == "dolphin") customFileManager.home.packages);
    assert customFileManager.xdg.mimeApps.enable;
    assert customFileManager.xdg.mimeApps.defaultApplications."text/html" == [ "com.google.Chrome.desktop" ];
    assert !headless.config.home-manager.users.mooling.xdg.mimeApps.enable;
    true;
}
