{
  lib,
  pkgs,
  ...
}:
let
  timeUntilLock = 5 * 60;
  timeUntilScreenOff = timeUntilLock + 30;

  hyprctl = "${lib.getExe' pkgs.hyprland "hyprctl"}";
  loginctl = "${lib.getExe' pkgs.systemd "loginctl"}";

  dpms_cmd = action: "${hyprctl} dispatch \"hl.dsp.dpms({action = '${action}'})\"";
in
{
  services = {
    wlsunset = {
      enable = true;
      latitude = "51.5";
      longitude = "5.4";
      temperature.night = 3500;
    };

    cliphist = {
      enable = true;
      systemdTargets = "hyprland-session.target";
    };

    hypridle = {
      enable = true;
      settings = {
        general = {
          lock_cmd = "${lib.getExe' pkgs.procps "pgrep"} hyprlock || ${lib.getExe' pkgs.hyprlock "hyprlock"}"; # avoid starting multiple hyprlock instances.
          before_sleep_cmd = "${loginctl} lock-session"; # lock before suspend.
          after_sleep_cmd = dpms_cmd "on";
        };

        listener = [
          {
            timeout = timeUntilLock;
            on-timeout = "${lib.getExe' pkgs.procps "pgrep"} hyprlock ||  ${loginctl} lock-session"; # lock screen when timeout has passed, don't lock when hyprlock was manually started
          }

          {
            timeout = timeUntilScreenOff;
            on-timeout = dpms_cmd "off";
            on-resume = dpms_cmd "on";
          }
        ];
      };
    };
  };
}
