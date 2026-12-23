{
  lib,
  makeWrapper,
  python3,
  python3Packages,
  sources,
}:
let
  dependencies = with python3Packages; [
    anyio
    jeepney
    mcp_1
    websockets
  ];

  pythonEnv = python3.withPackages (_: dependencies);

  pythonPath = lib.makeSearchPath "lib/python${python3.pythonVersion}/site-packages" [
    (placeholder "out")
    pythonEnv
  ];
in
python3Packages.buildPythonApplication {
  inherit (sources.agent-desktop) pname src;
  version = lib.removePrefix "v" sources.agent-desktop.version;

  pyproject = true;

  build-system = [ python3Packages.hatchling ];

  inherit dependencies;

  # Upstream starts workers with `sys.executable -m`, which bypasses the
  # wrapper's sitedirs, so put the package and its dependencies on PYTHONPATH.
  dontWrapPythonPrograms = true;

  nativeBuildInputs = [ makeWrapper ];

  postFixup = ''
    for program in agent-desktop agent-desktop-mcp; do
      wrapProgram "$out/bin/$program" --prefix PYTHONPATH : "${pythonPath}"
    done
  '';

  doCheck = false;

  meta = {
    description = "Separate Linux desktops for AI agents, over MCP or a CLI";
    homepage = "https://github.com/FilipNowakowicz/agent-desktop";
    license = lib.licenses.mit;
    mainProgram = "agent-desktop";
  };
}
