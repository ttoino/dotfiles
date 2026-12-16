# The distribution's frontend may only look for backends in /usr/share, so it
# wouldn't find xdg-desktop-portal-hyprland
{
  home-manager.sharedModules = [
    (
      {
        config,
        lib,
        pkgs,
        ...
      }:
      let
        frontend = pkgs.writeShellScript "xdg-desktop-portal" ''
          case ":''${XDG_CURRENT_DESKTOP:-}:" in
            *:Hyprland:*) ;;
            *) [ -x /usr/libexec/xdg-desktop-portal ] && exec /usr/libexec/xdg-desktop-portal ;;
          esac
          exec ${pkgs.xdg-desktop-portal}/libexec/xdg-desktop-portal
        '';
      in
      lib.mkIf config.xdg.portal.enable {
        xdg.configFile."systemd/user/xdg-desktop-portal.service.d/50-nix.conf".text = ''
          [Service]
          ExecStart=
          ExecStart=${frontend}
        '';
      }
    )
  ];
}
