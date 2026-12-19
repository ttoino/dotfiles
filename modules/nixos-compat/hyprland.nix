# NixOS's programs.hyprland pulls in most of its desktop stack, which the
# distribution already provides, so only the session is added
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.hyprland;
  name = if cfg.withUWSM then "hyprland-uwsm" else "hyprland";

  # Absolute paths, because the display manager's PATH has no Nix profiles
  session = pkgs.writeTextFile {
    inherit name;
    destination = "/share/wayland-sessions/${name}.desktop";
    text = lib.generators.toINI { } {
      "Desktop Entry" = {
        Name = if cfg.withUWSM then "Hyprland (UWSM)" else "Hyprland";
        Comment = "An intelligent dynamic tiling Wayland compositor";
        Exec =
          if cfg.withUWSM then
            "${lib.getExe pkgs.uwsm} start -F -- ${lib.getExe cfg.package}"
          else
            lib.getExe cfg.package;
        Type = "Application";
        DesktopNames = "Hyprland";
      };
    };
  };
in
{
  options.programs.hyprland = {
    enable = lib.mkEnableOption "the Hyprland session";
    withUWSM = lib.mkEnableOption "starting Hyprland with UWSM";
    package = lib.mkPackageOption pkgs "hyprland" { };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ] ++ lib.optional cfg.withUWSM pkgs.uwsm;
    systemd.packages = lib.optional cfg.withUWSM pkgs.uwsm;

    # Display managers also read sessions from /usr/local/share
    systemd.tmpfiles.rules = [
      "d /usr/local/share/wayland-sessions 0755 root root -"
      "L+ /usr/local/share/wayland-sessions/${name}.desktop - - - - ${session}/share/wayland-sessions/${name}.desktop"
    ];
  };
}
