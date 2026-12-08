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
in
{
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
    ];
  };
}
