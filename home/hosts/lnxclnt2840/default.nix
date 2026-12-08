{
  self,
  pkgs,
  ...
}:
{
  imports = [
    ./hyprland.nix
    ./noctalia.nix
    ../../common/global.nix
    ../../common/packages.nix
    ../../common/desktop
    ../../common/programs
    # NOTE: ../../common/programs/games is deliberately not imported here.
  ];

  home = {
    username = "jusson";

    packages =
      with pkgs;
      [
        teams-for-linux
        libfido2
        (pkgs.makeDesktopItem {
          name = "allegro-free-viewer";
          exec = ''
            env WINEPREFIX="/home/jusson/.wine64" wine64 /home/jusson/Programs/17.2/tools/bin/allegro_free_viewer.exe
          '';
          desktopName = "AllegroFreeViewer";
          icon = "/home/jusson/Programs/17.2/share/output.ico";
        })
        openconnect
        sshfs
        python3
        rubber
        krb5
        # RealVNC no longer serves this version's RPM, and it's unfree so
        # the binary cache doesn't have it either. Its fetch is hash-pinned,
        # so seed the store once from a local copy (not redistributed here):
        #   nix-store --add-fixed sha256 VNC-Viewer-7.15.1-Linux-x64.rpm
        realvnc-vnc-viewer
      ]
      ++ (with self.packages.${pkgs.stdenv.hostPlatform.system}; [
        sf100linux
        em100
      ]);

    file.".config/teams-for-linux/config.json".text = builtins.toJSON {
      auth.webauthn = {
        enabled = true;
      };
    };
  };

  # Laptop-only: battery warnings are meaningless on the desktop.
  # Was an exec_cmd in hyprland.nix, which ran it on both hosts.
  services.poweralertd.enable = true;

  #  ------   -----   ------
  # | DP-4/6 | | DP-5/7 |
  #              |eDP-1|
  #  ------   -----   ------
  monitors =
    let
      left = "Dell Inc. DELL U2717D J0XYN8AOB7JL";
      right = "Dell Inc. DELL U2717D J0XYN8B6DU3S";
    in
    [
      {
        name = "eDP-1";
        width = 1920;
        height = 1080;
        refreshRate = 60;
        x = 1920;
        y = 1440;
        workspace = [
          "1"
          "4"
        ];
      }
      {
        name = "DP-5";
        desc = right;
        width = 2560;
        height = 1440;
        refreshRate = 60;
        x = 2560;
        workspace = [
          "2"
          "5"
        ];
        primary = true;
      }
      {
        name = "DP-4";
        desc = left;
        width = 2560;
        height = 1440;
        refreshRate = 60;
        x = 0;
        workspace = [
          "3"
          "6"
        ];
      }
    ];
}
