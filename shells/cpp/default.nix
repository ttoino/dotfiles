{
  mkShell,
  capnproto,
  clang,
  cmake,
  lld,
}:
mkShell {
  packages = [
    capnproto
    clang
    cmake
    lld
  ];
}
