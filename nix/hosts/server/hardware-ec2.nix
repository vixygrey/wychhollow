{ lib, ... }:
{
  # Graviton ARM64 uses UEFI boot; disable amazon-init so UserData is never evaluated as Nix (FR-INFRA-004).
  ec2.efi = true;
  virtualisation = {
    amazon-init.enable = false;
    diskSize = 30 * 1024;
  };

  # The retained /srv data volume (format guard, mount, ordering) lives in ./srv.nix.

  swapDevices = [
    {
      device = "/swapfile";
      size = 2048;
    }
  ];

  boot.kernel.sysctl = {
    "vm.swappiness" = lib.mkDefault 10;
  };
}
