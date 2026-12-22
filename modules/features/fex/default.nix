{
  flake.modules.nixos.fex = {
    pkgs,
    lib,
    config,
    ...
  }: let
    interpreter = "${pkgs.fex}/bin/FEX";
    commonBinfmt = {
      inherit interpreter;
      offset = 0;
      preserveArgvZero = true;
      fixBinary = true;
      matchCredentials = true;
      wrapInterpreterInShell = false;
    };
  in {
    key = "flake.modules.nixos.fex";

    options = {
      fex.binfmt.enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Register FEX x86/x86_64 binfmt_misc handlers on the host kernel.";
      };

      # Allow desktop users to run muvm (libkrun /dev/kvm 4K-page microVM)
      users.users = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule ({config, ...}: {
            config.extraGroups = lib.mkIf config.isNormalUser ["kvm"];
          })
        );
      };
    };

    config = {
      assertions = [
        {
          assertion = pkgs.stdenv.hostPlatform.isAarch64 && pkgs.stdenv.hostPlatform.isLinux;
          message = "fex is only supported on aarch64-linux.";
        }
      ];

      environment.systemPackages = with pkgs; [
        fex
        muvm
        squashfuse
        erofs-utils
      ];

      # Needed for FEX unprivileged SquashFS/EROFS RootFS mounts
      programs.fuse.userAllowOther = true;

      boot.binfmt.registrations = lib.mkIf config.fex.binfmt.enable {
        FEX-x86_64 =
          commonBinfmt
          // {
            magicOrExtension = ''\x7fELF\x02\x01\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x02\x00\x3e\x00'';
            mask = ''\xff\xff\xff\xff\xff\xfe\xfe\x00\x00\x00\x00\xff\xff\xff\xff\xff\xfe\xff\xff\xff'';
          };

        FEX-x86 =
          commonBinfmt
          // {
            magicOrExtension = ''\x7fELF\x01\x01\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x02\x00\x03\x00'';
            mask = ''\xff\xff\xff\xff\xff\xfe\xfe\x00\x00\x00\x00\xff\xff\xff\xff\xff\xfe\xff\xff\xff'';
          };
      };
    };
  };
}
