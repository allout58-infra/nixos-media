# Email on failure, via nixos-common's workloads.alerts (OnFailure= -> msmtp
# -> Fastmail, at most one mail per unit per 6 h). ACME issuance + renewal
# units are added automatically.
#
# This host's worst outages were silent: immich-server crash-looped 153,914
# times over 16 days after the NFS mount race, and nobody knew. Units that
# need /mnt/* carry RequiresMountsFor, so a missing NAS mount surfaces here as
# their failure.
{config, ...}: {
  services.failureAlerts = {
    enable = true;
    passwordFile = config.age.secrets."fastmail-smtp-media".path;
    units = [
      # Silent by nature -- nothing user-facing breaks when these fail.
      "restic-backups-nixos-media"
      "tailscale-cert"
      "libation-pull"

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
}
