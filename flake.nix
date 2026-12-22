{
  description = "Quest With Friends development tools";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = {nixpkgs, ...}: let
    forEachSystem = f:
      nixpkgs.lib.genAttrs ["aarch64-darwin" "x86_64-linux"]
      (system: f nixpkgs.legacyPackages.${system});
  in {
    devShells = forEachSystem (pkgs: {
      default = pkgs.mkShellNoCC {
        packages = [
          # WoW runs Lua 5.1.
          (pkgs.lua5_1.withPackages (ps: [ps.busted]))
          pkgs.lua-language-server
          pkgs.python313
          pkgs.ruff
          pkgs.stylua
        ];
      };
    });

    formatter = forEachSystem (pkgs: pkgs.alejandra);
  };
}
