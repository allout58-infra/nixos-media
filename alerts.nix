# Email on failure, via nixos-common's workloads.alerts (OnFailure= -> msmtp
# -> Fastmail, at most one mail per unit per 6 h). ACME issuance + renewal
# units are added automatically.
#
# This host's worst outages were silent: immich-server crash-looped 153,914
# times over 16 days after the NFS mount race, and nobody knew. Units that
# need /mnt/* carry RequiresMountsFor -- but that only stops them starting
# without the mount. When the mount fails at boot the dependent unit ends up
# "inactive (dependency)", which is NOT a failure and never fires OnFailure=.
# That is how Immich sat dead for 20 days after 2026-12-05 with no email. So
# the mounts themselves are watched too (below).
{
  config,
  lib,
  ...
}: let
  # failureAlerts.units only takes service names, so the NFS mount units get
  # their OnFailure= as a drop-in on the fstab-generated unit instead.
  watchedMounts = ["mnt-data.mount" "mnt-media.mount"];
in {
  services.failureAlerts = {
    enable = true;
    passwordFile = config.age.secrets."fastmail-smtp-media".path;
    units = [
      # Silent by nature -- nothing user-facing breaks when these fail.
      "restic-backups-nixos-media"
      "tailscale-cert"
      "libation-pull"
      # NAS unreachable for 5 min at boot (media-mnt.nix).
      "wait-for-nas"

      "nginx"
      "postgresql"
      "jellyfin"
      "immich-server"
      "ersatztv"
      "audiobookshelf"
      "seerr"
      "podman-booklore"
      "podman-booklore-mariadb"
      "podman-immich-frame"

      "actual"
      "lubelogger"
      # Only fire on a real failure: with no migrated state these are
      # *skipped* (ConditionPathExists), which is not a failure.
      "podman-ts-budget"
      "podman-ts-car"
    ];
  };

  systemd.units = lib.genAttrs watchedMounts (u: {
    overrideStrategy = "asDropin";
    text = ''
      [Unit]
      OnFailure=notify-failure@${u}.service
    '';
  });
}
