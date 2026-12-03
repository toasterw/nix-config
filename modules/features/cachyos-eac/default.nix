{...}: let
  lock = builtins.fromJSON (builtins.readFile ../../../cachyos.lock);
in {
  flake.nixosModules.cachyos-eac = {
    config,
    lib,
    pkgs,
    extendModules,
    ...
  }: let
    kernelParts = lib.splitString "-" lock.linux-cachyos-eac.version;
    verParts = lib.splitString "." (lib.head kernelParts);
    baseKernelVersion = lib.concatStringsSep "." (
      verParts ++ lib.optional (lib.length verParts == 2) "0"
    );
    modDirVersion = "${baseKernelVersion}-${lib.elemAt kernelParts 1}-cachyos-eac";
    sanitize = lib.replaceStrings [":"] ["_"];

    # Keep exact fetchurl `name` format so cached tarballs in /nix/store are reused.
    fetchCachyPkg = name: let
      pkg = lock.${name};
    in
      pkgs.fetchurl {
        name = "${name}-${sanitize pkg.version}.pkg.tar.zst";
        inherit (pkg) url sha256;
      };

    efiLoader = ''\EFI\cachyos-eac\systemd-bootx64.efi'';
    bootTools = with pkgs; [coreutils efibootmgr gnugrep gnused systemd util-linux];
    findBootNum = ''
      partuuid=$(lsblk -no PARTUUID "$(findmnt -no SOURCE "$esp")")
      bootnum=$(
        efibootmgr \
          | grep -iF "$partuuid" \
          | grep -iF '${efiLoader}' \
          | sed -n 's/^Boot\([0-9A-F]\{4\}\)\*\? CachyOS EAC\t.*/\1/p' \
          | head -n1 || true
      )
    '';

    signingKey = pkgs.runCommand "cachyos-eac-signing-key" {nativeBuildInputs = [pkgs.zstd];} ''
      mkdir -p "$out"
      tar --zstd -xf ${fetchCachyPkg "cachyos-eac-signing-key"} \
        -C "$out" --strip-components=1 usr/share/cachyos-eac
    '';

    eacStatus =
      pkgs.runCommand "eac-status" {
        nativeBuildInputs = [pkgs.zstd pkgs.makeWrapper];
      } ''
        mkdir -p "$out"
        tar --zstd -xf ${fetchCachyPkg "cachyos-settings"} \
          -C "$out" --strip-components=1 usr/bin/eac-status
        patchShebangs "$out/bin/eac-status"
        substituteInPlace "$out/bin/eac-status" \
          --replace-fail '/boot/vmlinuz-linux-cachyos-eac \' \
            '"$esp/EFI/cachyos-eac/vmlinuz-linux-cachyos-eac" \'
        wrapProgram "$out/bin/eac-status" \
          --set-default EAC_CA "${signingKey}/share/cachyos-eac/cachyos-eac-ca.crt" \
          --prefix PATH : ${lib.makeBinPath (with pkgs; [
          coreutils
          gawk
          glibc.bin
          gnugrep
          gnused
          gzip
          openssl
          sbctl
          sbsigntool
          systemd
          tpm2-tools
        ])}
      '';

    eacBoot = pkgs.writeShellApplication {
      name = "eac-boot";
      runtimeInputs = bootTools;
      text = ''
        [ "$(id -u)" -eq 0 ] || { echo "Error: eac-boot must be run as root." >&2; exit 1; }

        esp=$(bootctl --print-esp-path)
        [ -f "$esp/loader/entries/cachyos-eac.conf" ] || {
          echo "Error: $esp/loader/entries/cachyos-eac.conf not found. Run nixos-rebuild switch first." >&2
          exit 1
        }

        ${findBootNum}
        [ -n "$bootnum" ] || {
          echo "Error: UEFI boot entry 'CachyOS EAC' not found. Run nixos-rebuild switch first." >&2
          exit 1
        }

        efibootmgr --quiet --bootnext "$bootnum"
        bootctl set-oneshot cachyos-eac.conf
        if ! systemctl reboot; then
          efibootmgr --quiet --delete-bootnext || true
          bootctl set-oneshot "" || true
          exit 1
        fi
      '';
    };
  in {
    options.cachyosEac.inProfile = lib.mkOption {
      type = lib.types.bool;
      default = false;
      internal = true;
    };

    config = lib.mkMerge [
      {
        environment.systemPackages = [
          signingKey
          eacStatus
          eacBoot
        ];
      }

      # EAC boot target evaluation.
      (lib.mkIf config.cachyosEac.inProfile (let
        kernel = (lib.makeOverridable (
          {
            randstructSeed ? "",
            kernelPatches ? [],
            features ? {},
          }:
            pkgs.runCommand "linux-cachyos-eac-${baseKernelVersion}" {
              version = baseKernelVersion;
              nativeBuildInputs = [pkgs.zstd pkgs.kmod];
              passthru = {
                inherit modDirVersion;
                inherit kernelPatches;
                inherit (pkgs.linuxPackages_latest.kernel) buildDTBs target config configfile;
                kernelAtLeast = lib.versionAtLeast baseKernelVersion;
                kernelOlder = lib.versionOlder baseKernelVersion;
                features = pkgs.linuxPackages_latest.kernel.features // features;
              };
            } ''
              mkdir -p "$out"
              tar --zstd -xf ${fetchCachyPkg "linux-cachyos-eac"} \
                -C "$out" --strip-components=1 "usr/lib/modules/${modDirVersion}"
              mv "$out/lib/modules/${modDirVersion}/vmlinuz" "$out/bzImage"
              : > "$out/lib/modules/${modDirVersion}/modules.cer"
              depmod -b "$out" "${modDirVersion}"
            ''
        )) {};

        nvidiaOpen = pkgs.runCommand "linux-cachyos-eac-nvidia-open" {nativeBuildInputs = [pkgs.zstd];} ''
          mkdir -p "$out"
          tar --zstd -xf ${fetchCachyPkg "linux-cachyos-eac-nvidia-open"} \
            -C "$out" --strip-components=1 "usr/lib/modules/${modDirVersion}/extramodules"
          for ko in "$out/lib/modules/${modDirVersion}/extramodules"/*.ko.zst; do
            : > "''${ko%.zst}.cer"
          done
        '';

        baseNvidia = pkgs.linuxPackages_latest.nvidiaPackages.latest;
        cachyosNvidia =
          (
            if baseNvidia.version == lock.nvidia.version
            then baseNvidia
            else
              pkgs.linuxPackages_latest.nvidiaPackages.mkDriver {
                inherit (lock.nvidia) version url;
                sha256_64bit = lock.nvidia.sha256;
                openSha256 = lib.fakeHash;
                useSettings = false;
                usePersistenced = false;
              }
          )
          // {
            open = nvidiaOpen;
            inherit (baseNvidia) settings persistenced;
          };

        kernelPackages = lib.makeExtensible (_: {
          inherit kernel;
          inherit (kernel) kernelAtLeast kernelOlder;
          inherit (pkgs) stdenv;
          inherit (pkgs.linuxPackages_latest) cpupower;
          zenpower = pkgs.emptyDirectory;
          it87 = pkgs.emptyDirectory;
          nvidiaPackages = {
            stable = cachyosNvidia;
            latest = cachyosNvidia;
          };
        });
      in {
        boot = {
          kernelPackages = lib.mkForce kernelPackages;
          kernelModules = {
            zenpower = lib.mkForce false;
            it87 = lib.mkForce false;
          };
          blacklistedKernelModules.k10temp = lib.mkForce false;
          lanzaboote.enable = lib.mkForce false;
          loader.grub.enable = false;
          kernelParams = [
            "lockdown=integrity"
            "iommu.passthrough=0"
            "intel_iommu=on"
            "module.sig_enforce=1"
            "sysctl.kernel.kexec_load_disabled=1"
          ];
        };

        security = {
          protectKernelImage = true;
          polkit.enablePkexecWrapper = true;
          lsm = lib.mkForce [
            "landlock"
            "lockdown"
            "yama"
            "integrity"
            "bpf"
          ];
        };

        systemd.tmpfiles.rules = [
          "d /usr/lib/systemd/system 0755 root root -"
          "d /usr/local/bin 0755 root root -"
        ];
      }))

      # Primary host: run Lanzaboote first, then install CachyOS-signed EAC boot files.
      (lib.mkIf (!config.cachyosEac.inProfile) (let
        eacCfg = (extendModules {modules = [{cachyosEac.inProfile = true;}];}).config;
        eacToplevel = eacCfg.system.build.toplevel;

        eacSdBoot = pkgs.runCommand "systemd-bootx64.efi" {nativeBuildInputs = [pkgs.zstd];} ''
          tar --zstd -xOf ${fetchCachyPkg "systemd-boot-cachyos-signed"} \
            usr/lib/systemd/boot/efi/systemd-bootx64.efi.signed > "$out"
        '';

        eacOptions = lib.concatStringsSep " " (
          ["init=${eacToplevel}/init"]
          ++ lib.remove "acpi_enforce_resources=lax" eacCfg.boot.kernelParams
        );

        entryConf = pkgs.writeText "cachyos-eac.conf" ''
          title    NixOS (CachyOS EAC)
          version  ${modDirVersion}
          sort-key zzz-cachyos-eac
          linux    /EFI/cachyos-eac/vmlinuz-linux-cachyos-eac
          initrd   /EFI/cachyos-eac/initrd
          options  ${eacOptions}
        '';
      in {
        system.extraDependencies = [eacToplevel];

        system.build.installBootLoader = lib.mkForce (lib.getExe (pkgs.writeShellApplication {
          name = "install-bootloader";
          runtimeInputs = bootTools;
          text = ''
            ${config.boot.loader.external.installHook} "$@"

            esp="${config.boot.loader.efi.efiSysMountPoint}"
            install -Dm644 "${eacSdBoot}" "$esp/EFI/cachyos-eac/systemd-bootx64.efi"
            install -Dm644 "${eacToplevel}/kernel" "$esp/EFI/cachyos-eac/vmlinuz-linux-cachyos-eac"
            install -Dm644 "${eacToplevel}/initrd" "$esp/EFI/cachyos-eac/initrd"
            install -Dm644 "${entryConf}" "$esp/loader/entries/cachyos-eac.conf"

            ${lib.optionalString config.boot.loader.efi.canTouchEfiVariables ''
              if [ -d /sys/firmware/efi/efivars ]; then
                ${findBootNum}
                if [ -z "$bootnum" ]; then
                  dev=$(findmnt -no SOURCE "$esp")
                  efibootmgr --quiet --create-only \
                    --disk "/dev/$(lsblk -no PKNAME "$dev")" \
                    --part "$(lsblk -no PARTN "$dev")" \
                    --label "CachyOS EAC" \
                    --loader '${efiLoader}'
                fi
              fi
            ''}
          '';
        }));
      }))
    ];
  };
}
