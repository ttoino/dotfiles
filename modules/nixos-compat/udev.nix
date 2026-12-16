# The distribution's udev reads rules from /etc/udev/rules.d, where each file
# is linked next to its own
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.udev;

  rules = pkgs.runCommand "nixos-compat-udev-rules" { inherit (cfg) extraRules; } ''
    mkdir $out
    for package in ${lib.escapeShellArgs cfg.packages}; do
      for rule in "$package"/{etc,lib}/udev/rules.d/*.rules; do
        [ -e "$rule" ] && ln -s "$rule" $out/
      done
    done
    if [ -n "$extraRules" ]; then
      printf '%s\n' "$extraRules" > $out/99-local.rules
    fi
  '';
in
{
  options.services.udev = {
    packages = lib.mkOption {
      type = with lib.types; listOf path;
      default = [ ];
      description = "Packages whose udev rules are added.";
    };

    extraRules = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Rules added to /etc/udev/rules.d/99-local.rules.";
    };
  };

  config.environment.etc."udev/rules.d" = lib.mkIf (cfg.packages != [ ] || cfg.extraRules != "") {
    source = rules;
  };
}
