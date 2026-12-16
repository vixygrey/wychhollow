# Pin Stalwart to 1.2.4 (ADR-0020). nixos-26.11 ships 1.2.0; the online backup
# schedule (#86) needs >= 1.2.2, and #122 fixes 1.x startup against this release.
# Per the repo rule, a single-package bump lives in this documented overlay, never
# in a second nixpkgs input. Hashes from nixos-unstable's stalwart_1 1.2.4.
{ stalwart_1, fetchFromGitHub }:
stalwart_1.overrideAttrs (old: {
  version = "1.2.4";
  src = fetchFromGitHub {
    owner = "stalwartlabs";
    repo = "stalwart";
    tag = "v1.2.4";
    hash = "sha256-bppWkXSE4sbDEcv5iOP/MJfov0PP3QLcKF+wxk1sf0c=";
  };
  cargoHash = "sha256-gLD4CWx53wsktQVZ9eZ1S8XeW9CwDSXWvRkbO9J+Kck=";
  # 1.2.4 added the "exchange" feature and builds "foundationdb" unconditionally;
  # match nixos-unstable's feature list so the bin crate compiles.
  buildFeatures = [
    "sqlite"
    "postgres"
    "mysql"
    "rocks"
    "foundationdb"
    "s3"
    "redis"
    "keep"
    "azure"
    "nats"
    "exchange"
  ];
  # Upstream's release profile (lto=true, codegen-units=1) OOM-kills the CI runner
  # during the final link of the stalwart bin; build without LTO there.
  env = (old.env or { }) // {
    CARGO_PROFILE_RELEASE_LTO = "false";
    CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "16";
  };
})
