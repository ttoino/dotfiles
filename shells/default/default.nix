{
  agenix-rekey,
  mkShell,
  nix-update,
  nixd,
  nvfetcher,
  nodejs,
  pnpm,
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
  ];
}
