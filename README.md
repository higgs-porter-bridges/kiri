# kiri

Frosted-glass Wayland desktop shell for [Niri](https://github.com/YaLTeR/niri), built with [Quickshell](https://quickshell.outfoxxed.me/).

![kiri desktop overview](assets/overview.webp)

| Control Center | Audio Mixer | Power Menu |
| :---: | :---: | :---: |
| ![Control Center](assets/control-center.webp) | ![Audio Mixer](assets/audio-mixer.webp) | ![Power Menu](assets/power-menu.webp) |

## What's in it

- Vertical status rail with workspaces, system tray, MPRIS media pill, audio spectrum shader (`cava`), contextual indicators, and clock
- Application launcher with fuzzy frecency ranking, inline calculator, and `>` shell command runner
- Control center (network, Do Not Disturb, peripheral batteries via UPower, DDC/CI brightness via [raito](https://github.com/higgs-porter-bridges/raito), media controls)
- PipeWire audio mixer (outputs, inputs, per-app streams)
- Notification toasts and history drawer, OSD, power menu, and Polkit auth dialog

## Try it

```sh
nix run github:higgs-porter-bridges/kiri
```

## NixOS module

Add the flake input:

```nix
{
  inputs.kiri = {
    url = "github:higgs-porter-bridges/kiri";
    inputs.nixpkgs.follows = "nixpkgs";
  };
}
```

Import `inputs.kiri.nixosModules.default`:

```nix
{ inputs, ... }:
{
  imports = [ inputs.kiri.nixosModules.default ];

  programs.kiri = {
    enable = true;

    # Optional overrides (all have defaults):
    # bar.width = 38;
    # bar.audioWave = true;
    # clock.use24Hour = true;
    # terminal = "ghostty";
    # glassAlpha = 0.42;
    # colors.accent = "#78a9ff";
  };
}
```

The module installs `kiri` (and a `qs` alias), registers a `kiri` systemd user service bound to `graphical-session.target`, and enables Polkit and UPower.

### Theming with themix

If [themix](https://github.com/higgs-porter-bridges/themix) is enabled on the host, `kiri` picks up `config.themix.resolved` (colors, fonts, and `opacity.terminal`) automatically. You can also pass a theme attrset explicitly via `programs.kiri.theme`, or opt out with `programs.kiri.themix.enable = false`.

Without `themix`, `kiri` ships with a Carbonfox palette and accepts overrides via `programs.kiri.colors` (or `.override { colors = ...; settings = ...; }` on the package).

### Niri integration

IPC triggers for keybinds:

```sh
kiri ipc call launcher toggle
kiri ipc call notifications toggle
kiri ipc call controlCenter toggle
kiri ipc call audioMixer toggle
kiri ipc call power toggle
kiri ipc call brightness step 10
```

Layer rules for frosted blur (requires a Niri build with background blur):

```kdl
layer-rule {
    match namespace="^kiri-status-bar$"
    background-effect {
        blur true
        xray false
    }
    popups {
        background-effect {
            xray false
        }
    }
}

layer-rule {
    match namespace="^kiri-(app-launcher|audio-mixer|notifications|notification-center|control-center|osd|polkit)$"
    background-effect {
        xray false
    }
}

layer-rule {
    match namespace="^kiri-power-menu$"
    background-effect {
        xray false
        saturation 0.6
    }
}
```
