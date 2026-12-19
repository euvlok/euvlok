{ providerInputs }:
{ config, ... }:
{
  imports = [ providerInputs.flake-parts.flakeModules.easyOverlay ];

  # easyOverlay owns the local overlay; the full overlay adds the independent
  # package sets and upstream fixes around it
  flake.overlays.packages = config.flake.overlays.default;

  perSystem =
    {
      config,
      final,
      pkgs,
      lib,
      ...
    }:
    let
      firefoxPlatforms = (lib.trivial.importJSON ../../lib/firefox/unbranded/source.json).platforms;
    in
    {
      # Use final so dependencies, including the pinned NVIDIA driver, follow
      # overrides made by consumers of the generated overlay
      overlayAttrs = {
        catppuccin-gtk-fausto = final.callPackage ../../packages/catppuccin/gtk.nix { };
        catppuccin-konsole = final.callPackage ../../packages/catppuccin/konsole.nix { };
        catppuccin-userstyles = final.callPackage ../../packages/catppuccin/userstyles { };
        euro-office-desktopeditors = final.callPackage ../../packages/euro-office-desktopeditors.nix {
          upstream = pkgs.euro-office-desktopeditors;
        };
        linux-rt-upscaler = final.callPackage ../../packages/linux-rt-upscaler.nix { };
        lsfg-vk = final.callPackage ../../packages/lsfg-vk.nix {
          basePackage = final.callPackage (providerInputs.nixpkgs + /pkgs/by-name/ls/lsfg-vk/package.nix) { };
        };
        millennium-extendium = final.callPackage ../../packages/millennium/extendium.nix { };
        millennium-size-on-disk = final.callPackage ../../packages/millennium/size-on-disk.nix { };
        mitos = final.callPackage ../../packages/mitos.nix { };
        nvidia-driver = final.callPackage ../../packages/nvidia-driver.nix { };
      }
      // lib.attrsets.optionalAttrs (firefoxPlatforms ? ${pkgs.stdenvNoCC.hostPlatform.system}) {
        firefox-unbranded = final.callPackage ../../lib/firefox/unbranded { };
      }
      // lib.attrsets.optionalAttrs pkgs.stdenvNoCC.hostPlatform.isLinux {
        chatgpt = final.callPackage ../../slop/chatgpt/package.nix { };
      };

      # Keep the established flake package name and omit unsupported platforms
      packages =
        lib.attrsets.filterAttrs
          (
            _: package:
            lib.attrsets.isDerivation package && lib.meta.availableOn pkgs.stdenv.hostPlatform package
          )
          (
            lib.attrsets.removeAttrs config.overlayAttrs [ "catppuccin-gtk-fausto" ]
            // {
              catppuccin-gtk = config.overlayAttrs.catppuccin-gtk-fausto;
            }
          );
    };
}
