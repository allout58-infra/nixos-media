{
  description = "A template that shows all standard flake outputs";

  # Inputs
  # https://nixos.org/manual/nix/unstable/command-ref/new-cli/nix3-flake.html#flake-inputs

  # The release branch of the NixOS/nixpkgs repository on GitHub.
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  inputs.nixpkgs-old.url = "github:NixOS/nixpkgs/nixos-25.05";
  # inputs.nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

  # region AgeNix
  inputs.agenix.url = "github:ryantm/agenix";
  # optional, not necessary for the module
  inputs.agenix.inputs.nixpkgs.follows = "nixpkgs";
  # optionally choose not to download darwin deps (saves some resources on Linux)
  inputs.agenix.inputs.darwin.follows = "";
  # endregion

  inputs.home-manager = {
    url = "github:nix-community/home-manager";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  inputs.nixos-common = {
    url = "github:allout58-infra/nixos-common";
    inputs.agenix.follows = "agenix";
  };

  # It is also possible to "inherit" an input from another input. This is useful to minimize
  # flake dependencies. For example, the following sets the nixpkgs input of the top-level flake
  # to be equal to the nixpkgs input of the nixops input of the top-level flake:
  # inputs.nixpkgs.url = "nixpkgs";
  # inputs.nixpkgs.follows = "nixops/nixpkgs";

  # Work-in-progress: refer to parent/sibling flakes in the same repository
  # inputs.c-hello.url = "path:../c-hello";

  outputs = all @ {
    self,
    nixpkgs,
    nixpkgs-old,
    agenix,
    nixos-common,
    home-manager,
    ...
  }: let
    system = "x86_64-linux";
  in {
    # Used with `nixos-rebuild --flake .#<hostname>`
    # nixosConfigurations."<hostname>".config.system.build.toplevel must be a derivation
    nixosConfigurations.nixos-media = nixpkgs.lib.nixosSystem {
      system = "${system}";
      specialArgs = {
        pkgs-old = import nixpkgs-old {
          inherit system;
          config.allowUnfree = true;
        };
        # inherit nixpkgs-unstable;
      };
      modules = [
        ./configuration.nix
        ./media-mnt.nix
        ./memory.nix
        ./jellyfin.nix
        ./ersatztv.nix
        ./reverse-proxy.nix
        ./immich.nix
        ./immich-frame.nix
        ./ollama.nix
        ./audiobookshelf.nix
        ./booklore.nix
        ./actual.nix
        ./lubelogger.nix
        ./backup.nix
        ./alerts.nix
        # Declared here, not in nixos-common's shared secrets module: only this
        # host runs Booklore, and the file is encrypted only to nix-media.
        {age.secrets."booklore-db".file = "${nixos-common}/secrets/booklore-db.age";}
        # Likewise host-only: restic over SFTP to the NAS (backup.nix).
        {age.secrets."restic-ssh-key-media".file = "${nixos-common}/secrets/restic-ssh-key-media.age";}
        {age.secrets."fastmail-smtp-media".file = "${nixos-common}/secrets/fastmail-smtp-media.age";}
        agenix.nixosModules.default
        nixos-common.nixosModules.secrets
        nixos-common.nixosModules.users
        nixos-common.nixosModules.workloads.ssh
        nixos-common.nixosModules.env.common
        nixos-common.nixosModules.net.firewall
        nixos-common.nixosModules.net.tailscale
        nixos-common.nixosModules.workloads.diag
        nixos-common.nixosModules.workloads.docker
        nixos-common.nixosModules.workloads.alerts

        home-manager.nixosModules.home-manager
        {
          home-manager.useGlobalPkgs = true;

          home-manager.users.jhollowell = nixos-common.nixosModules.home-manager.jhollowell;
        }
      ];
    };

    # format the nix code in this flake
    # alejandra is a nix formatter with a beautiful output
    formatter."${system}" = nixpkgs.legacyPackages.${system}.alejandra;
  };
}
