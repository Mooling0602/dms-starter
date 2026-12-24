# Evaluate without switching a system:
# nix eval --offline --impure --json --expr 'import ./definition/tests/identifier-eval.nix { flake = builtins.getFlake ("path:" + toString ./.); }'
{ flake }:

let
  lib = flake.inputs.nixpkgs.lib;

  # Minimal definition-layer instance for identifier assertions, without the
  # desktop, Home Manager, or user modules that would consume invalid names.
  validationBase = lib.nixosSystem {
    system = "x86_64-linux";
    specialArgs = {
      hostname = "test-host";
      inputs = flake.inputs;
    };
    modules = [
      ../default.nix
      {
        my.hostname = "test-host";
        my.username = "test-user";
      }
    ];
  };

  rejectedWith = message: system:
    builtins.any (a: !a.assertion && a.message == message) system.config.assertions;

  hostnameFormatMessage = "my.hostname must be a lowercase DNS label of at most 63 characters, using only letters, digits, and hyphens, not starting or ending with a hyphen, and not localhost.";
  usernameFormatMessage = "my.username must be 1 to 32 characters using lowercase letters, digits, underscores, or hyphens, and must not start with a digit or hyphen.";
  userlistFormatMessage = "Every entry in my.userlist must be 1 to 32 characters using lowercase letters, digits, underscores, or hyphens, and must not start with a digit or hyphen.";

  rejectsHostname = hostname:
    rejectedWith hostnameFormatMessage (validationBase.extendModules {
      modules = [ { my.hostname = lib.mkForce hostname; } ];
    });
  rejectsUsername = username:
    rejectedWith usernameFormatMessage (validationBase.extendModules {
      modules = [ { my.username = lib.mkForce username; } ];
    });
  rejectsUserlistEntry = username:
    rejectedWith userlistFormatMessage (validationBase.extendModules {
      modules = [ { my.userlist = [ "test-user" username ]; } ];
    });

  longName = length: builtins.concatStringsSep "" (builtins.genList (_: "a") length);
in
{
  hostname-validation =
    assert builtins.all rejectsHostname [
      "Bad_Host"
      "-leading"
      "trailing-"
      "mooling-laptop.example"
      "localhost"
      (longName 64)
    ];
    assert !(rejectsHostname "mooling-laptop");
    true;
  username-validation =
    assert builtins.all rejectsUsername [
      "Bad User"
      "1user"
      "-user"
      "user.name"
      (longName 33)
    ];
    assert !(rejectsUsername "mooling");
    assert !(rejectsUsername "_service");
    true;
  userlist-validation =
    assert rejectsUserlistEntry "Bad User";
    assert rejectsUserlistEntry "user.name";
    assert !(rejectedWith userlistFormatMessage validationBase);
    true;
}
