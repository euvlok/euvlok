{ lib, ... }: { rum.programs.fastfetch.settings = lib.importJSON ./settings.json; }
