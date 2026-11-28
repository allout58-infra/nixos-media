# Actual Budget, moved here from the old `min` (docker compose + Tailscale
# sidecar). Reached only as https://budget.<tailnet>.ts.net.
#
# DynamicUser: state is really in /var/lib/private/actual, and /var/lib/actual
# is a symlink. Back up / copy the private path (see backup.nix).
{...}: {
  imports = [
    (import ./tailscale-sidecar.nix {
      name = "budget";
      port = 5006;
    })
  ];

  services.actual = {
    enable = true;
    settings = {
      hostname = "127.0.0.1";
      port = 5006; # Actual's usual port; 3000 (the module default) is taken here.
    };
  };
}
