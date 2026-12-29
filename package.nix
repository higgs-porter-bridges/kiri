{
  lib,
  pkgs,
  colors ? { },
  settings ? { },
}:
let
  defaultColors = import ./colors.nix;

  # Normalize hex strings to "#rrggbb" (accepts optional leading '#').
  normalizeHex =
    hex:
    let
      raw = lib.removePrefix "#" hex;
    in
    "#${raw}";

  userColors = lib.mapAttrs (_: normalizeHex) colors;

  resolvedColors =
    let
      merged = defaultColors // userColors;
    in
    merged
    // {
      sel1 = userColors.sel1 or (if userColors ? hover then userColors.hover else defaultColors.sel1);
      comment =
        userColors.comment or (if userColors ? muted then userColors.muted else defaultColors.comment);
    };

  defaultSettings = {
    glassAlpha = 0.42;
    fontSans = "Noto Sans";
    fontMono = "0xProto Nerd Font";
    fontIcon = "0xProto Nerd Font Propo";
    barWidth = 38;
    barMargin = 10;
    barRadius = 10;
    launcherGlyph = "";
    showAudioWave = true;
    clock24h = true;
    terminal = "ghostty";
  };

  cfg = defaultSettings // (lib.filterAttrs (_: v: v != null) settings);

  colorsQml = pkgs.writeText "Colors.qml" (
    ''
      pragma Singleton
      import QtQuick
      import Quickshell

      Singleton {
    ''
    + lib.concatMapAttrsStringSep "\n" (
      name: color: "    readonly property color ${name}: ${builtins.toJSON color}"
    ) resolvedColors
    + "\n}\n"
  );

  configQml = pkgs.writeText "Config.qml" ''
    pragma Singleton
    import QtQuick
    import Quickshell

    Singleton {
        readonly property real glassAlpha: ${toString cfg.glassAlpha}
        readonly property string fontSans: ${builtins.toJSON cfg.fontSans}
        readonly property string fontMono: ${builtins.toJSON cfg.fontMono}
        readonly property string fontIcon: ${builtins.toJSON cfg.fontIcon}
        readonly property int barWidth: ${toString cfg.barWidth}
        readonly property int barMargin: ${toString cfg.barMargin}
        readonly property int barRadius: ${toString cfg.barRadius}
        readonly property string launcherGlyph: ${builtins.toJSON cfg.launcherGlyph}
        readonly property bool showAudioWave: ${lib.boolToString cfg.showAudioWave}
        readonly property bool clock24h: ${lib.boolToString cfg.clock24h}
        readonly property string terminal: ${builtins.toJSON cfg.terminal}
    }
  '';

  shellConfig = pkgs.runCommand "kiri-config" { } ''
    cp -r ${./config} $out
    chmod -R u+w $out
    cp ${colorsQml} $out/services/Colors.qml
    cp ${configQml} $out/services/Config.qml

    mkdir -p $out/fonts
    ln -s "${pkgs.material-symbols}/share/fonts/truetype/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf" \
      $out/fonts/MaterialSymbolsRounded.ttf

    for frag in "$out"/shaders/*.frag; do
      [ -e "$frag" ] || continue
      ${lib.getExe' pkgs.qt6.qtshadertools "qsb"} --qt6 "$frag" -o "$frag.qsb"
    done
  '';
in
pkgs.runCommand "kiri"
  {
    nativeBuildInputs = [ pkgs.makeWrapper ];
    passthru = {
      configDir = shellConfig;
      colors = resolvedColors;
      settings = cfg;
    };
    meta = {
      description = "Frosted-glass Wayland desktop shell for Niri built with Quickshell";
      homepage = "https://github.com/higgs-porter-bridges/kiri";
      mainProgram = "kiri";
      platforms = lib.platforms.linux;
    };
  }
  ''
    mkdir -p $out/bin
    makeWrapper ${lib.getExe pkgs.quickshell} $out/bin/kiri \
      --prefix PATH : ${lib.makeBinPath [ pkgs.cava ]} \
      --add-flags "--path ${shellConfig}"
    ln -s kiri $out/bin/qs
  ''
