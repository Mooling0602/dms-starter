{ ... }:

{
  security.pam.services.noctalia-lock = {
    howdy.enable = true;
    howdy.control = "sufficient";
    allowNullPassword = false;
    fprintAuth = false;
  };

  home-manager.sharedModules = [
    ({ config, ... }:
      let
        # Build only the helper from the exact shell package's source so its
        # protocol stays in step with Noctalia after an update.
        pamHelper = config.programs.noctalia.package.overrideAttrs (old: {
          pname = "noctalia-lock-pam-helper";
          mesonFlags = (old.mesonFlags or [ ]) ++ [ "-Dpam_service=noctalia-lock" ];
          ninjaFlags = [ "noctalia-pam-helper" ];
          doCheck = false;
          doInstallCheck = false;
          installPhase = ''
            runHook preInstall
            install -Dm755 noctalia-pam-helper "$out/bin/noctalia-pam-helper"
            runHook postInstall
          '';
          postInstall = "";
          postFixup = "";
        });
      in
      {
        systemd.user.services.noctalia.Service.Environment = [
          "NOCTALIA_PAM_HELPER_PATH=${pamHelper}/bin/noctalia-pam-helper"
        ];
      })
  ];
}
