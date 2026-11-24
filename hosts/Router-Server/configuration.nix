# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running `nixos-help`).

{
  config,
  pkgs,
  lib,
  inputs,
  addresses,
  ...
}:

{
  boot = {
    loader = {
      limine = {
        extraConfig = "serial: yes";
      };
    };
    kernelModules = [ "lanplus" "ipxlat" ];
    kernelParams = [
      "console=tty1"
      "console=ttyS1,115200n8"
    ];
  };
  systemd.services."serial-getty@ttyS1" = {
    enable = true;
    wantedBy = [ "getty.target" ];
    serviceConfig.Restart = "always";
  };

  nixpkgs = {
    config = {
      packageOverrides =
        pkgs:
        pkgs.lib.recursiveUpdate pkgs {
          linuxKernel.kernels.linux = pkgs.linuxKernel.kernels.linux.override {
            extraConfig = ''
              CONFIG_BCACHEFS_ERASURE_CODING y
            '';
          };
        };
      allowUnfree = true;
    };
  };

  security.polkit = {
    extraConfig = ''
      polkit.addRule(function(action, subject) {
        if (action.id == "org.freedesktop.systemd1.manage-units" &&
          action.lookup("unit") == "minecraft-server-survival.service" &&
          subject.isInGroup == "minecraft") {
            return polkit.Result.YES;
          }
        }
      );
    '';
  };

  systemd = {
    services = {
      irssi = {
        wantedBy = [ "multi-user.target" ];
        after = [ "network.target" ];
        description = "Start irssi in tmux session";
        serviceConfig = {
          User = "Silverdev2482";
          Type = "forking";
          ExecStart = ''${pkgs.tmux}/bin/tmux new-session -s irssi -d ${pkgs.irssi}/bin/irssi'';
          ExecStop = ''${pkgs.tmux}/bin/tmux kill-session -t irssi'';
        };
      };
      go2rtc.serviceConfig.EnvironmentFile = config.age.secrets.camera-password.path;
      frigate.serviceConfig.EnvironmentFile = config.age.secrets.camera-password.path;
      jellyfin.serviceConfig.Environment = [
        "JELLYFIN_PublishedServerUrl=http://jellyfin.services.kf0nlr.radio"
      ];
    };
  };



  services = {
    frigate = {
      enable = false;
      hostname = "frigate.services.kf0nlr.radio";
      checkConfig = false;
      settings = {
        cameras = {
          Backyard = {
            ffmpeg.inputs = [
              {
                path = "rtsp://127.0.0.1:8554/Backyard";
                roles = [
                  "detect"
                  "audio"
                ];
                input_args = "preset-rtsp-restream";
              }
              {
                path = "rtsp://127.0.0.1:8554/Backyard_High_Quality";
                input_args = "preset-rtsp-restream";
                roles = [
                  "record"
                ];
              }
            ];
            live.streams = {
              "Default" = "Backyard";
              "High_Quality" = "Backyard_High_Quality";
            };
            onvif = {
              host = "10.48.1.10";
              port = 8000;
              user = "admin";
              password = "{FRIGATE_CAMERA_PASSWORD}";
            };
          };
        };
      };
    };
    go2rtc = {
      enable = false;
      settings = {
      networking.ipv6.enable = true;
      rtsp.listen = "[::]:8554";
        streams = {
          Backyard = [
            "rtsp://admin:\${CAMERA_PASSWORD}@10.48.1.10:554/h264Preview_01_main"
            "onvif://admin:\${CAMERA_PASSWORD}@10.48.1.10:8000"
            "ffmpeg:Backyard#audio=opus"
          ];
          Backyard_High_Quality = [
            "rtsp://admin:\${CAMERA_PASSWORD}@10.48.1.10:554"
            "onvif://admin:\${CAMERA_PASSWORD}@10.48.1.10:8000"
            "ffmpeg:Backyard_High_Quality#audio=opus"
          ];
        };
      };
    };
    harmonia.cache = {
      enable = true;
      signKeyPaths = [ "/var/lib/harmonia/private-key.pem" ];
      settings = {
        bind = "[::]:5102";
        priority = 20;
      };
    };
    openthread-border-router = {
      enable = true;
      backboneInterfaces = [ "switch" ];
      radio = {
        url = "spinel+hdlc+uart:///tmp/ttyOTBR";
      };
      web = {
        enable = true;
        listenAddress = "::1";
        listenPort = 8082;
      };
    };
    matter-server.enable = true;
    logrotate.checkConfig = false;
    mosquitto = {
      enable = true;
      listeners = [
        {
          acl = [ "pattern readwrite #" ];
          omitPasswordAuth = true;
          settings.allow_anonymous = true;
        }
      ];
    };

    home-assistant = {
      enable = true;
      extraComponents = [
        # Components required to complete the onboarding
        "analytics"
        "google_translate"
        "met"
        "mqtt"
        "tasmota"
        "esphome"
        "otbr"
        "thread"
        "matter"
        "smlight"
        "radio_browser"
        "shopping_list"
        # Recommended for fast zlib compression
        # https://www.home-assistant.io/integrations/isal
        "isal"
      ];
      customComponents = with pkgs.home-assistant-custom-components; [
        frigate
      ];
      customLovelaceModules = with pkgs.home-assistant-custom-lovelace-modules; [
        advanced-camera-card
      ];
      config = {
        # Includes dependencies for a basic setup
        # https://www.home-assistant.io/integrations/default_config/
        default_config = { };
        http = {
          server_host = "::1";
          trusted_proxies = [ "::1" ];
          use_x_forwarded_for = true;
        };
        "automation ui" = "!include automations.yaml";
        "scene ui" = "!include scenes.yaml";
        "script ui" = "!include scripts.yaml";
      };
    };
    nfs = {
      settings.nfsd.rdma = true;
      server = {
        #        extraNfsdConfig = "rdma = yes";
        enable = true;
        exports = "
          /srv/shares ${addresses.inf.v4Space}(rw,insecure,async,no_root_squash,acl)
          /srv/shares ${addresses.inf.ULASpace}(rw,insecure,async,no_root_squash,acl)
        ";
      };
    };
    samba = {
      enable = true;
      settings = {
        global = {
          "unix charset" = "UTF-8";
          "mangled names" = "no";
          "unix extensions" = "yes";
          "allow insecure wide links" = "yes";
          # This is safe if you would trust all users with access to this file
          # server with ssh access to their own user account.
          "workgroup" = "WORKGROUP";
          "server string" = "smbnix";
          "netbios name" = "smbnix";
          "security" = "user";
          # Won't let me change the capitalization to something else if I keep
          # the same name without forcing case sensitivity
          "case sensitive" = "yes";
          "guest account" = "nobody";
          "map to guest" = "bad user";
          # Apple is more retarded than even me
          "vfs objects" = "fruit streams_xattr";
          "nt acl support" = "no";
        };
        "shares" = {
          "wide links" = "yes";
          "follow symlinks" = "yes";
          "path" = "/srv/shares/";
          "browseable" = "yes";
          "read only" = "no";
          "guest ok" = "no";
        };
        "infrastructure" = {
          "path" = "/srv/www/Infrastructure";
          "browseable" = "yes";
          "read only" = "yes";
          "guest ok" = "yes";
          "force user" = "nobody";
        };
      };
    };
    samba-wsdd.enable = true;
    smartd = {
      enable = true;
    };
    immich = {
      enable = true;
      host = "";
    };
    jellyfin.enable = true;
    postgresql = {
      enable = true;
      enableTCPIP = true;
      settings.timezone = "US/Central";
      authentication = ''
        host all all 127.0.0.0/8 scram-sha-256
        host all all ::1/128 scram-sha-256
        host all all ${addresses.all.v4Space} scram-sha-256
        host all all ${addresses.all.PDSpace} scram-sha-256
        host all all ${addresses.all.ULASpace} scram-sha-256
      '';
    };
    nginx = {
      enable = true;
      virtualHosts = {
        "kf0nlr.radio" = {
          root = "/srv/www/";
          forceSSL = true;
          useACMEHost = "kf0nlr.radio";
          locations = {
            "Russian" = {
            };
          };
        };
        "insecure-infrastructure.kf0nlr.radio" = {
          root = "/srv/www/Infrastructure/";
          forceSSL = false;
          useACMEHost = "kf0nlr.radio";
        };
        "astraeus.kf0nlr.radio" = {
          root = "/home/Astraeus/www/";
          forceSSL = true;
          useACMEHost = "kf0nlr.radio";
        };
        "kiwix.services.kf0nlr.radio" = {
          forceSSL = true;
          useACMEHost = "kf0nlr.radio";
          locations."/" = {
            recommendedProxySettings = true;
            proxyPass = "http://[::1]:8227/";
            extraConfig = ''
              allow 127.0.0.0/8; 
              allow ::1/128;
              allow ${addresses.all.v4Space};
              allow ${addresses.all.PDSpace};
              allow ${addresses.all.ULASpace};
              deny all; # Deny all other IPs
            '';
          };
        };
        "qbittorrent-private.services.kf0nlr.radio" = {
          forceSSL = true;
          useACMEHost = "kf0nlr.radio";
          locations."/" = {
            recommendedProxySettings = true;
            proxyPass = "http://[" + addresses.netns.ULAPrefix + "::2" + "]:56080/";
            extraConfig = ''
              allow 127.0.0.0/8; 
              allow ::1/128;
              allow ${addresses.all.v4Space};
              allow ${addresses.all.PDSpace};
              allow ${addresses.all.ULASpace};
              deny all; # Deny all other IPs

              # headers recognized by qBittorrent
              proxy_set_header   Host               $proxy_host;
              proxy_set_header   X-Forwarded-For    $proxy_add_x_forwarded_for;
              proxy_set_header   X-Forwarded-Host   $http_host;
              proxy_set_header   X-Forwarded-Proto  $scheme;
            '';
          };
        };
        "qbittorrent-public.services.kf0nlr.radio" = {
          forceSSL = true;
          useACMEHost = "kf0nlr.radio";
          locations."/" = {
            recommendedProxySettings = true;
            proxyPass = "http://[" + addresses.netns.ULAPrefix + "::2" + "]:8080/";
            extraConfig = ''
              allow 127.0.0.0/8; 
              allow ::1/128;
              allow ${addresses.all.v4Space};
              allow ${addresses.all.PDSpace};
              allow ${addresses.all.ULASpace};
              deny all; # Deny all other IPs

              # headers recognized by qBittorrent
              proxy_set_header   Host               $proxy_host;
              proxy_set_header   X-Forwarded-For    $proxy_add_x_forwarded_for;
              proxy_set_header   X-Forwarded-Host   $http_host;
              proxy_set_header   X-Forwarded-Proto  $scheme;
            '';
          };
        };
        "jellyfin.services.kf0nlr.radio" = {
          useACMEHost = "kf0nlr.radio";
          locations."/" = {
            recommendedProxySettings = true;
            proxyPass = "http://[::1]:8096";
            proxyWebsockets = true;
            extraConfig = ''
              allow 127.0.0.0/8; 
              allow ::1/128;
              allow ${addresses.all.v4Space};
              allow ${addresses.all.PDSpace};
              allow ${addresses.all.ULASpace};
              deny all; # Deny all other IPs

              proxy_buffering off;
            '';
          };
        };
        "home-assistant.services.kf0nlr.radio" = {
          forceSSL = true;
          useACMEHost = "kf0nlr.radio";
          locations."/" = {
            recommendedProxySettings = true;
            proxyPass = "http://[::1]:8123/";
            proxyWebsockets = true;
            extraConfig = ''
              proxy_buffering off;

              allow 127.0.0.0/8; 
              allow ::1/128;
              allow ${addresses.all.v4Space};
              allow ${addresses.all.PDSpace};
              allow ${addresses.all.ULASpace};
              deny all; # Deny all other IPs
            '';
          };
        };
        "otbr.services.kf0nlr.radio" = {
          forceSSL = true;
          useACMEHost = "kf0nlr.radio";
          locations."/" = {
            recommendedProxySettings = true;
            proxyPass = "http://[::1]:8082/";
            proxyWebsockets = true;
            extraConfig = ''
              allow 127.0.0.0/8; 
              allow ::1/128;
              allow ${addresses.all.v4Space};
              allow ${addresses.all.PDSpace};
              allow ${addresses.all.ULASpace};
              deny all; # Deny all other IPs
            '';
          };
        };
        "frigate.services.kf0nlr.radio" = {
          forceSSL = true;
          useACMEHost = "kf0nlr.radio";
          extraConfig = ''
            allow 127.0.0.0/8; 
            allow ::1/128;
            allow ${addresses.all.v4Space};
            allow ${addresses.all.PDSpace};
            allow ${addresses.all.ULASpace};
            deny all; # Deny all other IPs
          '';
        };
        "harmonia.services.kf0nlr.radio" = {
          forceSSL = true;
          useACMEHost = "kf0nlr.radio";
          locations."/" = {
            recommendedProxySettings = true;
            proxyPass = "http://[::1]:5102";
            extraConfig = ''
              allow 127.0.0.0/8; 
              allow ::1/128;
              allow ${addresses.all.v4Space};
              allow ${addresses.all.PDSpace};
              allow ${addresses.all.ULASpace};
              deny all; # Deny all other IPs

              proxy_set_header   Host               $proxy_host;
              proxy_set_header   X-Forwarded-For    $proxy_add_x_forwarded_for;
              proxy_set_header   X-Forwarded-Host   $http_host;
              proxy_set_header   X-Forwarded-Proto  $scheme;
            '';
          };
        };
      };
    };
  };

  security = {
    sudo.wheelNeedsPassword = false;
  };
  security.acme = {
    acceptTerms = true;
    certs."kf0nlr.radio" = {
      group = "nginx";
      email = "fidget1206@gmail.com";
      dnsResolver = "::1";
      dnsProvider = "rfc2136";
      dnsPropagationCheck = false;
      environmentFile = config.age.secrets.acme-key.path;
      extraDomainNames = [
        "*.kf0nlr.radio"
        "*.services.kf0nlr.radio"
      ];
    };
  };

  systemd.services = {
    otbr-network = {
      description = "otbr network to tty";
      requires = [ "network-online.target" ];
      after = [ "network-online.target" ];
      wantedBy = [ "otbr-agent.service" ];
      before = [ "otbr-agent.service" ];
      path = [ pkgs.socat ];
      script = ''
        socat -d pty,raw,echo=0,link=/tmp/ttyOTBR,ignoreeof "tcp:10.48.0.128:6638"
      '';
    };
    qBittorrent-public = {
      # based on the plex.nix service module and
      # https://github.com/qbittorrent/qBittorrent/blob/master/dist/unix/systemd/qbittorrent-nox%40.service.in
      description = "qBittorrent-nox service for public trackers";
      documentation = [ "man:qbittorrent-nox(1)" ];
      after = [ "network.target" ];
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "simple";
        User = "qbittorrent";
        ExecStart = "${pkgs.qbittorrent-nox}/bin/qbittorrent-nox --profile=/var/lib/qBittorrent-public";
        NetworkNamespacePath = "/run/netns/vpn";
      };
    };
    qBittorrent-private = {
      description = "qBittorrent-nox service for private trackers";
      documentation = [ "man:qbittorrent-nox(1)" ];
      after = [ "network.target" ];
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "simple";
        User = "qbittorrent";
        ExecStart = "${pkgs.qbittorrent-nox}/bin/qbittorrent-nox --profile=/var/lib/qBittorrent-private --webui-port=56080";
        NetworkNamespacePath = "/run/netns/vpn";
      };
    };
  };

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    qperf
    pciutils
    rdma-core
    yt-dlp
    rsync
    irssi
    jdk21_headless
    znc
    python314
    unison
    inputs.my-nvf.packages.x86_64-linux.default
    harper
    wget
    tmux
    smartmontools
    kea
    zip
    unzip
    git-lfs
    git
    gitui
    packwiz
    fastfetch
    btop
  ];


  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It's perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "25.05"; # Did you read the comment?

}
