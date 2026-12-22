{
  description = "Quest With Friends development tools";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = {nixpkgs, ...}: let
    forEachSystem = f:
      nixpkgs.lib.genAttrs ["aarch64-darwin" "x86_64-linux"]
      (system: f nixpkgs.legacyPackages.${system});
  in {
    devShells = forEachSystem (pkgs: let
      # WoW runs Lua 5.1.
      lua = pkgs.lua5_1.withPackages (ps: [ps.busted]);
      # CI and the docs use Debian's name for the interpreter.
      lua51 = pkgs.runCommand "lua5.1" {} ''
        mkdir -p $out/bin
        ln -s ${lua}/bin/lua $out/bin/lua5.1
      '';
    in {
      default = pkgs.mkShellNoCC {
        packages = [
          lua
          lua51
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
