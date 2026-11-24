# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{ inputs, config, pkgs, lib, ... }:

{
  boot.initrd.availableKernelModules = [ "squashfs" "loop" "overlay" ];
  boot.loader = {
    limine.enable = lib.mkForce false;
    grub.enable = false;
    generic-extlinux-compatible.enable = false;
  };

  system.stateVersion = "26.05";
}
