{ inputs, ... }:
{
  # Resolves `use ooo <shell>` in .envrc files to this deployed revision,
  # so it works offline and doesn't change underneath a project
  nix.registry.ooo.flake = inputs.self;
}
