{
  config,
  flake,
  lib,
  pkgs,
  ...
}: {
  imports = with flake.modules.nixos; [
    cli
    virt-host
    ./plymouth.nix

    ./chromium.nix
    ./firefox.nix
  ];

  config = {
    boot.loader.timeout = 0;
    time.timeZone = "US/Eastern";

    hardware.bluetooth.enable = true;
    networking = {
      modemmanager.enable = false;
      networkmanager = {
        enable = true;
        wifi.macAddress = "random";
      };
    };
    systemd.services.NetworkManager-wait-online.enable = lib.mkDefault false;

    # Hide discord's log spam
    # "The resource https://discord.com/assets/[...].woff2 was preloaded using
    # "link preload but not used within a few seconds from the window's load
    # "event. Please make sure it has an appropriate `as` value and it is
    # "preloaded intentionally." and more
    systemd.user.services."app-discord@" = {
      overrideStrategy = "asDropin";
      serviceConfig.StandardOutput = "null";
    };

    services.avahi.enable = true;
    services.flatpak.enable = true;
    services.pcscd.enable = true; # yubikey ccid/piv
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };
    security.rtkit.enable = true;
    services.speechd.enable = true;
    services.xserver.xkb.options = "compose:ralt";

    environment.systemPackages = with pkgs; let
      mvtip = config.multiverse.instance.at "tip";
    in [
      amdgpu_top
      ddcui
      ddcutil
      exfatprogs
      gparted
      ntfs3g
      pavucontrol
      powertop
      redshift
      wl-clipboard
      xclip

      pipewire.jack # for pw-jack wrapper
      (writeShellScriptBin "carla" ''
        exec ${pipewire.jack}/bin/pw-jack ${carla}/bin/carla "$@"
      '')
      rnnoise-plugin
      ffmpeg-full
      darktable
      gimp
      pulseaudio # for pactl - no pw equivalent
      yt-dlp

      wine
      dxvk

      discord
      element-desktop
      signal-desktop
      telegram-desktop
      thunderbird

      # They delete old versions from their CDN before even nixpkgs-unstable
      # updates, so just bump it here so my builds work
      (teamspeak6-client.overrideAttrs (prev: let
        minVersion = "6.0.0-beta5.3";
      in
        lib.optionalAttrs (0 < lib.compareVersions minVersion prev.version)
        {
          version = minVersion;
          src = fetchurl {
            url = "https://files.teamspeak-services.com/pre_releases/client/${minVersion}/teamspeak-client.tar.xz";
            hash = "sha256-huSjPe8suSKbhvvaNLsRKYVfu76YcM6oIUGZFL83jTU=";
          };
        }))

      alacritty
      android-tools
      chirp
      gedit
      gnome-text-editor
      imhex
      (proxmark3.override {hardwarePlatform = "PM3GENERIC";})
      remmina
      virt-manager
      wireshark

      corefonts
      vista-fonts
      noto-fonts
      monaspace
      (iosevka.override {
        privateBuildPlan = builtins.readFile ./iosevka.toml;
        set = "CustomTerminal";
      })

      evince # may be implicit with gnome
      google-chrome
      libreoffice
      mvtip.tor-browser
      yubikey-manager
      yubioath-flutter
      zoom-us

      protontricks
      r2modman

      (mpv.override {scripts = [mpvScripts.mpris];})

      # broken build 2026-11-06
      #(vscode-with-extensions.override {
      #  vscodeExtensions = with pkgs.vscode-extensions; [
      #    ms-python.python
      #    ms-vscode.cpptools
      #    vscodevim.vim
      #  ];
      #})
    ];

    users.users.mal.extraGroups = ["adbusers"];
    security = {
      polkit.enable = true;
      pam.services.kwallet.enableKwallet = true;
    };
    programs = {
      _1password.enable = true;
      _1password-gui = {
        enable = true;
        polkitPolicyOwners = ["mal"];
      };
      #adb.enable = true;
      dconf.enable = true;
      foot = {
        enable = true;
        settings = {};
      };
      ghidra.enable = true;
      steam.enable = true;
    };
    nixpkgs.overlays = [
      (_: prev: {
        steam = prev.steam.override ({extraLibraries ? _: [], ...}: {
          extraLibraries = pkgs':
            (extraLibraries pkgs')
            ++ [
              pkgs'.gperftools
            ];
        });
      })
    ];
  };
}
