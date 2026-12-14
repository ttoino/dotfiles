{
  mkShellNoCC,
  corepack_24,
  nodejs_24,
}:
mkShellNoCC {
  # corepack provides pnpm and yarn, at the version in package.json's
  # packageManager field
  packages = [
    corepack_24
    nodejs_24
  ];
}
