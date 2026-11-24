{
  description = "A very basic flake";

  inputs = {
    nixpkgs-unpatched.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-unpatched";
    };
    agenix.url = "github:ryantm/agenix";

    nixos-router.url = "github:chayleaf/nixos-router";
    nix-minecraft.url = "github:Infinidoge/nix-minecraft";

# Obselete, for refrense
#    openThreadBoarderRouterInitPatch = {
#      url = "https://github.com/nixos/nixpkgs/pull/332296.patch";
#      flake = false;
#    };

    nixpkgs-ai-edge-litert.url = "github:NixOS/nixpkgs/567a49d1913ce81ac6e9582e3553dd90a955875f";

    fan.url = "github:Silverdev2482/fan";
    my-nvf.url = "github:silverdev2482/nvf";

    # hyprland.url = "git+https://github.com/hyprwm/Hyprland?submodules=1";
    rose-pine-hyprcursor.url = "github:ndom91/rose-pine-hyprcursor";
    stardustxr.url = "github:StardustXR/server";
    elyprismlauncher.url = "github:ElyPrismLauncher/ElyPrismLauncher";
    rmxt.url = "github:santoshxshrestha/rmxt";
  };

  outputs = { self, nixpkgs-unpatched, home-manager, agenix, fan, ... } @ inputs:
    let
      system = "x86_64-linux";

      nixpkgs = (import nixpkgs-unpatched { inherit system; }).applyPatches {
        name = "nixpkgs";
        src = nixpkgs-unpatched;
        patches = [
#          inputs.openThreadBoarderRouterInitPatch
        ];
      };

      pkgs = import nixpkgs { inherit system; };
      patchedNixOS = import (nixpkgs + /nixos/lib/eval-config.nix);

      mkHost = {
        system ? "x86_64-linux",
        modules ? [],
        type ? "workstation",
        username ? "Silverdev2482",
        hostname,
      }:
        patchedNixOS {
          inherit system;
          specialArgs = {
            inherit nixpkgs inputs hostname agenix;
            addresses = import ./addresses.nix;
          };
          modules =
            [
              ./hosts/${hostname}
              ./modules
              ./configuration.nix
              ./users.nix
              home-manager.nixosModules.home-manager
              agenix.nixosModules.default
              inputs.nixos-router.nixosModules.default
              inputs.nix-minecraft.nixosModules.minecraft-servers
              { networking.hostName = hostname; }
            ]
            ++ pkgs.lib.optionals (!(builtins.elem type [ "netboot" "iso" ])) [
              ./secrets/agenix.nix
              ({ config, agenix, ... }: {
#                users.users.Silverdev2482.hashedPasswordFile = config.age.secrets.user-password.path;
              })
            ]
            ++ pkgs.lib.optionals (type == "workstation") [
              ./workstation.nix
              {
                home-manager = {
                  extraSpecialArgs = { inherit inputs hostname username; };
                  useGlobalPkgs = true;
                  useUserPackages = true;
                  users.${username}.imports = [
                    ./home.nix
                    ./hosts/${hostname}/home.nix
                    ./modules/games.nix
                    ./modules/hyprland/home.nix
                  ];
                };
              }
            ]
            ++ pkgs.lib.optionals (type != "live") [
              ./modules/live
            ]
            ++ modules;
        };
    in
    {
      # formatter.${system} = nixpkgs.legacyPackages.${system}.nixpkgs-fmt;

      nixosConfigurations = builtins.mapAttrs
        (hostname: hostConfig: mkHost (hostConfig // { inherit hostname; }))
        {
          Desktop-SD = { };
          T14G4 = { };
          G614FM = { };
          T480 = { modules = []; };
          Router-Server = { type = "server"; };
          VPN-VPS = { type = "server"; };
          Netboot = {
            type = "live";
            modules = [
              "${nixpkgs}/nixos/modules/installer/netboot/netboot.nix"
            ];
          };
          ISO = {
            type = "live"; 
            modules = [
              "${nixpkgs}/nixos/modules/installer/cd-dvd/installation-cd-minimal.nix"
              {
                boot.kernelParams = [
                  "console=tty1"
                  "console=ttyS1,115200n8"
                ];
              }
            ];
          };
        };

      Netboot =
        let
          sys = self.nixosConfigurations.Netboot.config.system.build;
        in
        pkgs.symlinkJoin {
          name = "Netboot";
          paths = [
            sys.kernel
            sys.netbootRamdisk
            sys.netbootIpxeScript
          ];
        };
      ISO = self.nixosConfigurations.ISO.config.system.build.isoImage;
    };
}
