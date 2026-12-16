{
  config,
  lib,
  pkgs,
  ports,
  hardening,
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

  stalwartPkg = pkgs.stalwart-1x;
  stalwartCli = pkgs.stalwart-cli;

  # Stalwart 1.x parses --config as the DataStore only (crates/store/src/registry/local.rs);
  # listeners, domains, routes and accounts are database objects applied with stalwart-cli.
  # RocksDB on the /srv volume; nothing in this file is secret.
  configJson = builtins.toJSON {
    "@type" = "RocksDb";
    path = "/srv/stalwart/db";
  };

  # AWS region as an S3StoreRegion variant name: "us-west-2" -> "UsWest2".
  s3RegionVariant = lib.concatMapStringsSep "" (
    part: lib.toUpper (lib.substring 0 1 part) + lib.substring 1 (lib.stringLength part) part
  ) (lib.splitString "-" awsRegion);

  # Declarative plan (NDJSON) applied idempotently by stalwart-cli after every start.
  # Secret values are NOT here: @...@ placeholders are substituted at runtime from
  # /run/secrets into a tmpfs-only rendered plan, so no secret enters /nix/store.
  planTemplate = ''
    {"@type":"upsert","object":"DnsServer","matchOn":["name"],"value":{"route53":{"@type":"Route53","name":"route53","description":"Route 53, ACME DNS-01 challenges and mail DNS (ADR-0002); instance profile","region":"${awsRegion}","accessKeyId":"","secretKey":""}}}
    {"@type":"upsert","object":"AcmeProvider","matchOn":["name"],"value":{"acme":{"@type":"AcmeProvider","name":"acme","description":"Let's Encrypt via DNS-01 on Route 53 for ${mailFqdn} (ADR-0002)","directory":"https://acme-v02.api.letsencrypt.org/directory","challengeType":"Dns01","contact":{"mailto":"${alertEmail}"},"accountKey":"","accountUri":"","issuerDomainNames":{},"caaIdentities":{},"renewBefore":"R34","preferredChain":null,"reuseKey":true}}}
    {"@type":"upsert","object":"Domain","matchOn":["name"],"value":{"maildom":{"name":"${domain}","enable":true,"aliases":{},"description":"Primary mail domain","certificateManagement":{"@type":"Automatic","acmeProviderId":"#acme","subjectAlternativeNames":{"1":"${mailFqdn}"}},"dkimManagement":{"@type":"Automatic"},"dnsManagement":{"@type":"Manual"},"catchAllAddress":null,"subAddressing":{"@type":"Enabled"},"allowRelaying":false,"reportAddressUri":null}}}
    {"@type":"upsert","object":"Listener","matchOn":["name"],"value":{"smtp":{"name":"smtp","bind":{"0":"[::]:${toString ports.public.smtp}"},"protocol":"Smtp","useTls":true,"implicitTls":false},"submissions":{"name":"submissions","bind":{"0":"[::]:${toString ports.public.smtps}"},"protocol":"Smtp","useTls":true,"implicitTls":true},"submission":{"name":"submission","bind":{"0":"[::]:${toString ports.public.submission}"},"protocol":"Smtp","useTls":true,"implicitTls":false},"imaps":{"name":"imaps","bind":{"0":"[::]:${toString ports.public.imaps}"},"protocol":"Imap","useTls":true,"implicitTls":true},"http":{"name":"http","bind":{"0":"127.0.0.1:${toString ports.loopback.stalwartHttp}"},"protocol":"Http","useTls":false,"implicitTls":false}}}
    {"@type":"upsert","object":"BlobStore","matchOn":["name"],"value":{"s3":{"@type":"S3","name":"s3","description":"Message blobs on S3 (ADR-0009); metadata stays in RocksDB","region":{"@type":"${s3RegionVariant}"},"bucket":"${bucketPrefix}-mail-blobs","verifyAfterWrite":false}}}
    {"@type":"upsert","object":"MtaRoute","matchOn":["name"],"value":{"local":{"@type":"Local","name":"local","description":"Local delivery"},"ses":{"@type":"Relay","name":"ses","description":"Amazon SES relay :587 STARTTLS, Easy DKIM signs (ADR-0002)","host":"email-smtp.${sesRegion}.amazonaws.com","port":587,"protocol":"Smtp","implicitTls":false,"auth":{"@type":"Basic","username":"@SES_SMTP_USER@","secret":"@SES_SMTP_PASSWORD@"}}}}
    {"@type":"update","object":"MtaOutboundStrategy","value":{"connection":"true","schedule":"true","tls":"true","route":{"match":{"0":{"if":"is_local_domain('*', rcpt_domain)","then":"'local'"}},"else":"'ses'"}}}
    {"@type":"upsert","object":"Account","matchOn":["name"],"value":{"ente":{"@type":"User","name":"ente","domainId":"#maildom","description":"Internal relay account for Ente (loopback SMTP :587), ente@${domain}","credentials":[{"@type":"Password","credentialId":"ente-smtp","secret":"@ENTE_SMTP_PASSWORD@"}],"roles":{"@type":"User"}}}}
    {"@type":"update","object":"SystemSettings","value":{"defaultHostname":"${mailFqdn}","defaultDomainId":"#maildom","services":{"Jmap":{"hostname":"${mailFqdn}","cleartext":false},"Caldav":{"hostname":"${mailFqdn}","cleartext":false},"Carddav":{"hostname":"${mailFqdn}","cleartext":false},"Imap":{"hostname":"${mailFqdn}","cleartext":false},"Smtp":{"hostname":"${mailFqdn}","cleartext":false}}}}
    {"@type":"update","object":"Security","value":{"authBanRate":{"count":5,"period":"15m"},"abuseBanRate":{"count":5,"period":"15m"},"scanBanRate":{"count":5,"period":"15m"}}}
    {"@type":"update","object":"DataRetention","value":{"backupTarget":{"@type":"FileSystem","path":"/srv/_dumps/stalwart"},"backupSchedule":{"@type":"Daily","hour":3,"minute":0}}}
    {"@type":"update","object":"Tracer","value":{"@type":"Journal","enable":true,"level":"Info","lossy":false}}
  '';

  # Renders the plan template with secrets from /run/secrets into a tmpfs file.
  renderPlan = pkgs.writeShellApplication {
    name = "wych-stalwart-render-plan";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      set -euo pipefail
      OUT=/run/stalwart-apply/plan.ndjson
      PLAN="$(cat /etc/stalwart/plan.ndjson.in)"
      PLAN="''${PLAN//@SES_SMTP_USER@/"$(cat /run/secrets/stalwart-ses-smtp-user)"}"
      PLAN="''${PLAN//@SES_SMTP_PASSWORD@/"$(cat /run/secrets/stalwart-ses-smtp-password)"}"
      PLAN="''${PLAN//@ENTE_SMTP_PASSWORD@/"$(cat /run/secrets/ente-smtp-password)"}"
      printf '%s\n' "$PLAN" > "$OUT"
      chmod 0600 "$OUT"
    '';
  };

  # Server wrapper: pin the recovery admin from /run/secrets so bootstrap/first start
  # never prints a random password into the journal (#122).
  serveWrapper = pkgs.writeShellScript "stalwart-serve" ''
    export STALWART_RECOVERY_ADMIN="admin:$(cat /run/secrets/stalwart-admin-password)"
    exec ${lib.getExe stalwartPkg} --config /etc/stalwart/config.json
  '';
in
{
  # Stalwart 1.x all-in-one mail, JMAP, CalDAV (incl. VTODO task lists), and CardDAV
  # (ADR-0002, ADR-0009, ADR-0021). The nixpkgs services.stalwart module targets 0.15
  # (TOML --config), so the unit is defined directly here against stalwart 1.2.4 (#122).
  # Secrets reach the service only via /run/secrets at runtime (NFR-SEC-008).

  environment.etc = {
    "stalwart/config.json".text = configJson;
    "stalwart/plan.ndjson.in".text = planTemplate;
  };

  systemd = {
    tmpfiles.rules = [
      "d /srv/stalwart 0750 stalwart stalwart -"
      "d /srv/stalwart/db 0750 stalwart stalwart -"
      "d /srv/_dumps/stalwart 0750 stalwart backup -"
    ];

    services.stalwart = {
      description = "Stalwart 1.x mail, JMAP, CalDAV and CardDAV server";
      wantedBy = [ "multi-user.target" ];
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      unitConfig.OnFailure = [ "notify-ntfy@%n.service" ];
      environment.AWS_REGION = awsRegion;
      serviceConfig =
        (hardening {
          stateDir = "/srv/stalwart";
          readWritePaths = [ "/srv/_dumps/stalwart" ];
          capabilities = [ "CAP_NET_BIND_SERVICE" ];
          memoryMax = "384M";
        }).serviceConfig
        // {
          User = "stalwart";
          Group = "stalwart";
          WorkingDirectory = "/srv/stalwart";
          ExecStart = serveWrapper;
        };
    };

    # Applies the declarative plan after every server start; upsert/update ops make it
    # a no-op when the database already matches (#122). Runs as root because the plan
    # mixes secrets owned by different services (SES by stalwart, ente@ by ente); the
    # rendered plan lives only in a 0700 tmpfs /run directory, never in /nix/store.
    services.stalwart-apply = {
      description = "Apply the declarative Stalwart plan (idempotent)";
      wantedBy = [ "multi-user.target" ];
      requires = [ "stalwart.service" ];
      after = [ "stalwart.service" ];
      unitConfig.OnFailure = [ "notify-ntfy@%n.service" ];
      serviceConfig =
        (hardening {
          capabilities = [ ];
          memoryMax = "64M";
        }).serviceConfig
        // {
          Type = "oneshot";
          RemainAfterExit = true;
          RuntimeDirectory = "stalwart-apply";
          RuntimeDirectoryMode = "0700";
          ExecStart = pkgs.writeShellScript "stalwart-apply" ''
            set -euo pipefail
            ${lib.getExe renderPlan}
            # Wait for the management API, bounded; first start needs a moment to open :8080.
            for _ in $(seq 1 60); do
              if ${lib.getExe pkgs.curl} -fsS -o /dev/null "http://127.0.0.1:${toString ports.loopback.stalwartHttp}/api" 2>/dev/null; then
                break
              fi
              sleep 2
            done
            STALWART_URL="http://127.0.0.1:${toString ports.loopback.stalwartHttp}/api" \
            STALWART_USER="admin" \
            STALWART_PASSWORD="$(cat /run/secrets/stalwart-admin-password)" \
              ${lib.getExe stalwartCli} apply --file /run/stalwart-apply/plan.ndjson
          '';
        };
    };
  };
}
