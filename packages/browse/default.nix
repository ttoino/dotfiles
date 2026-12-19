{
  lib,
  fetchurl,
  stdenvNoCC,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "browse";
  version = "0.5.1";

  # The static musl build, so it runs without patching
  src = fetchurl {
    url = "https://registry.npmjs.org/@opencode/browse-linux-x64-musl/-/browse-linux-x64-musl-${finalAttrs.version}.tgz";
    hash = "sha512-sA8D77fnGM0blSoxWBwj9W/CkCZ5QgdU1uiWt55YyD98yl69OQWmXuTc3FWrBg8dkiik0IN2MkIh8M5R3XQ3OQ==";
  };

  installPhase = ''
    runHook preInstall
    install -Dm755 bin/browse $out/bin/browse
    runHook postInstall
  '';

  meta = {
    description = "Lets AI agents use your real browser";
    homepage = "https://github.com/anomalyco/browse";
    license = lib.licenses.mit;
    mainProgram = "browse";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
