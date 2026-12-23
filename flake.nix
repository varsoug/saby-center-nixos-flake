{
  description = "Saby Center, Desktop and SYTools native messaging for single-user NixOS workstations";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfreePredicate = pkg: nixpkgs.lib.getName pkg == "saby";
      };
      saby = pkgs.callPackage ./pkgs/saby.nix { };
      manifest = pkgs.writeText "ru.tensor.sbis_plugin_nmh.json" (
        builtins.toJSON {
          name = "ru.tensor.sbis_plugin_nmh";
          description = "Saby Desktop";
          path = "${saby}/bin/saby-nmh";
          type = "stdio";
          allowed_origins = [ "chrome-extension://pbcgcpeifkdjijdjambaakmhhpkfgoec/" ];
        }
      );
      doctor = pkgs.writeShellApplication {
        name = "saby-doctor";
        runtimeInputs = [
          pkgs.python3
          pkgs.systemd
        ];
        text = ''
          export SABY_NATIVE_HOST=${saby}/bin/saby-nmh
          exec python3 ${./pkgs/doctor.py} "$@"
        '';
      };
    in
    {
      packages.${system} = {
        inherit saby;
        default = saby;
        saby-doctor = doctor;
      };
      nixosModules.default = import ./modules/nixos.nix { inherit saby manifest doctor; };
      homeManagerModules.default = import ./modules/home.nix { inherit manifest; };
      checks.${system} = import ./tests {
        inherit
          pkgs
          nixpkgs
          self
          saby
          manifest
          doctor
          ;
      };
      formatter.${system} = pkgs.nixfmt;
    };
}
