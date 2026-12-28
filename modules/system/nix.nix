{ config, lib, ... }:

# Oh My Nix~~~

{
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    auto-optimise-store = true;
    extra-substituters = [
      "https://cache.numtide.com"
      "https://ezkea.cachix.org"
      "https://mooling.cachix.org"
    ] ++ lib.optional (!config.my.noDisplay) "https://axlmc.cachix.org";
    extra-trusted-public-keys = [
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
      "ezkea.cachix.org-1:ioBmUbJTZIKsHmWWXPe1FSFbeVe+afhfgqgTSNd34eI="
      "mooling.cachix.org-1:9XeEiZWSaN4ngXeefj2BSjXFNSmbKpfrisiUJrf9A6M="
    ] ++ lib.optional (!config.my.noDisplay) "axlmc.cachix.org-1:dmsRJqFQqLMfvRveerHV3DxDCW1wq1N+TX1+dryYWZU=";
    trusted-users = [ "root" config.my.username ];
    builders-use-substitutes = true;
  };

  nix.distributedBuilds = true;

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 1d";
  };

  programs.nix-ld.enable = true;
}
