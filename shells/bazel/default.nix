{
  mkShellNoCC,
  bazelisk,
  writeShellScriptBin,
}:
mkShellNoCC {
  # bazelisk runs the Bazel in .bazelversion
  packages = [
    bazelisk
    (writeShellScriptBin "bazel" ''exec ${bazelisk}/bin/bazelisk "$@"'')
  ];
}
