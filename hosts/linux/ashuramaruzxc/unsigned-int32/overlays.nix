{ pkgs, ... }:
{
  nixpkgs.overlays = [
    (final: prev: {
      pinentry-qt = prev.pinentry-qt.override { qt6 = final.kdePackages; };

      gtk-nocsd = prev.gtk-nocsd.overrideAttrs (old: {
        makeFlags = final.lib.lists.remove "NODOC=1" old.makeFlags;
        postInstall = (old.postInstall or "") + ''
          install -Dm644 README.md "$out/share/doc/gtk-nocsd/README.md"
        '';
      });

      gtk3-nocsd = final.gtk-nocsd;
      libgtk-nocsd0 = final.gtk-nocsd;
      libgtk3-nocsd0 = final.gtk-nocsd;
    })
  ];

  environment = {
    systemPackages = [ pkgs.gtk-nocsd ];
    sessionVariables.LD_PRELOAD = "${pkgs.gtk-nocsd}/lib/libgtk-nocsd.so";
  };
}
