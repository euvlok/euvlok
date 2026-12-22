{ pkgs, ... }:
{
  nixpkgs.overlays = [
    (final: prev: {
      pinentry-qt = prev.pinentry-qt.override { qt6 = final.kdePackages; };

      gtk-nocsd = prev.gtk-nocsd.overrideAttrs (old: {
        version = "4.8-unstable-2026-11-03";
        src = final.fetchFromCodeberg {
          owner = "MorsMortium";
          repo = "GTK-NoCSD";
          rev = "5e933b813168e9bbf416d6b671633028c9980e93";
          hash = "sha256-Ebw2IUUpdAcKrDgg6XbusqBId6UuFGqAWw1BB3u8/7Y=";
        };
        # Delay libpango loading until GTK 3/4 is detected. Loading it
        # unconditionally breaks non-GTK GLib processes (re-execing them
        # without LD_PRELOAD) and leaves a dangling pointer after dlclose
        # because libpango lacks NODELETE.
        postPatch = (old.postPatch or "") + ''
          substituteInPlace Source/GTK-NoCSD.c \
            --replace-fail \
              $'\tif (o_pango_parse_markup == NULL) {\n\t\tLibrary = GTKNoCSDGetLibrary("libpango-1.0.so.0", true);\n\t\tLOAD_SYMBOL(Library, pango_parse_markup);\n\t\to_dlclose(Library);\n\t}\n' \
              "" \
            --replace-fail \
              $'\tif (GTKNoCSDGTKVersion != GTKNoCSDNewGTKVersion) {\n\t\tGTKNoCSDGTKVersion = GTKNoCSDNewGTKVersion;' \
              $'\tif (GTKNoCSDGTKVersion != GTKNoCSDNewGTKVersion) {\n\t\tGTKNoCSDGTKVersion = GTKNoCSDNewGTKVersion;\n\n\t\tif ((GTKNoCSDGTKVersion == 3 || GTKNoCSDGTKVersion == 4) &&\n\t\t\to_pango_parse_markup == NULL) {\n\t\t\tLibrary = GTKNoCSDGetLibrary("libpango-1.0.so.0", true);\n\t\t\tLOAD_SYMBOL(Library, pango_parse_markup);\n\t\t\to_dlclose(Library);\n\t\t}'
        '';
        makeFlags = final.lib.lists.remove "NODOC=1" old.makeFlags;
        postInstall = (old.postInstall or "") + ''
          install -Dm644 README.md "$out/share/doc/gtk-nocsd/README.md"
        '';
        # Nixpkgs 4.8 only adds glib and libadwaita to RUNPATH; newer
        # snapshots also dlopen libpango and libhandy by bare soname.
        postFixup = (old.postFixup or "") + ''
          patchelf --add-rpath \
            ${
              final.lib.strings.makeLibraryPath [
                final.pango
                final.libhandy
              ]
            } \
            "$out/lib/libgtk-nocsd.so.0"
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
