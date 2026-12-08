# Helpers for writing Hyprland's Lua config, shared by hyprland.nix and the
# host-specific Hyprland files in home/hosts.
{ lib, pkgs }:
rec {
  runapp = lib.getExe pkgs.runapp;
  mainmod = "SUPER";
  mkRaw = lib.generators.mkLuaInline;
  flattenLua = lib.strings.replaceStrings [ "\n" "\r" "\t" "  " ] [ "" "" "" "" ];
  mkRawLong = string: mkRaw (flattenLua string);
  bind = args: { _args = args; };
  bindl = args: bind (args ++ [ { locked = true; } ]);
  bindr = args: bind (args ++ [ { release = true; } ]);
  # Repeating while held.
  binde = args: bind (args ++ [ { repeating = true; } ]);
  # Locked and repeating while held, e.g. for volume and brightness keys.
  bindel =
    args:
    bind (
      args
      ++ [
        {
          locked = true;
          repeating = true;
        }
      ]
    );
  bindm = args: bind (args ++ [ { mouse = true; } ]);

  keys = keys: lib.concatStringsSep " + " keys;
  mkeys = akeys: keys ([ mainmod ] ++ akeys);
  mkey = key: mkeys [ key ];

  exec = cmd: mkRaw "hl.dsp.exec_cmd(\"${cmd}\")";
  rexec = cmd: exec "${runapp} ${cmd}";

  # An `on` entry that runs the commands once Hyprland has started.
  onStart =
    cmds:
    let
      tabbed = map (s: "\thl.exec_cmd(\"${s}\")") cmds;
      lines = lib.concatStringsSep "\n" tabbed;
    in
    {
      _args = [
        "hyprland.start"
        (mkRaw ''
          function()
            ${lines}
          end'')
      ];
    };

  # Lua table for a monitor from config.monitors, as passed to hl.monitor.
  # Uses monitor description by default if set, otherwise name (e.g. DP-2)
  monitorRule =
    m:
    let
      resolution = "${toString m.width}x${toString m.height}@${toString m.refreshRate}";
      position = "${toString m.x}x${toString m.y}";
      monitorString = if m.desc != null then "desc:${m.desc}" else "${m.name}";
    in
    if m.enabled then
      ''
        {
          disabled = false,
          output = "${monitorString}",
          mode = "${resolution}",
          position = "${position}",
          scale = "${lib.toString m.scale}",
          vrr = ${lib.toString m.vrr},
        }''
    else
      ''
        {
          disabled = true,
          output = "${monitorString}",
        }'';
}
