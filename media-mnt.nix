{pkgs, ...}: let
  nasHost = "192.168.2.20";

  # Shared NFS options for the NAS exports.
  #
  # `nofail` keeps a dead NAS from hanging boot, but on its own it also lets boot
  # continue with the mount silently missing. The 2026-08-27 reboot hit systemd's
  # default 90s mount timeout while the NAS was still coming up, so /mnt/data never
  # mounted and immich-server crash-looped for 16 days. `retry=5` lets mount.nfs keep
  # trying for 5 minutes; the 10 minute unit timeout keeps systemd from killing that
  # retry loop partway through.
  #
  # `retry=` does NOT cover "Network is unreachable": mount.nfs treats it as fatal
  # and exits at once. That is what happened on the 2026-12-05 reboot --
  # NetworkManager-wait-online reported online before eno2 had an IPv4 route
  # (the profile has ipv4.may-fail=yes), both mounts failed in the same second,
  # and Immich stayed down for 20 days. wait-for-nas (below) gates the mounts on
  # the NAS's NFS port actually answering. `wants`, not `requires`: if the NAS is
  # truly down the mount still runs, fails, and alerts (see alerts.nix).
  nfsOptions = [
    "auto"
    "nofail"
    "noatime"
    "nolock"
    "intr"
    "tcp"
    "actimeo=1800"
    "retry=5"
    "x-systemd.mount-timeout=10min"
    "x-systemd.wants=wait-for-nas.service"
    "x-systemd.after=wait-for-nas.service"
  ];
in {
  fileSystems."/mnt/media" = {
    device = "${nasHost}:/mnt/tank/media";
    fsType = "nfs";
    options = nfsOptions;
  };
  fileSystems."/mnt/data" = {
    device = "${nasHost}:/mnt/tank/data";
    fsType = "nfs";
    options = nfsOptions;
  };

  systemd.services.wait-for-nas = {
    description = "Wait until the NAS NFS port (${nasHost}:2049) is reachable";
    wants = ["network-online.target"];
    after = ["network-online.target"];
    path = [pkgs.bash pkgs.coreutils];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      TimeoutStartSec = "6min";
    };
    # Up to 5 min, matching the retry=5 budget the mounts already have.
    script = ''
      for i in $(seq 1 300); do
        if timeout 1 bash -c '</dev/tcp/${nasHost}/2049' 2>/dev/null; then
          echo "NAS reachable after $i attempt(s)"
          exit 0
        fi
        sleep 1
      done
      echo "NAS ${nasHost}:2049 still unreachable after 5 minutes" >&2
      exit 1
    '';
  };
}
