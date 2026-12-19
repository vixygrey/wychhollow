{
  config,
  lib,
  inputs,
  ...
}:
let
  # Non-secret, environment-identifying site parameters. The `site` flake input
  # defaults to nix/site/site.json (RFC 2606 placeholders only, safe for public Git).
  # Deploy and AMI builds replace it with `--override-input site path:<dir>`, where
  # <dir>/site.json is written from the WYCH_SITE_JSON Actions secret (see
  # scripts/write-site-input.sh), so real values never enter this repository.
  site = lib.importJSON "${inputs.site}/site.json";

  placeholder = {
    domain = "example.com";
    bucketPrefix = "vc-000000";
    nixCachePublicKey = "wych-cache-1:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
  };

  cfg = config.wych.site;

  # DNS name: lowercase labels, at least one dot, alphabetic TLD.
  domainType = lib.types.strMatching "([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\\.)+[a-z]{2,63}";
  # S3-safe, dot-free bucket prefix (buckets are `${bucketPrefix}-<name>`).
  bucketPrefixType = lib.types.strMatching "[a-z0-9][a-z0-9-]{1,38}[a-z0-9]";
  regionType = lib.types.strMatching "[a-z]{2}(-[a-z]+)+-[0-9]";
  emailType = lib.types.strMatching "[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+";
  # Nix signing public key: `<name>:<base64 of a 32-byte ed25519 public key>`.
  nixPublicKeyType = lib.types.strMatching "[A-Za-z0-9._-]+:[A-Za-z0-9+/]{43}=";
in
{
  options.wych.site = {
    domain = lib.mkOption {
      type = domainType;
      default = site.domain;
      description = "Apex domain served by wych (placeholder in public Git; supplied by the `site` flake input).";
    };

    bucketPrefix = lib.mkOption {
      type = bucketPrefixType;
      default = site.bucketPrefix;
      description = "Non-identifying S3 bucket prefix matching cdk/config.json.";
    };

    awsRegion = lib.mkOption {
      type = regionType;
      default = site.awsRegion;
      description = "Primary AWS region hosting wych and server S3 buckets.";
    };

    sesRegion = lib.mkOption {
      type = regionType;
      default = site.sesRegion;
      description = "Amazon SES region for outbound SMTP submission.";
    };

    alertEmail = lib.mkOption {
      type = emailType;
      default = site.alertEmail;
      description = "ACME registration contact email (placeholder in public Git).";
    };

    nixCachePublicKey = lib.mkOption {
      type = nixPublicKeyType;
      default = site.nixCachePublicKey;
      description = ''
        Public half of the CI binary-cache signing key (GitHub secret NIX_CACHE_SIGNING_KEY).
        The host trusts only closures signed by this key (the nixos-host decision).
      '';
    };

    isPlaceholder = lib.mkOption {
      type = lib.types.bool;
      readOnly = true;
      default =
        cfg.domain == placeholder.domain
        || cfg.bucketPrefix == placeholder.bucketPrefix
        || cfg.nixCachePublicKey == placeholder.nixCachePublicKey;
      description = ''
        True while the configuration still carries the public placeholder site values.
        Deploy and AMI workflows refuse to build when this is true.
      '';
    };
  };
}
