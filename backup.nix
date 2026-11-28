{
  config,
  pkgs,
  ...
}: let
  nasHost = "192.168.2.20";
  nasUser = "backup-user";
  repo = "sftp:${nasUser}@${nasHost}:/mnt/tank/backup/nixos-media";

  sshKey = config.age.secrets."restic-ssh-key-media".path;

  # SQLite-backed services, stopped for the snapshot so restic never captures a
  # half-written database. ~26 MB between them, so the outage is seconds.
  quiesce = ["actual.service" "lubelogger.service"];
in {
  # ---------------------------------------------------------------------------
  # Backups, modelled on nixos-min/backup.nix: same idiom and prune policy,
  # but NAS user `backup-user` and a separate repository path.
  #
  # Scope is deliberately just the services migrated from the old `min`, which
  # had no backups there either. Media lives on the NAS already; Immich has its
  # own dumps.
  # ---------------------------------------------------------------------------

  services.restic.backups.nixos-media = {
    repository = repo;
    passwordFile = config.age.secrets."restic-repo-password".path;

    paths = [
      # NOTE the /var/lib/private prefix: actual runs DynamicUser=true, so
      # /var/lib/actual is a symlink and restic would archive just the link.
      "/var/lib/private/actual"
      "/var/lib/lubelogger"
      # The migrated budget/car node identities. Losing these means new nodes
      # with new names and new IPs.
      "/var/lib/tailscale-sidecars"
    ];

    exclude = [
      "*.tmp"
      "**/.cache"
    ];

    initialize = true;

    extraOptions = [
      "sftp.command='${pkgs.openssh}/bin/ssh -i ${sshKey} -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=/var/lib/restic/known_hosts ${nasUser}@${nasHost} -s sftp'"
    ];

    backupPrepareCommand = "${pkgs.systemd}/bin/systemctl stop ${toString quiesce}";
    # Runs even when the backup itself fails, so a dead NAS can't leave the
    # apps down.
    backupCleanupCommand = "${pkgs.systemd}/bin/systemctl start ${toString quiesce}";

    timerConfig = {
      OnCalendar = "daily";
      Persistent = true;
      RandomizedDelaySec = "30m";
    };

    pruneOpts = [
      "--keep-daily 7"
      "--keep-weekly 4"
      "--keep-monthly 6"
    ];
  };

  systemd.tmpfiles.settings.restic-nixos-media = {
    "/var/lib/restic"."d" = {
      mode = "0700";
      user = "root";
      group = "root";
    };
  };

  # The module's wrapper (restic-nixos-media) carries repo + password for
  # `snapshots` / `restore` by hand.
  environment.systemPackages = [pkgs.restic];
}
