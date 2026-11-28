# LubeLogger, moved here from the old `min` (docker compose + Tailscale
# sidecar). Reached only as https://car.<tailnet>.ts.net.
#
# Layout under /var/lib/lubelogger (static user, not DynamicUser):
#   data/                           -- what the container mounted at /App/data
#   .aspnet/DataProtection-Keys/    -- ASP.NET keys ($HOME is /var/lib/lubelogger).
#                                      Losing them invalidates every session/cookie.
{...}: {
  imports = [
    (import ./tailscale-sidecar.nix {
      name = "car";
      port = 5000;
    })
  ];

  # Module default binds http://localhost:5000.
  services.lubelogger.enable = true;
}
