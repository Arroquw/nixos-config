{
  disko.devices.disk.main = {
    type = "disk";
    device = "/dev/nvme0n1";
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "512M";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        root = {
          # Everything except the last 18G, which the swap partition below takes:
          # enough to hibernate 16G of RAM.
          end = "-18G";
          content = {
            type = "luks";
            name = "cryptroot";
            settings.crypttabExtraOpts = [ "tpm2-device=auto" ];
            # No passwordFile/keyFile set -> askPassword defaults true -> disko
            # prompts interactively for the passphrase during `disko --mode disko`.
            content = {
              type = "filesystem";
              format = "ext4";
              mountpoint = "/";
            };
          };
        };
        swap = {
          size = "100%";
          content = {
            type = "luks";
            name = "cryptswap";
            settings.crypttabExtraOpts = [ "tpm2-device=auto" ];
            # NOT randomEncryption -- this laptop only supports hibernate, not
            # suspend, and hibernate resume needs a persistent key to read back a
            # memory image written before reboot. Verify this nesting (LUKS-wrapped,
            # non-random, resumable swap) actually behaves as expected during the
            # real run; disko's own swap.nix example only demonstrates
            # randomEncryption-inside-LUKS or unencrypted-resumable swap, not both
            # properties together.
            content = {
              type = "swap";
              resumeDevice = true;
            };
          };
        };
      };
    };
  };
}
