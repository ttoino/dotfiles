{ lib, inputs }:
lib
// {
  makeFlake = import ./make-flake.nix { inherit lib inputs; };
  icons = import ./icons.nix;
}
