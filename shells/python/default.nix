{
  mkShellNoCC,
  python3,
  uv,
}:
mkShellNoCC {
  # uv installs the Python in .python-version, python3 is for everything else
  packages = [
    python3
    uv
  ];
}
