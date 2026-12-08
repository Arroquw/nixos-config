{ config, ... }:
{
  # Only the work laptop has a battery, a backlight and the work mounts.
  noctalia.extraBarWidgets = [
    "work-mounts"
    "battery"
    "brightness"
  ];

  programs.noctalia.settings.widget."work-mounts" = {
    type = "custom_button";
    glyph = "disc";
    tooltip = "Restart work mounts";
    actions.left = "exec ${config.home.homeDirectory}/restart_mounts.sh";
  };
}
