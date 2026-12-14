{
  mkShellNoCC,
  corepack_22,
  nodejs_22,
}:
mkShellNoCC {
  # corepack provides pnpm and yarn, at the version in package.json's
  # packageManager field
  packages = [
    corepack_22
    nodejs_22
  ];
}
