{ pkgs, ... }:

{
  home.packages = [
    # Select WeChat's input method without changing other Qt applications.
    (pkgs.symlinkJoin {
      name = "wechat-with-fcitx5";
      paths = [ pkgs.wechat ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        wrapProgram "$out/bin/wechat" --set QT_IM_MODULE fcitx5
      '';
      meta = pkgs.wechat.meta;
    })
  ];
}
