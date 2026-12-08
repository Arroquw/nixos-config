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

  # Laptop panels (eDP-*) are switched off while the lid is closed, as long as
  # another monitor is connected. Otherwise Hyprland keeps them enabled, which
  # also stops DPMS from waking the external monitors.
  # Also run on monitor changes: unplugging the dock with the lid closed would
  # otherwise leave no monitor at all, which crashes hyprlock and Firefox.
  internalMonitors = lib.filter (
    m: m.enabled && m.name != null && lib.hasPrefix "eDP" m.name
  ) config.monitors;

  lidSwitch =
    let
      hyprctl = lib.getExe' pkgs.hyprland "hyprctl";
      jq = lib.getExe pkgs.jq;
    in
    pkgs.writeShellScript "lid-switch" ''
      # Usage: lid-switch [open|close]; reads the lid state when omitted.
      state=''${1:-}
      if [ -z "$state" ]; then
        state=open
        grep -qs closed /proc/acpi/button/lid/*/state && state=close
      fi

      if [ "$state" = close ] &&
        ${hyprctl} monitors -j |
          ${jq} -e 'map(select(.name | startswith("eDP") | not)) | length > 0' >/dev/null; then
        ${lib.concatMapStrings (m: ''
          ${hyprctl} eval 'hl.monitor({ disabled = true, output = "${m.name}" })'
        '') internalMonitors}
      else
        ${lib.concatMapStrings (m: ''
          ${hyprctl} eval 'hl.monitor(${flattenLua (monitorRule m)})'
        '') internalMonitors}
      fi
    '';

  brightnessctl = lib.getExe' pkgs.brightnessctl "brightnessctl";
  systemctl = lib.getExe' pkgs.systemd "systemctl";
  busctl = lib.getExe' pkgs.systemd "busctl";

  # Same lock timeout as home/common/desktop/hypr/hypridle.nix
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
    # Dim the backlight shortly before locking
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
      # The lid switch only fires on change, so handle starting with it closed.
      (onStart [ "${lidSwitch}" ])
    ]
    ++
      map
        (event: {
          _args = [
            event
            (mkRaw ''function() hl.exec_cmd("${lidSwitch}") end'')
          ];
        })
        [
          "monitor.added"
          "monitor.removed"
        ];

    bind = [
      (bindl [
        "switch:on:Lid Switch"
        (exec "${lidSwitch} close")
      ])
      (bindl [
        "switch:off:Lid Switch"
        (exec "${lidSwitch} open")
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
