{
  agenix-rekey,
  lib,
  mkShell,
  nix-update,
  nixd,
  nodejs,
  nvfetcher,
  pnpm,
  stdenv,
  system-manager,
  wireguard-tools,
}:
mkShell {
  packages = [
    # Create secrets
    agenix-rekey
    # Nix language server
    nixd
    # Update packages
    nix-update
    # Update sources
    nvfetcher
    # Type-check OpenCode plugins
    nodejs
    pnpm
    # Wireguard
    wireguard-tools
  ]
  # Switch system-manager hosts
  ++ lib.optional stdenv.hostPlatform.isLinux system-manager;
}
