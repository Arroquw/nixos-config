{
  config,
  self,
  pkgs,
  lib,
  ...
}:
let
  inherit (pkgs.stdenv.hostPlatform) system;
  hyprshutdown = lib.getExe pkgs.hyprshutdown;
  inherit (import ./lib.nix { inherit lib pkgs; })
    mkRaw
    mkRawLong
    bind
    bindr
    bindm
    keys
    mkeys
    mkey
    exec
    rexec
    onStart
    monitorRule
    ;
in
{
  config = {
    input = {
      repeat_rate = 50;
      repeat_delay = 240;
      kb_layout = "us";
      kb_variant = "altgr-intl";
      kb_options = "compose:ralt";
      follow_mouse = 1;
      mouse_refocus = false;
      sensitivity = 0;
    };

    general = {
      layout = "dwindle";
      gaps_in = 1;
      gaps_out = 1;
      border_size = 2;
      "col.active_border" = "rgba(5e81acff)"; # 5e81ac ff
      "col.inactive_border" = "rgba(33333366)"; # 333333 66
      allow_tearing = true;
    };

    group = rec {
      insert_after_current = true;
      groupbar = {
        height = 10;
        scrolling = false;
        stacked = 1;
        text_color = "rgb(000000)";
        "col.active" = "rgba(2a4fc05e)"; # #2a4fc0 - these 4 are gradients so they blend in with the wallpaper
        "col.inactive" = "rgba(2527a55e)"; # #2527a5
        "col.locked_active" = "rgba(4a4aff5e)"; # #4a4aff
        "col.locked_inactive" = "rgba(152f755e)"; # #152f75
      };
      # use same colours for the borders, default config does this as well but with #ffff00, #777700, #ff5500, #775500
      "col.border_inactive" = groupbar."col.inactive";
      "col.border_active" = groupbar."col.active";
      "col.border_locked_inactive" = groupbar."col.locked_inactive";
      "col.border_locked_active" = groupbar."col.locked_active";
    };

    decoration = {
      rounding = 2;
      active_opacity = 0.99;
      inactive_opacity = 0.99;
      blur = {
        enabled = true;
        size = 8;
        passes = 3;
        ignore_opacity = true;
        new_optimizations = true;
      };
      shadow = {
        enabled = true;
        color = "rgba(a7caffff)"; # #a7caff
        range = 15;
        color_inactive = "rgba(00000050)"; # #000000
      };
    };

    animations = {
      enabled = true;
    };
    dwindle = {
      force_split = 0;
    };

    master = {
      new_on_top = true;
    };

    render = {
      direct_scanout = 1;
    };

    misc = {
      disable_hyprland_logo = true;
      disable_splash_rendering = true;
      key_press_enables_dpms = true;
      mouse_move_enables_dpms = lib.mkDefault true;
      allow_session_lock_restore = true;
    };

    cursor = {
      sync_gsettings_theme = true;
      hide_on_key_press = true;
      no_hardware_cursors = 1;
      no_break_fs_vrr = 2;
      min_refresh_rate = 60;
      use_cpu_buffer = 2;
    };

  };
  curve =
    let
      curve =
        { name, ... }@args:
        {
          _args = [
            name
            (lib.attrsets.removeAttrs args [ "name" ])
          ];
        };
      bezier =
        { name, points }:
        (curve {
          inherit name points;
          type = "bezier";
        });
    in
    [
      (bezier {
        name = "overshot";
        points = [
          [
            0.28
            0.99
          ]
          [
            0.29
            1.01
          ]
        ];
      })
    ];

  animation = [
    {
      leaf = "windows";
      enabled = true;
      speed = 4;
      bezier = "overshot";
      style = "slide";
    }
    {
      leaf = "windowsIn";
      enabled = true;
      speed = 8;
      bezier = "default";
      style = "popin 80%";
    }
    {
      leaf = "fadeIn";
      enabled = true;
      speed = 10;
      bezier = "default";
    }
    {
      leaf = "workspaces";
      enabled = true;
      speed = 5.1;
      bezier = "overshot";
      style = "slide";
    }
    {
      leaf = "border";
      enabled = true;
      bezier = "default";
      speed = 14;
    }
  ];

  layer_rule = {
    match = {
      namespace = "^noctalia-(bar-.+|notification|dock|panel|attached-panel|osd|window-switcher)$";
    };
    no_anim = true;
    ignore_alpha = 0.5;
    blur = true;
    blur_popups = true;
  };

  # Hosts add their own startup programs and hooks to this list.
  on = [
    (onStart [
      "${lib.getExe' self.packages.${system}.changewallpaper "changewallpaper"}"
    ])
  ];

  bind =
    let
      playerctl = "${lib.getExe' pkgs.playerctl "playerctl"}";
      terminal = "${lib.getExe' pkgs.kitty "kitty"}";
      noctalia = "${lib.getExe' config.programs.noctalia.package "noctalia"}";
      thunar = "${lib.getExe' pkgs.thunar "thunar"}";
      wlogout = "${lib.getExe' pkgs.wlogout "wlogout"}";
      htop = "${lib.getExe' pkgs.htop "htop"}";
      wpctl = "${lib.getExe' pkgs.wireplumber "wpctl"}";
      speedcrunch = "${lib.getExe' pkgs.speedcrunch "speedcrunch"}";
      spotify = "${lib.getExe' pkgs.spotify "spotify"}";
      gtk-launch = "${lib.getExe' pkgs.gtk3 "gtk-launch"}";
      xdg-mime = "${lib.getExe' pkgs.xdg-utils "xdg-mime"}";
      defaultApp = type: "${gtk-launch} $(${xdg-mime} query default ${type})";
      browser = defaultApp "x-scheme-handler/https";
      lock = "${lib.getExe' pkgs.procps "pgrep"} hyprlock || ${lib.getExe' pkgs.systemd "loginctl"} lock-session";
      # Same noctalia build as the running shell
      withNoctalia = pkg: pkg.override { noctalia = config.programs.noctalia.package; };
      keybind = "${withNoctalia self.packages.${system}.hyprkeybinds}/bin/hyprkeybinds";
      hyprpicker = "${self.packages.${system}.hyprpicker-script}/bin/hyprpicker-script";
      resolution-script = "${withNoctalia self.packages.${system}.hypr-resolution}/bin/hypr-resolution";
      hyprshot = "${self.packages.${system}.hyprshot}/bin/hyprshot";
    in
    [
      (bind [
        (mkey "return")
        (exec "${terminal}")
      ])
      (bind [
        (mkey "Q")
        (mkRaw "hl.dsp.window.close()")
      ])
      (bind [
        (mkey "R")
        (exec "${noctalia} msg panel-toggle launcher")
      ])
      (bind [
        (mkey "E")
        (rexec "${thunar}")
      ])
      (bind [
        (mkeys [
          "SHIFT"
          "E"
        ])
        (exec "${noctalia} msg panel-toggle launcher /emo")
      ])
      (bind [
        (mkey "M")
        (exec hyprshutdown)
      ])
      (bind [
        (mkey "F1")
        (exec "${keybind}")
      ])
      (bind [
        (mkeys [
          "SHIFT"
          "C"
        ])
        (exec "${hyprpicker}")
      ])
      (bind [
        (mkeys [
          "CTRL"
          "P"
        ])
        (exec "sh -c 'hyprprop >> /tmp/hyprprop.log'")
      ])
      (bind [
        (mkey "ESCAPE")
        (exec "${wlogout}")
      ])
      (bind [
        (mkey "SPACE")
        (exec "${lock}")
      ])
      (bind [
        (keys [
          "ALT"
          "CTRL"
          "DELETE"
        ])
        (rexec "${htop}")
      ])
      (bind [
        (mkey "T")
        (mkRaw ''hl.dsp.window.float({ action = "toggle" })'')
      ])
      (bind [
        (mkey "G")
        (mkRaw ''hl.dsp.layout("togglesplit")'')
      ])
      (bind [
        (mkeys [
          "SHIFT"
          "P"
        ])
        (mkRaw "hl.dsp.window.pseudo()")
      ])
      (bind [
        (mkey "P")
        (exec "${resolution-script}")
      ])
      (bind [
        (mkey "F")
        (mkRaw ''hl.dsp.window.fullscreen({mode = "maximized", action = "toggle" })'')
      ])
      (bind [
        (mkeys [
          "SHIFT"
          "F"
        ])
        (mkRaw ''hl.dsp.window.fullscreen({mode = "fullscreen", action = "toggle" })'')
      ])
      (bind [
        (mkey "S")
        (mkRaw "hl.dsp.group.toggle()")
      ])
      (bind [
        (mkey "up")
        (mkRaw "hl.dsp.group.next()")
      ])
      (bind [
        (mkey "down")
        (mkRaw "hl.dsp.group.prev()")
      ])
      (bind [
        (mkey "right")
        (mkRaw ''hl.dsp.focus({workspace = "+1"})'')
      ])
      (bind [
        (mkey "left")
        (mkRaw ''hl.dsp.focus({workspace = "-1"})'')
      ])
      (bind [
        (mkey "J")
        (mkRaw ''hl.dsp.focus({direction = "d"})'')
      ])
      (bind [
        (mkey "K")
        (mkRaw ''hl.dsp.focus({direction = "u"})'')
      ])
      (bind [
        (mkey "H")
        (mkRaw ''hl.dsp.focus({direction = "l"})'')
      ])
      (bind [
        (mkey "L")
        (mkRaw ''hl.dsp.focus({direction = "r"})'')
      ])
      (bind [
        (mkeys [
          "SHIFT"
          "S"
        ])
        (mkRaw ''hl.dsp.window.move({into_group = "r"})'')
      ])
      (bind [
        (mkeys [
          "CTRL"
          "J"
        ])
        (mkRaw ''hl.dsp.window.move({direction = "l", group_aware = "true"})'')
      ])
      (bind [
        (mkeys [
          "CTRL"
          "K"
        ])
        (mkRaw ''hl.dsp.window.move({direction = "r", group_aware = "true"})'')
      ])
      (bind [
        (mkeys [
          "CTRL"
          "H"
        ])
        (mkRaw ''hl.dsp.window.move({direction = "u", group_aware = "true"})'')
      ])
      (bind [
        (mkeys [
          "CTRL"
          "L"
        ])
        (mkRaw ''hl.dsp.window.move({direction = "d", group_aware = "true"})'')
      ])
      (bind [
        (mkeys [
          "SHIFT"
          "J"
        ])
        (mkRaw ''hl.dsp.window.move({direction = "l", group_aware = "false"})'')
      ])
      (bind [
        (mkeys [
          "SHIFT"
          "K"
        ])
        (mkRaw ''hl.dsp.window.move({direction = "r", group_aware = "false"})'')
      ])
      (bind [
        (mkeys [
          "SHIFT"
          "H"
        ])
        (mkRaw ''hl.dsp.window.move({direction = "u", group_aware = "false"})'')
      ])
      (bind [
        (mkeys [
          "SHIFT"
          "L"
        ])
        (mkRaw ''hl.dsp.window.move({direction = "d", group_aware = "false"})'')
      ])
      (bindm [
        (mkey "mouse_down")
        (mkRaw ''hl.dsp.window.move({workspace = "e+1"})'')
      ])
      (bindm [
        (mkey "mouse_down")
        (mkRaw ''hl.dsp.window.move({workspace = "e-1"})'')
      ])
      (bind [
        (keys [ "XF86AudioMute" ])
        (exec "${wpctl} set-mute @DEFAULT_AUDIO_SINK@ toggle")
      ])
      (bind [
        (keys [ "XF86AudioPlay" ])
        (exec "${playerctl} play-pause -i firefox")
      ])
      (bind [
        (keys [ "XF86AudioStop" ])
        (exec "${playerctl} stop")
      ])
      (bind [
        (keys [ "XF86Explorer" ])
        (rexec "thunar")
      ])
      (bind [
        (keys [ "XF86HomePage" ])
        (exec "${browser}")
      ])
      (bind [
        (keys [ "XF86Calculator" ])
        (rexec "${speedcrunch}")
      ])
      (bind [
        (keys [ "XF86Tools" ])
        (rexec "${spotify}")
      ])
      (bind [
        (mkeys [
          "ALT"
          "PRINT"
        ])
        (exec "${hyprshot} -m active -m output")
      ])
      (bind [
        (mkeys [
          "SHIFT"
          "PRINT"
        ])
        (exec "${hyprshot} -zm region")
      ])
      (bind [
        (mkey "Print")
        (exec " ${hyprshot} -m active -m window")
      ])
      (bind [
        (keys [
          "ALT"
          "SHIFT"
          "Print"
        ])
        (exec "${hyprshot} -m active -m output --clipboard-only")
      ])
      (bind [
        (keys [
          "CTRL"
          "SHIFT"
          "Print"
        ])
        (exec "${hyprshot} -m active -m window --clipboard-only")
      ])
      (bind [
        (keys [
          "SHIFT"
          "Print"
        ])
        (exec "${hyprshot} -zm region --clipboard-only")
      ])
      (bind [
        (mkeys [
          "SHIFT"
          "RETURN"
        ])
        (mkRaw ''hl.dsp.layout("swapwithmaster")'')
      ])
    ]
    ++ lib.flatten (
      map (
        n:
        let
          mod = a: b: a - (b * (a / b));
          key = toString (mod n 10);
          ws = toString n;
        in
        [
          (bind [
            (mkey key)
            (mkRaw ''hl.dsp.focus({workspace = "${ws}"})'')
          ])
          (bind [
            (mkeys [
              "SHIFT"
              key
            ])
            (mkRaw ''hl.dsp.window.move({workspace = "${ws}"})'')
          ])
        ]
      ) (lib.range 1 10)
    )

    ++ [
      (bindm [
        (mkey "mouse:272")
        (mkRaw "hl.dsp.window.drag()")
      ])
      (bindm [
        (mkey "mouse:273")
        (mkRaw "hl.dsp.window.resize()")
      ])
    ]
    ++ (
      let
        wpctl = "${lib.getExe' pkgs.wireplumber "wpctl"}";
        playerctl = "${lib.getExe' pkgs.playerctl "playerctl"}";
        brightnessctl = "${lib.getExe' pkgs.brightnessctl "brightnessctl"}";
      in
      [
        (bindr [
          (mkeys [
            "SHIFT"
            "left"
          ])
          (mkRaw ''hl.dsp.window.resize({x = "-40", y = "0", relative = "true"})'')
        ])
        (bindr [
          (mkeys [
            "SHIFT"
            "right"
          ])
          (mkRaw ''hl.dsp.window.resize({x = "40", y = "0", relative = "true"})'')
        ])
        (bindr [
          (mkeys [
            "SHIFT"
            "up"
          ])
          (mkRaw ''hl.dsp.window.resize({x = "0", y = "-40", relative = "true"})'')
        ])
        (bindr [
          (mkeys [
            "SHIFT"
            "down"
          ])
          (mkRaw ''hl.dsp.window.resize({x = "0", y = "40", relative = "true"})'')
        ])
        (bindr [
          (keys [ "XF86AudioRaiseVolume" ])
          (exec "${wpctl} set-volume -l 1.4 @DEFAULT_AUDIO_SINK@ 2%+")
        ])
        (bindr [
          (keys [ "XF86AudioLowerVolume" ])
          (exec "${wpctl} set-volume -l 1.4 @DEFAULT_AUDIO_SINK@ 2%-")
        ])
        (bindr [
          (keys [ "XF86AudioNext" ])
          (exec "${playerctl} next -i firefox")
        ])
        (bindr [
          (keys [ "XF86AudioPrev" ])
          (exec "${playerctl} previous -i firefox")
        ])
        (bindr [
          (keys [ "XF86MonBrightnessUp" ])
          (exec "${brightnessctl} set 10%+")
        ])
        (bindr [
          (keys [ "XF86MonBrightnessDown" ])
          (exec "${brightnessctl} set 10%-")
        ])
      ]
    );

  monitor = map (m: mkRawLong (monitorRule m)) config.monitors;

  #  workspace as string instead of list: (only allows one workspace per monitor to be specified)
  #  workspace = map (m:
  #    let monitorString = if m.name == null then "desc:${m.desc}" else "${m.name}";
  #    in "${m.workspace},monitor:${monitorString}")
  #    (lib.filter (m: m.enabled && m.workspace != null) config.monitors);

  workspace_rule =
    builtins.concatMap (
      m:
      let
        monitorString = if m.desc != null then "desc:${m.desc}" else "${m.name}";
      in
      map (w: mkRaw "{ workspace = ${w}, monitor = \"${monitorString}\", default = true }") m.workspace
    ) (lib.filter (m: m.enabled && m.workspace != null) config.monitors)
    ++ [
      (mkRaw "{workspace = \"w[t1]\", gaps_out = 0, gaps_in = 0}")
      (mkRaw "{workspace = \"w[tg1]\", gaps_out = 0, gaps_in = 0}")
      (mkRaw "{workspace = \"f[1]\", gaps_out = 0, gaps_in = 0}")
    ];

  window_rule = [
    {
      match.class = "org.pulseaudio.pavucontrol";
      float = true;
    }
    {
      match.title = "float_kitty";
      size = [
        200
        200
      ];
      float = true;
    }
    {
      match.title = "full_kitty";
      float = true;
    }
    {
      match.title = "kitty";
      tile = true;
    }
    {
      match.title = "fly_is_kitty";
      float = true;
    }
    {
      match.class = "thunar";
      opacity = 0.92;
    }
    {
      match.class = "obsidian";
      opacity = 0.88;
    }
    {
      match.class = "neovim";
      opacity = 0.85;
    }
    {
      match.class = "blueman-manager";
      float = true;
    }
    {
      match.class = "org.twosheds.iwgtk";
      float = true;
    }
    {
      match.class = "blueberry.py";
      float = true;
    }
    {
      match.class = "xdg-desktop-portal-gtk";
      float = true;
    }
    {
      match = {
        float = false;
        workspace = "w[t1]";
      };
      border_size = 0;
      rounding = 0;
    }
    {
      match = {
        float = false;
        workspace = "w[tg1]";
      };
      border_size = 0;
      rounding = 0;
    }
    {
      match = {
        float = false;
        workspace = "f[1]";
      };
      border_size = 0;
      rounding = 0;
    }
  ];

}
