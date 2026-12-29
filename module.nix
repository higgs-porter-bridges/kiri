{ self }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.kiri;

  themixTheme =
    if cfg.theme != null then
      cfg.theme
    else if cfg.themix.enable && (config ? themix) && (config.themix.enable or false) then
      config.themix.resolved or { }
    else
      { };

  themeColors = themixTheme.colors or { };
  themeFonts = themixTheme.fonts or { };
  themeOpacity = themixTheme.opacity or { };

  resolvedColors = themeColors // cfg.colors;

  resolvedSettings = {
    glassAlpha = if cfg.glassAlpha != null then cfg.glassAlpha else (themeOpacity.terminal or null);
    fontSans =
      if cfg.fonts.sans != null then cfg.fonts.sans else ((themeFonts.sansSerif or { }).name or null);
    fontMono =
      if cfg.fonts.mono != null then cfg.fonts.mono else ((themeFonts.monospace or { }).name or null);
    fontIcon = cfg.fonts.icon;
    barWidth = cfg.bar.width;
    barMargin = cfg.bar.margin;
    barRadius = cfg.bar.radius;
    launcherGlyph = cfg.bar.launcherGlyph;
    showAudioWave = cfg.bar.audioWave;
    clock24h = cfg.clock.use24Hour;
    terminal = cfg.terminal;
  };
in
{
  options.programs.kiri = {
    enable = lib.mkEnableOption "kiri desktop shell";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.kiri;
      defaultText = lib.literalExpression "inputs.kiri.packages.\${pkgs.stdenv.hostPlatform.system}.kiri";
      description = "Base kiri package to configure.";
    };

    finalPackage = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      description = "Final configured kiri package with colors and settings applied.";
    };

    themix.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Automatically inherit palette, fonts, and opacity from `config.themix.resolved`
        when the themix NixOS module is enabled.
      '';
    };

    theme = lib.mkOption {
      type = lib.types.nullOr (lib.types.attrsOf lib.types.anything);
      default = null;
      description = ''
        Optional themix-resolved theme attrset (e.g. `config.themix.resolved` or
        `themix.lib.resolveTheme { ... }`). Takes precedence over auto-detected themix
        and yields to explicit `programs.kiri.{colors,fonts,glassAlpha}` overrides.
      '';
    };

    colors = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      description = "Hex color token overrides merged over the active theme or built-in Carbonfox palette.";
    };

    glassAlpha = lib.mkOption {
      type = lib.types.nullOr (lib.types.numbers.between 0.0 1.0);
      default = null;
      description = "Base translucency for frosted glass surfaces (0.0 to 1.0). Defaults to `theme.opacity.terminal` or `0.42`.";
    };

    fonts = {
      sans = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "UI sans-serif font family. Defaults to `theme.fonts.sansSerif.name` or `Noto Sans`.";
      };

      mono = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Monospace font family (used in launcher shell mode). Defaults to `theme.fonts.monospace.name` or `0xProto Nerd Font`.";
      };

      icon = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Nerd Font family used for bar glyphs. Defaults to `0xProto Nerd Font Propo`.";
      };
    };

    bar = {
      width = lib.mkOption {
        type = lib.types.ints.positive;
        default = 38;
        description = "Vertical status rail width in pixels.";
      };

      margin = lib.mkOption {
        type = lib.types.ints.unsigned;
        default = 10;
        description = "Outer margin around the status bar and attached drawers in pixels.";
      };

      radius = lib.mkOption {
        type = lib.types.ints.unsigned;
        default = 10;
        description = "Corner radius of the status bar outer edge in pixels.";
      };

      launcherGlyph = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Glyph displayed in the top launcher trigger button.";
      };

      audioWave = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Show the live cava audio spectrum shader along the rail during playback.";
      };
    };

    clock.use24Hour = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Use 24-hour time in the rail clock (set false for 12-hour format).";
    };

    terminal = lib.mkOption {
      type = lib.types.str;
      default = "ghostty";
      description = "Fallback terminal binary for launcher shell commands when `TERMINAL` is unset.";
    };

    service = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Install and enable the `kiri` systemd user service.";
      };

      target = lib.mkOption {
        type = lib.types.str;
        default = "graphical-session.target";
        description = "Systemd user target that starts and stops `kiri.service`.";
      };
    };

    polkit.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable `security.polkit` for the built-in authentication dialog.";
    };

    upower.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable `services.upower` for wireless peripheral battery reporting.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.kiri.finalPackage = cfg.package.override {
      colors = resolvedColors;
      settings = resolvedSettings;
    };

    environment.systemPackages = [ cfg.finalPackage ];

    security.polkit.enable = lib.mkIf cfg.polkit.enable true;
    services.upower.enable = lib.mkIf cfg.upower.enable true;

    systemd.user.services.kiri = lib.mkIf cfg.service.enable {
      description = "kiri Wayland desktop shell";
      after = [ cfg.service.target ];
      partOf = [ cfg.service.target ];
      wantedBy = [ cfg.service.target ];
      # Inherit the graphical session PATH imported by the compositor so the app
      # launcher, shell commands, and optional helpers like raito resolve normally.
      enableDefaultPath = false;
      unitConfig = {
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      serviceConfig = {
        ExecStart = "${lib.getExe cfg.finalPackage} --no-duplicate";
        Restart = "on-failure";
        RestartSec = 1;
        TimeoutStopSec = 5;
        # Keep detached apps launched from AppLauncher alive when kiri restarts on rebuild.
        KillMode = "process";
      };
    };
  };
}
