{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (import ../../common/desktop/hypr/lib.nix { inherit lib pkgs; })
    mkRaw
    flattenLua
    bindl
    bindel
    keys
    exec
    onStart
    monitorRule
    ;

  # eDP-* are switched off with the lid closed as long as another monitor is connected
  internalMonitors = lib.filter (
    m: m.enabled && m.name != null && lib.hasPrefix "eDP" m.name
  ) config.monitors;

  lidSwitch =
    let
      hyprctl = lib.getExe' pkgs.hyprland "hyprctl";
      jq = lib.getExe pkgs.jq;
      flock = lib.getExe' pkgs.util-linux "flock";
      logger = lib.getExe' pkgs.util-linux "logger";
    in
    pkgs.writeShellScript "lid-switch" ''
      # Usage: lid-switch [settle]. Always reads the real lid state.
      exec 9>"''${XDG_RUNTIME_DIR:-/tmp}/lid-switch.lock"
      ${flock} 9

      [ "''${1:-}" = settle ] && sleep 2

      want() {
        if grep -qs closed /proc/acpi/button/lid/*/state &&
          ${hyprctl} monitors -j |
            ${jq} -e 'map(select(.name | startswith("eDP") | not)) | length > 0' >/dev/null; then
          echo off
        else
          echo on
        fi
      }
      have() {
        ${hyprctl} monitors all -j |
          ${jq} -r --arg n "$1" 'map(select(.name == $n))[0].disabled | if . then "off" else "on" end'
      }

      # Recheck after applying
      for _ in 1 2 3 4 5; do
        target=$(want)
        changed=
        ${lib.concatMapStrings (m: ''
          if [ "$(have ${m.name})" != "$target" ]; then
            ${logger} -t lid-switch "turning ${m.name} $target"
            if [ "$target" = off ]; then
              ${hyprctl} eval 'hl.monitor({ disabled = true, output = "${m.name}" })' >/dev/null
            else
              ${hyprctl} eval 'hl.monitor(${flattenLua (monitorRule m)})' >/dev/null
            fi
            changed=1
          fi
        '') internalMonitors}
        [ -z "$changed" ] && exit 0
        sleep 1
      done
    '';

  brightnessctl = lib.getExe' pkgs.brightnessctl "brightnessctl";
  systemctl = lib.getExe' pkgs.systemd "systemctl";
  busctl = lib.getExe' pkgs.systemd "busctl";

  timeUntilLock = 5 * 60;
  timeUntilSuspend = 30 * 60;

  hibernateIfOnBattery = pkgs.writeShellScript "hibernate-if-on-battery" ''
    on_battery=$(${busctl} get-property org.freedesktop.UPower \
      /org/freedesktop/UPower org.freedesktop.UPower OnBattery)
    [ "$on_battery" = "b true" ] && exec ${systemctl} hibernate
  '';
in
{
  # Added to the shared idle listeners in home/common/desktop/hypr/hypridle.nix
  services.hypridle.settings.listener = [
    {
      timeout = timeUntilLock - 30;
      on-timeout = "${brightnessctl} s 30%";
      on-resume = "${brightnessctl} s 100%";
    }
    {
      timeout = timeUntilSuspend;
      on-timeout = "${hibernateIfOnBattery}";
    }
  ];

  wayland.windowManager.hyprland.settings = {
    config = {
      input.touchpad = {
        disable_while_typing = 1;
        natural_scroll = 1;
        clickfinger_behavior = 1;
        middle_button_emulation = 1;
        tap_to_click = 1;
      };

      gestures = [ "3, swipe, workspace" ];
    };

    on = [
      (onStart [ "${lidSwitch}" ])
    ]
    ++
      map
        (event: {
          _args = [
            event
            (mkRaw ''function() hl.exec_cmd("${lidSwitch} settle") end'')
          ];
        })
        [
          "monitor.added"
          "monitor.removed"
        ];

    bind = [
      (bindl [
        "switch:on:Lid Switch"
        (exec "${lidSwitch}")
      ])
      (bindl [
        "switch:off:Lid Switch"
        (exec "${lidSwitch}")
      ])
      (bindel [
        (keys [ "XF86MonBrightnessUp" ])
        (exec "${brightnessctl} set 10%+")
      ])
      (bindel [
        (keys [ "XF86MonBrightnessDown" ])
        (exec "${brightnessctl} set 10%-")
      ])
    ];
  };
}
