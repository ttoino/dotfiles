{
  mkShellNoCC,
  go,
  golangci-lint,
  gopls,
  gotools,
}:
mkShellNoCC {
  packages = [
    go
    golangci-lint
    gopls
    gotools
  ];

  # Download the toolchain in go.mod when it's newer than this one
  GOTOOLCHAIN = "auto";
}
