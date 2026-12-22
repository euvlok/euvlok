{
  lib,
  pkgs,
  ...
}:
{
  environment.localBinInPath = true;
  environment.sessionVariables = {
    XDG_DATA_HOME = "\${HOME}/.local/share";
    XDG_CACHE_HOME = "\${HOME}/.cache";
    XDG_CONFIG_HOME = "\${HOME}/.config";
    XDG_STATE_HOME = "\${HOME}/.local/state";
    XDG_DATA_DIRS = [ "\${HOME}/.local/share/.icons" ];
  };

  euvlok.nixos.locale = {
    enable = true;
    timeZone = "Europe/Warsaw";
    extraLocaleSettings = {
      LC_MEASUREMENT = "pl_PL.UTF-8";
      LC_MONETARY = "pl_PL.UTF-8";
      LC_TIME = "pl_PL.UTF-8";
      LC_PAPER = "pl_PL.UTF-8";
      LC_ADDRESS = "pl_PL.UTF-8";
      LC_TELEPHONE = "pl_PL.UTF-8";
    };
  };

  i18n = {
    extraLocales = [
      "pl_PL.UTF-8/UTF-8"
      "uk_UA.UTF-8/UTF-8"
      "ru_RU.UTF-8/UTF-8"
      "ja_JP.UTF-8/UTF-8"
      "fr_FR.UTF-8/UTF-8"
    ];
    inputMethod = {
      enable = true;
      type = "fcitx5";
      fcitx5 = {
        waylandFrontend = true;
        addons = lib.attrsets.attrValues {
          inherit (pkgs) fcitx5-gtk fcitx5-mozc;
        };
      };
    };
  };

  fonts.fontconfig = {
    # Override Plasma's defaultFonts additions (Hack, Noto Sans Mono, duplicate Noto)
    defaultFonts = lib.modules.mkForce {
      monospace = [
        "Berkeley Maple NF"
        "Maple Mono NF CN"
        "Noto Sans Mono CJK JP"
      ];
      sansSerif = [
        "Atkinson Hyperlegible Next"
        "Noto Sans"
        "Noto Sans CJK JP"
      ];
      serif = [
        "NotoSerif Nerd Font"
        "Noto Serif"
        "Noto Serif CJK JP"
      ];
      emoji = [ "Noto Color Emoji" ];
    };

    localConf = ''
      <?xml version="1.0"?>
      <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
      <fontconfig>
        <!-- BerkeleyMapleNF upright non-Regular weights lack isFixedPitch -->
        <match target="scan">
          <test name="family"><string>Berkeley Maple NF</string></test>
          <edit name="spacing" mode="assign"><int>100</int></edit>
        </match>
        <match target="font">
          <test name="family"><string>Berkeley Maple NF</string></test>
          <edit name="spacing" mode="assign"><int>100</int></edit>
        </match>

        <!-- Override Courier New (corefonts) and Courier with the monospace stack -->
        <match target="pattern">
          <test name="family" compare="eq"><string>Courier New</string></test>
          <edit name="family" mode="assign" binding="strong"><string>monospace</string></edit>
        </match>
        <match target="pattern">
          <test name="family" compare="eq"><string>Courier</string></test>
          <edit name="family" mode="assign" binding="strong"><string>monospace</string></edit>
        </match>

        <!-- Map CSS generics and macOS/Windows UI stacks -->
        <match target="pattern">
          <test name="family" compare="eq"><string>ui-monospace</string></test>
          <edit name="family" mode="assign" binding="strong"><string>monospace</string></edit>
        </match>
        <match target="pattern">
          <test name="family" compare="eq"><string>ui-serif</string></test>
          <edit name="family" mode="assign" binding="strong"><string>serif</string></edit>
        </match>
        <match target="pattern">
          <test name="family" compare="eq"><string>ui-sans-serif</string></test>
          <edit name="family" mode="assign" binding="strong"><string>sans-serif</string></edit>
        </match>
        <match target="pattern">
          <test name="family" compare="eq"><string>system-ui</string></test>
          <edit name="family" mode="assign" binding="strong"><string>sans-serif</string></edit>
          <edit name="genericfamily" mode="assign"><const>sans-serif</const></edit>
        </match>
        <match target="pattern">
          <test name="family" compare="eq"><string>-apple-system</string></test>
          <edit name="family" mode="assign" binding="strong"><string>sans-serif</string></edit>
        </match>
        <match target="pattern">
          <test name="family" compare="eq"><string>BlinkMacSystemFont</string></test>
          <edit name="family" mode="assign" binding="strong"><string>sans-serif</string></edit>
        </match>
        <!-- Keep Segoe UI and Cantarell off Noto Sans Arabic UI (fontconfig system-ui quirk) -->
        <match target="pattern">
          <test name="family" compare="eq"><string>Segoe UI</string></test>
          <edit name="family" mode="assign" binding="strong"><string>sans-serif</string></edit>
          <edit name="genericfamily" mode="assign"><const>sans-serif</const></edit>
        </match>
        <match target="pattern">
          <test name="family" compare="eq"><string>Cantarell</string></test>
          <edit name="family" mode="assign" binding="strong"><string>sans-serif</string></edit>
          <edit name="genericfamily" mode="assign"><const>sans-serif</const></edit>
        </match>

        <!-- Bind common monospace names strongly ahead of 49-sansserif.conf's fallback -->
        <match target="pattern">
          <test name="family" compare="eq"><string>Menlo</string></test>
          <edit name="family" mode="append" binding="strong"><string>monospace</string></edit>
        </match>
        <match target="pattern">
          <test name="family" compare="eq"><string>Monaco</string></test>
          <edit name="family" mode="append" binding="strong"><string>monospace</string></edit>
        </match>
        <match target="pattern">
          <test name="family" compare="eq"><string>SF Mono</string></test>
          <edit name="family" mode="append" binding="strong"><string>monospace</string></edit>
        </match>
        <match target="pattern">
          <test name="family" compare="eq"><string>SFMono-Regular</string></test>
          <edit name="family" mode="append" binding="strong"><string>monospace</string></edit>
        </match>
        <match target="pattern">
          <test name="family" compare="eq"><string>Consolas</string></test>
          <edit name="family" mode="append" binding="strong"><string>monospace</string></edit>
        </match>
        <match target="pattern">
          <test name="family" compare="eq"><string>Source Code Pro</string></test>
          <edit name="family" mode="append" binding="strong"><string>monospace</string></edit>
        </match>
        <match target="pattern">
          <test name="family" compare="eq"><string>Fira Code</string></test>
          <edit name="family" mode="append" binding="strong"><string>monospace</string></edit>
        </match>

        <!-- Map SF Pro names to the installed macOS SFNS font -->
        <alias binding="strong">
          <family>SF Pro</family>
          <prefer><family>System Font</family></prefer>
        </alias>
        <alias binding="strong">
          <family>SF Pro Text</family>
          <prefer><family>System Font</family></prefer>
        </alias>
        <alias binding="strong">
          <family>SF Pro Display</family>
          <prefer><family>System Font</family></prefer>
        </alias>

        <!-- Map Japanese sans aliases to static Noto Sans CJK JP -->
        <alias binding="strong">
          <family>Noto Sans JP</family>
          <prefer><family>Noto Sans CJK JP</family></prefer>
        </alias>
        <alias binding="strong">
          <family>Source Han Sans</family>
          <prefer><family>Noto Sans CJK JP</family></prefer>
        </alias>
        <alias binding="strong">
          <family>Hiragino Sans</family>
          <prefer><family>Noto Sans CJK JP</family></prefer>
        </alias>
        <alias binding="strong">
          <family>Hiragino Kaku Gothic ProN</family>
          <prefer><family>Noto Sans CJK JP</family></prefer>
        </alias>
        <alias binding="strong">
          <family>Yu Gothic</family>
          <prefer><family>Noto Sans CJK JP</family></prefer>
        </alias>
        <alias binding="strong">
          <family>Meiryo</family>
          <prefer><family>Noto Sans CJK JP</family></prefer>
        </alias>
        <alias binding="strong">
          <family>MS PGothic</family>
          <prefer><family>Noto Sans CJK JP</family></prefer>
        </alias>
      </fontconfig>
    '';
  };
}
