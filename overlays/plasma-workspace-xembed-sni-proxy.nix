final: prev:

{
  kdePackages = prev.kdePackages.overrideScope (
    _: kdePrev:
    {
      plasma-workspace = kdePrev.plasma-workspace.overrideAttrs (oldAttrs: {
        patches = (oldAttrs.patches or [ ]) ++ [
          ../patches/plasma-workspace-xembed-sni-proxy-bounding-shape.patch
        ];
      });
    }
  );
}
