# nix eval --offline --impure --json --expr 'import ./tests/display-protocol-eval.nix { flake = builtins.getFlake ("path:" + toString ./.); }'
{ flake }:

let
  lib = flake.inputs.nixpkgs.lib;
  base = flake.nixosConfigurations.vmware;
  evaluate = host: compositor: login: (base.extendModules {
    modules = [ {
      my.displayProtocol = lib.mkForce host;
      provide.my.compositorDisplayProtocol = lib.mkForce compositor;
      provide.my.loginManagerDisplayProtocol = lib.mkForce login;
    } ];
  }).config;
  failures = c: map (a: a.message) (builtins.filter (a: !a.assertion) c.assertions);
  valid = c: failures c == [ ];
  hasFailure = c: message: builtins.elem message (failures c);
  hostError = protocol: "Host require ${protocol} display protocol.";
  loginError = "Set config.my.displayProtocol to 'auto' to allow different display protocol with Compositor Layer.";
  autoError = "'auto' can be only declared in config.my.displayProtocol.";
  unknownWarning = "Unknown display protocol, use on your own risk.";
  unknown = evaluate "auto" "future" "wayland";
  laptop = flake.nixosConfigurations.mooling-laptop;
  smartdWithProtocol = noDisplay: compositor: login: (laptop.extendModules {
    modules = [ {
      my.noDisplay = lib.mkForce noDisplay;
      provide.my.compositorDisplayProtocol = lib.mkForce compositor;
      provide.my.loginManagerDisplayProtocol = lib.mkForce login;
    } ];
  }).config.services.smartd.notifications;
  smartdWayland = smartdWithProtocol false "wayland" "x11";
  smartdX11 = smartdWithProtocol false "x11" "wayland";
  smartdHeadless = smartdWithProtocol true (throw "headless compositor protocol was evaluated") "wayland";
in
{
  internal-namespace =
    assert !(base.options.my ? compositorDisplayProtocol);
    assert !(base.options.my ? loginManagerDisplayProtocol);
    assert !(base.options.my ? desktopImplementationLoaded);
    assert base.options.provide.my ? compositorDisplayProtocol;
    assert base.options.provide.my ? loginManagerDisplayProtocol;
    assert base.options.provide.my ? desktopImplementationLoaded;
    true;
  default-auto = assert base.config.my.displayProtocol == "auto"; true;
  auto-mixed = assert valid (evaluate "auto" "wayland" "x11"); assert valid (evaluate "auto" "x11" "wayland"); true;
  explicit-matching = assert valid (evaluate "wayland" "wayland" "wayland"); assert valid (evaluate "x11" "x11" "x11"); true;
  compositor-mismatch = assert hasFailure (evaluate "wayland" "x11" "wayland") (hostError "wayland"); assert hasFailure (evaluate "x11" "wayland" "x11") (hostError "x11"); true;
  login-mismatch = assert hasFailure (evaluate "wayland" "wayland" "x11") loginError; assert hasFailure (evaluate "x11" "x11" "wayland") loginError; true;
  auto-forbidden-in-sublayers = assert hasFailure (evaluate "auto" "auto" "wayland") autoError; assert hasFailure (evaluate "auto" "wayland" "auto") autoError; true;
  unknown-auto-warns = assert valid unknown; assert builtins.elem unknownWarning unknown.warnings; true;
  unknown-requires-auto = assert hasFailure (evaluate "wayland" "future" "wayland") (hostError "wayland"); assert hasFailure (evaluate "x11" "x11" "future") loginError; true;
  missing-declaration = assert hasFailure (evaluate "auto" null "wayland") "The compositor and login manager must each declare a display protocol."; true;
  smartd-session-protocol =
    assert !smartdWayland.x11.enable;
    assert smartdX11.x11.enable;
    assert smartdWayland.systembus-notify.enable;
    assert smartdX11.systembus-notify.enable;
    assert smartdWayland.wall.enable;
    assert smartdX11.wall.enable;
    assert !smartdHeadless.x11.enable;
    assert smartdHeadless.systembus-notify.enable;
    assert smartdHeadless.wall.enable;
    true;
}
