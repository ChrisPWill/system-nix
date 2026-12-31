{
  config,
  lib,
  pkgs,
  ...
}: {
  home.packages =
    lib.optionals config.appApproved.google-cloud-sdk [
      pkgs.google-cloud-sdk
    ]
    ++ lib.optionals config.appApproved.cloudflared [pkgs.cloudflared];
}
