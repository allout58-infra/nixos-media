# A Tailscale node of its own in front of one loopback-only native service.
#
# Usage, from a service module's `imports`:
#   (import ./tailscale-sidecar.nix {name = "budget"; port = 5006;})
#
# Gives `https://<name>.<tailnet>.ts.net` via `tailscale serve`, exactly as the
# docker-compose sidecars on the old `min` did. Those node identities were
# migrated, not recreated, so client URLs did not change.
#
# Why --network=host + userspace networking: the app stays bound to 127.0.0.1
# (no firewall change), and in userspace mode the sidecar's :443 lives inside
# tailscaled's own netstack -- it never binds a host socket (nginx keeps 80/443)
# and never touches the host tailscaled's tailscale0. `--port=0` picks a random
# UDP port so it does not fight the host tailscaled over 41641.
{
  name,
  port,
}: {pkgs, ...}: let
  stateDir = "/var/lib/tailscale-sidecars/${name}";
  serveConfig = pkgs.writeText "ts-serve-${name}.json" (builtins.toJSON {
    TCP."443".HTTPS = true;
    # containerboot substitutes ${TS_CERT_DOMAIN} at runtime.
    Web."\${TS_CERT_DOMAIN}:443".Handlers."/".Proxy = "http://127.0.0.1:${toString port}";
    AllowFunnel."\${TS_CERT_DOMAIN}:443" = false;
  });
in {
  virtualisation.oci-containers.containers."ts-${name}" = {
    image = "docker.io/tailscale/tailscale:latest";
    environment = {
      TS_HOSTNAME = name;
      TS_USERSPACE = "true";
      TS_STATE_DIR = "/var/lib/tailscale";
      TS_SERVE_CONFIG = "/config/ts-serve.json";
      TS_TAILSCALED_EXTRA_ARGS = "--port=0";
      # Must restate the migrated nodes' existing prefs: containerboot runs
      # `tailscale up`, which refuses to start if any non-default setting in
      # tailscaled.state goes unmentioned. Both nodes were enrolled with this
      # tag on the old host (which is also why their keys never expire).
      TS_EXTRA_ARGS = "--advertise-tags=tag:container";
    };
    volumes = [
      "${stateDir}:/var/lib/tailscale:rw"
      "${serveConfig}:/config/ts-serve.json:ro"
    ];
    log-driver = "journald";
    extraOptions = ["--network=host"];
  };

  # No auth key is mounted, on purpose: without migrated state the container
  # would otherwise register a brand-new node (`budget-1`) and squat the name's
  # successor. Skip instead; if the node key has expired, re-auth by hand with
  # `podman exec ts-<name> tailscale up`.
  systemd.services."podman-ts-${name}".unitConfig.ConditionPathExists = "${stateDir}/tailscaled.state";

  systemd.tmpfiles.settings."tailscale-sidecar-${name}" = {
    "${stateDir}"."d" = {
      mode = "0700";
      user = "root";
      group = "root";
    };
  };
}
