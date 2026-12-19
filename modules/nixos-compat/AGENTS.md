# NixOS compat

`modules/nixos-compat` declares the NixOS options that system-manager lacks, for
hosts with `kind = "system-manager"`, so the modules' `nixos.nix` work there:

- options it can translate write drop-ins and `/etc` files for the
  distribution's own services: logind, PAM services with `text`, Docker, zsh,
  BlueZ, NetworkManager, systemd-oomd, GDM and getty autologin, sudo rules
  (in `sudoers.d`), udev rules, the time zone, locale and hostname, and the
  Hyprland session with uwsm's user units. Where the distribution's program has
  no drop-in directory
  (BlueZ, GDM, `/etc/hosts`, the locale), the file is replaced.
- NixOS modules that only produce systemd units and `/etc` files are imported
  as they are (acpid, btrbk, Caddy, nix-gc, wireshark), with a shim where they
  expect something the distribution owns, such as `DynamicUser` instead of a
  system user, or the distribution's setuid sudo
- users and groups are only added, with systemd-sysusers (`users.nix`): system
  users, the groups something needs, and the memberships in `extraGroups`.
  Existing accounts are never changed or removed. agenix decrypts in units
  ordered around it.
- options it can't translate (`stubs.nix`) accept any value and produce an
  **evaluation warning** when set, so nothing is dropped silently. Extend
  these lists rather than adding a `system-manager.nix` that silently skips a
  setting.
- what the distribution already takes care of (`provided` in `stubs.nix`) is
  accepted without a warning
- disabling a service the distribution runs leaves it alone: compat only adds
  settings, it doesn't stop the distribution's services

system-manager declares `boot` as a single raw value, so only one module can
define anything under it. `base` sets the kernel, which is why `boot` and
`catppuccin` still opt out with `{ }`.

system-manager can't write drop-ins for the distribution's units (it has no
`overrideStrategy`), so compat writes them as `/etc/systemd/system/<unit>.d/`
files.

Nix's programs read their configuration from `/etc` with NixOS's paths, not the
distribution's: zsh reads `/etc/zprofile` (compat sources `/etc/profile` there,
for system-manager's PATH), and dbus-daemon reads `/etc/dbus-1/session.conf`.
Nix's PAM can't parse the distribution's `@include` lines either, so PAM
services that `include login` get a `nixos-compat-login` stack built from Nix's
`pam_unix`. `/etc/zshrc` may belong to the Nix installer, so the parts of
NixOS's that matter, its `zinputrc` included, go to Home Manager's
`initContent`.
Check which paths a Nix program reads before relying on the distribution's
configuration. system-manager's `systemd.package` is systemd-minimal, which
leaves out tools such as `systemd-sysusers`.
