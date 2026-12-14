{
  mkShellNoCC,
  corepack,
  nodejs-slim_26,
  nodejs_26,
}:
mkShellNoCC {
  # corepack provides pnpm and yarn, at the version in package.json's
  # packageManager field. Node 26 doesn't bundle it, so it's built for it
  packages = [
    (corepack.override { nodejs-slim = nodejs-slim_26; })
    nodejs_26
  ];
}
