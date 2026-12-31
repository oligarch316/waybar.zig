{
  description = "Waybar modules in zig";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { nixpkgs, ... }:
    let
      system = "x86_64-linux"; # TODO
      pkgs   = import nixpkgs { inherit system; };
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        inputsFrom = [ pkgs.waybar ];
        packages   = [ pkgs.protobuf pkgs.waybar ];
      };
    };
}
