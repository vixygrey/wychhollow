{ lib, pkgs, ... }:
{
  # Shared PostgreSQL 19 cluster on /srv/postgresql/19 serving Ente, Miniflux, and Atuin (the services decision).
  # Strictly Unix socket (/run/postgresql) with peer auth; zero TCP listeners.
  services.postgresql = {
    enable = true;
    package = pkgs.postgresql_19;
    dataDir = "/srv/postgresql/19";
    enableTCPIP = false;

    # Miniflux and Atuin register their own databases/users via createDatabaseLocally/database.createLocally.
    # Register Ente here so all three shared cluster databases exist cleanly with zero duplicate entries.
    ensureDatabases = [ "ente" ];
    ensureUsers = [
      {
        name = "ente";
        ensureDBOwnership = true;
      }
    ];

    authentication = lib.mkForce ''
      # Local Unix socket peer authentication only (zero TCP listeners, the services decision).
      local all postgres peer map=postgres
      local sameuser all peer
    '';

    # Tuned for the 256 MB memory budget (NFR-RES-001) on a 4 GB t4g.medium.
    # jit = "off" keeps MemoryDenyWriteExecute = true enabled in upstream PostgreSQL hardening.
    settings = {
      listen_addresses = lib.mkForce "";
      shared_buffers = "64MB";
      effective_cache_size = "128MB";
      work_mem = "4MB";
      maintenance_work_mem = "32MB";
      max_connections = 40;
      jit = "off";
      log_connections = false;
      log_disconnections = false;
      log_statement = "none";
    };
  };

  systemd = {
    tmpfiles.rules = [
      "d /srv/postgresql 0750 postgres postgres -"
      "d /srv/postgresql/19 0700 postgres postgres -"
    ];

    services.postgresql = {
      unitConfig.OnFailure = [ "notify-ntfy@%n.service" ];
      serviceConfig.MemoryMax = "256M";
    };
  };
}
