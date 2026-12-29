{ pkgs, ... }:

let
  deepLinks = {
    "x-scheme-handler/opencode" = [ "ai.opencode.desktop.desktop" ];
  };
in
{
  home.packages = [ pkgs.opencode-desktop ];

  xdg.mimeApps = {
    associations.added = deepLinks;
    defaultApplications = deepLinks;
  };
}
