
{ inputs, config, pkgs, lib, ... }:

{
  users.users.Silverdev2482.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPqkTEWoMAwLrRj7Ju1NDu/cKhp0yH/qywsKg57mhq0a"
  ];

  services = {
    udisks2.enable = true;
  };

  systemd.services.ping-ipv6 = {
    description = "Pings kf0nlr.radio via ipv6";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];

    serviceConfig = {
      ExecStart = ''${pkgs.iputils}/bin/ping -6 kf0nlr.radio'';
      Type = "exec";
      Restart="always";
      RestartSec="1s";
    };
    unitConfig = {
      StartLimitIntervalSec = 0;
    };
  };


  systemd.services.ping-ipv4 = {
    description = "Pings kf0nlr.radio via ipv6";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];

    serviceConfig = {
      ExecStart = ''${pkgs.iputils}/bin/ping -4 kf0nlr.radio'';
      Type = "exec";
      Restart="always";
      RestartSec="1s";
    };
    unitConfig = {
      StartLimitIntervalSec = 0;
    };
  };
}
