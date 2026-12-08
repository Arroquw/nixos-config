{
  config,
  self,
  lib,
  pkgs,
  ...
}:
let
  inherit (pkgs.stdenv.hostPlatform) system;
  inherit (import ../../common/desktop/hypr/lib.nix { inherit lib pkgs; })
    mkRaw
    bindm
    keys
    onStart
    ;
  push-to-talk = lib.getExe' self.packages.${system}.wayland-push-to-talk "push-to-talk";
in
{
  wayland.windowManager.hyprland.settings = {
    config.misc.mouse_move_enables_dpms = false;

    on = [
      (onStart [
        "/run/current-system/sw/bin/steam"
        # Wait for noctalia's tray (StatusNotifierWatcher) first: Electron only
        # registers its tray icon once, at startup
        "${lib.getExe' pkgs.glib "gdbus"} wait --session --timeout 120 org.kde.StatusNotifierWatcher; exec ${lib.getExe' config.programs.discord.package "discord"}"
        "${push-to-talk} -v -k BTN_EXTRA -n Pause /dev/input/by-id/usb-Logitech_USB_Receiver-if02-event-mouse"
        "${push-to-talk} -v -k KEY_PAUSE -n Pause /dev/input/by-id/usb-SONiX_USB_DEVICE-event-kbd"
      ])
    ];

    # Discord push-to-talk
    bind = [
      (bindm [
        (keys [ "mouse:276" ])
        (mkRaw ''hl.dsp.pass({window = "class:^(discord)$"})'')
      ])
    ];

    window_rule = [
      {
        match.class = "discord";
        opacity = "0.96";
        workspace = "5 silent";
      }
      {
        match.class = "steam";
        workspace = "5 silent";
      }
      {
        match.title = "Alt1 Lite app";
        tag = "+alt1app";
      }
      {
        match.tag = "alt1app";
        no_max_size = true;
        float = true;
        no_blur = true;
        no_initial_focus = true;
        border_size = 0;
        immediate = true;
        allows_input = true;
      }
      {
        match.title = "Alt1Lite overlay window";
        tag = "+alt1overlay";
      }
      {
        match.tag = "alt1overlay";
        pin = true;
        no_focus = true;
        no_initial_focus = true;
        no_follow_mouse = true;
        no_blur = true;
        border_size = 0;
        fullscreen_state = "-1 2";
        float = true;
        size = [
          2560
          1390
        ];
        persistent_size = true;
        suppress_event = "activate activatefocus fullscreen";
        render_unfocused = true;
        workspace = 1;
      }
      {
        match.class = "rs2client.exe";
        tile = true;
        workspace = 1;
        idle_inhibit = "always";
      }
      {
        match.tag = "alt1";
        workspace = 1;
      }
      {
        match.class = "jagexlauncher.exe";
        workspace = 3;
      }
      {
        match.class = "runescape.exe";
        render_unfocused = true;
      }
      {
        match = {
          title = "GeForce NOW.*";
          class = "msedge-.*";
        };
        fullscreen_state = "-1 2";
        no_shortcuts_inhibit = true;
        suppress_event = "fullscreen";
      }
      {
        match.title = "Heroes of the Storm";
        suppress_event = "fullscreen";
        fullscreen_state = "-1 2";
        workspace = 1;
      }
      {
        match.title = "Factorio";
        content = "game";
      }
    ];
  };
}
