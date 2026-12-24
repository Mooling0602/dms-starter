{ pkgs, ... }:

{
  home.packages = [
    # Qt 6 FileDialog exposes selectedFile rather than fileUrl.
    (pkgs.kdePackages.krecorder.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        substituteInPlace src/contents/ui/RecordingListPage.qml \
          --replace-fail 'fileUrl.toString()' 'selectedFile.toString()'
      '';
    }))
  ];
}
