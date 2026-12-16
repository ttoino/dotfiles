{ lib, inputs }:
let
  pathsByName =
    path: name:
    (if builtins.pathExists (path + "/${name}.nix") then [ (path + "/${name}.nix") ] else [ ])
    ++ (if builtins.pathExists (path + "/${name}/default.nix") then [ (path + "/${name}") ] else [ ]);

  getDirectories =
    path: lib.attrsets.filterAttrs (_name: value: value == "directory") (builtins.readDir path);

  getModule =
    args: path:
    let
      nixos = pathsByName path "nixos";
      systemManager = pathsByName path "system-manager";
    in
    {
      inherit nixos;
      home = pathsByName path "home";
      systemManager = if systemManager != [ ] then systemManager else nixos;
    }
    // (lib.optionalAttrs (builtins.pathExists (path + "/default.nix")) (import path args));

  getModules =
    args: path:
    lib.attrsets.mapAttrs (name: _value: getModule args (path + "/${name}")) (getDirectories path);

  getPackages =
    path: pkgs:
    lib.attrsets.mapAttrs (name: _value: (pkgs.callPackage (path + "/${name}/default.nix") { })) (
      getDirectories path
    );

  getPatches =
    path:
    lib.attrsets.mapAttrs (
      name: _value:
      let
        dir = path + "/${name}";
      in
      map (name: dir + "/${name}") (
        builtins.attrNames (
          lib.attrsets.filterAttrs (
            name: type: (lib.strings.hasSuffix ".patch" name) && (type == "regular")
          ) (builtins.readDir dir)
        )
      )
    ) (getDirectories path);

  join = lib.foldl' (
    acc: set:
    acc
    // set
    // lib.mapAttrs (name: value: acc.${name} ++ value) (
      lib.filterAttrs (name: value: builtins.isList value && builtins.isList (acc.${name} or null)) set
    )
  ) { };

  makeHosts =
    args: kind: hosts:
    lib.attrsets.mapAttrs (
      name: host:
      let
        trait = join host.traits;
        module = join (
          [
            trait
            host
          ]
          ++ trait.modules or [ ]
          ++ host.modules or [ ]
        );
        username = host.username or (throw "makeFlake: host ${name} does not set username");
        sharedArgs = args // {
          inherit kind username;
          host = name;
        };
        specialArgs = sharedArgs // {
          homeModules = module.home;
          homeArgs = (removeAttrs sharedArgs [ "lib" ]) // {
            hostLib = sharedArgs.lib;
          };
        };
      in
      # Overlays are set here rather than in a module, because nixpkgs.overlays
      # is `listOf anything` in system-manager, which recurses infinitely into
      # overlays like `final: prev: packages final`
      if kind == "system-manager" then
        args.inputs.system-manager.lib.makeSystemConfig {
          inherit specialArgs;
          inherit (args) overlays;
          modules = module.systemManager;
        }
      else
        args.inputs.nixpkgs.lib.nixosSystem {
          inherit specialArgs;
          modules = module.nixos ++ [ { nixpkgs = { inherit (args) overlays; }; } ];
        }
    ) (lib.filterAttrs (_name: host: host.kind or "nixos" == kind) hosts);

  mergeLayers = lib.zipAttrsWith (_name: join);

  mergeLists = lib.zipAttrsWith (_: lib.concatLists);

  mergeUnique =
    what:
    lib.zipAttrsWith (
      name: values:
      if builtins.length values > 1 then
        throw "makeFlake: ${what} ${name} is defined in more than one layer"
      else
        builtins.head values
    );

  systems = [
    "aarch64-darwin"
    "aarch64-linux"
    "x86_64-darwin"
    "x86_64-linux"
  ];
in
self: layers:
let
  dirsOf =
    what: builtins.filter builtins.pathExists (map (layer: layer + "/${what}") ([ ../. ] ++ layers));

  args = {
    inputs = inputs // self.inputs // { inherit self; };
    lib = import ./. { inherit lib inputs; };
    modules = mergeLayers (map (getModules args) (dirsOf "modules"));
    traits = mergeLayers (map (getModules args) (dirsOf "traits"));
    overlays = lib.concatMap (dir: import dir args) (dirsOf "overlays");
    packages = pkgs: mergeUnique "packages" (map (dir: getPackages dir pkgs) (dirsOf "packages"));
    patches = mergeLists (map getPatches (dirsOf "patches"));
  };

  hosts = getModules args (lib.last layers + "/hosts");
  nixosConfigurations = makeHosts args "nixos" hosts;
  systemConfigs = makeHosts args "system-manager" hosts;

  perSystem =
    f:
    lib.foldl' lib.recursiveUpdate { } (
      map (system: lib.mapAttrs (_name: value: { ${system} = value; }) (f system)) systems
    );
in
{
  inherit (args) lib;
  inherit nixosConfigurations systemConfigs;

  agenix-rekey = args.inputs.agenix-rekey.configure {
    userFlake = args.inputs.self;
    inherit nixosConfigurations;
    # agenix-rekey only finds Home Manager users inside NixOS configs, so the
    # users of system-manager hosts are passed explicitly, named the same way
    homeConfigurations = lib.concatMapAttrs (
      host: system:
      lib.mapAttrs' (
        user: config: lib.nameValuePair "host-${host}-user-${user}" { inherit config; }
      ) system.config.home-manager.users
    ) systemConfigs;
  };
}
// perSystem (
  system:
  let
    pkgs = import args.inputs.nixpkgs {
      inherit system;
      inherit (args) overlays;
    };
  in
  {
    formatter = (args.inputs.treefmt-nix.lib.evalModule pkgs ../treefmt.nix).config.build.wrapper;

    packages = args.packages pkgs;

    devShells = mergeUnique "shells" (map (dir: getPackages dir pkgs) (dirsOf "shells"));
  }
)
