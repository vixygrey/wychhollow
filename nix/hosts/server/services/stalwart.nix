{
  config,
  lib,
  pkgs,
  ports,
  ...
}:
let
  inherit (config.wych.site)
    domain
    bucketPrefix
    awsRegion
    sesRegion
    alertEmail
    ;
  mailFqdn = "mail.${domain}";
in
{
  # Stalwart 1.x all-in-one mail, JMAP, CalDAV (incl. VTODO tasks), and CardDAV server (the certificates decision, the mail-storage decision, the services decision).
  # Secrets are loaded via systemd LoadCredential -> %{file:/run/credentials/stalwart.service/...}% (zero secrets in /nix/store).
  services.stalwart = {
    enable = true;
    stateVersion = "26.11";
    package = pkgs.stalwart-1x;
    openFirewall = false;
    dataDir = "/srv/stalwart";
    user = "stalwart";
    group = "stalwart";

    credentials = {
      admin_password = "/run/secrets/stalwart-admin-password";
      ses_smtp_user = "/run/secrets/stalwart-ses-smtp-user";
      ses_smtp_password = "/run/secrets/stalwart-ses-smtp-password";
    };

    settings = {
      server = {
        hostname = mailFqdn;
        listener = {
          smtp = {
            bind = [ "[::]:${toString ports.public.smtp}" ];
            protocol = "smtp";
          };
          submissions = {
            bind = [ "[::]:${toString ports.public.smtps}" ];
            protocol = "smtp";
            tls.implicit = true;
          };
          submission = {
            bind = [ "[::]:${toString ports.public.submission}" ];
            protocol = "smtp";
          };
          imaps = {
            bind = [ "[::]:${toString ports.public.imaps}" ];
            protocol = "imap";
            tls.implicit = true;
          };
          http = {
            bind = [ "127.0.0.1:${toString ports.loopback.stalwartHttp}" ];
            protocol = "http";
          };
        };
        # Built-in brute-force login protection (HARDEN-4).
        auto-ban = {
          auth = {
            rate = "5/15m";
          };
          abuse = {
            rate = "5/15m";
          };
          scan = {
            rate = "5/15m";
          };
        };
      };

      http = {
        use-x-forwarded = true;
      };

      # RocksDB index on /srv/stalwart/db; message blobs and attachments directly on S3 (the mail-storage decision).
      store = {
        db = {
          type = "rocksdb";
          path = "/srv/stalwart/db";
          compression = "lz4";
        };
        s3 = {
          type = "s3";
          bucket = "${bucketPrefix}-mail-blobs";
          region = awsRegion;
          compression = "lz4";
        };
      };

      storage = {
        data = "db";
        fts = "db";
        lookup = "db";
        blob = "s3";
        directory = "internal";
      };

      # Stalwart manages its own ACME DNS-01 certificate for mail.<domain> via Route 53 (the certificates decision).
      acme.letsencrypt = {
        directory = "https://acme-v02.api.letsencrypt.org/directory";
        challenge = "dns-01";
        provider = "route53";
        contact = [ alertEmail ];
        domains = [ mailFqdn ];
        cache = "/srv/stalwart/acme";
      };

      # Outbound mail relays through Amazon SES :587 STARTTLS; SES Easy DKIM signs outbound mail.
      queue = {
        route.ses = {
          type = "relay";
          address = "email-smtp.${sesRegion}.amazonaws.com";
          port = 587;
          protocol = "smtp";
          tls.implicit = false;
          auth = {
            username = "%{file:/run/credentials/stalwart.service/ses_smtp_user}%";
            secret = "%{file:/run/credentials/stalwart.service/ses_smtp_password}%";
          };
        };
        strategy.route = [
          {
            "if" = "is_local_domain('*', rcpt_domain)";
            "then" = "'local'";
          }
          {
            "else" = "'ses'";
          }
        ];
      };

      # The owner's TOTP (HARDEN-9), the refusal of the owner's password over IMAP, SMTP,
      # JMAP, CalDAV, and CardDAV that TOTP brings (HARDEN-10), and the per-device app
      # passwords (CLIENT-8) are account state in Stalwart's data store, not settings here:
      # docs/runbooks/mail-sign-in.md sets them up and checks them after go-live and after
      # each restore. Nothing here may enable a sign-in path that bypasses TOTP for the
      # owner's password. The fallback admin below is a separate principal, not the owner.
      authentication.fallback-admin = {
        user = "admin";
        secret = "%{file:/run/credentials/stalwart.service/admin_password}%";
      };

      # CalDAV & CardDAV enabled (serves default VTODO task lists alongside calendars & contacts).
      jmap.protocol.enabled = true;
      dav.protocol.enabled = true;

      # Privacy-bounded journal logging at info level (PRIV-3).
      tracer.journal = {
        type = "journal";
        level = "info";
        enable = true;
      };
    };
  };

  systemd = {
    tmpfiles.rules = [
      "d /srv/stalwart 0750 stalwart stalwart -"
      "d /srv/stalwart/acme 0750 stalwart stalwart -"
      "d /srv/_dumps/stalwart 0750 stalwart backup -"
    ];

    services.stalwart = {
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      unitConfig.OnFailure = [ "notify-ntfy@%n.service" ];
      environment = {
        AWS_REGION = awsRegion;
      };
      serviceConfig = {
        MemoryMax = lib.mkDefault "384M";
        ReadWritePaths = [
          "/srv/stalwart"
          "/srv/_dumps/stalwart"
        ];
      };
    };
  };
}
