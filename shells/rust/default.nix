{
  mkShell,
  cargo-audit,
  openssl,
  pkg-config,
  rustup,
}:
mkShell {
  # rustup installs the toolchain in rust-toolchain.toml
  packages = [
    cargo-audit
    pkg-config
    rustup
  ];

  buildInputs = [ openssl ];
}
