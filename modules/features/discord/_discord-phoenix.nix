{
  lib,
  stdenv,
  fetchurl,
  fetchFromGitHub,
  autoPatchelfHook,
  brotli,
  copyDesktopItems,
  makeDesktopItem,
  makeShellWrapper,
  nodejs_24,
  wrapGAppsHook3,
  addDriverRunpath,
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  atk,
  cairo,
  cups,
  dbus,
  expat,
  fontconfig,
  freetype,
  gdk-pixbuf,
  glib,
  gst_all_1,
  gtk3,
  libappindicator,
  libdbusmenu,
  libdrm,
  libgbm,
  libglvnd,
  libnotify,
  libpulseaudio,
  libuuid,
  libva,
  libx11,
  libxcb,
  libxcomposite,
  libxcursor,
  libxdamage,
  libxext,
  libxfixes,
  libxi,
  libxkbcommon,
  libxrandr,
  libxrender,
  libxscrnsaver,
  libxshmfence,
  libxtst,
  nspr,
  nss,
  pango,
  pipewire,
  systemdLibs,
  vulkan-loader,
  wayland,
  writeShellScript,
  curl,
  jq,
  nix,
  gnused,
}: let
  pname = "discord-phoenix";

  sources = {
    x86_64-linux = {
      arch = "x64";
      patchAbi = "x86_64";
      version = "2.0.101081";
      hash = "sha256-K+P726PTtGfe2AYHEwbVYcjPT+GEY6wFbSVZkd6wTLY=";
    };
    aarch64-linux = {
      arch = "arm64";
      patchAbi = "arm64-v8a";
      version = "2.0.2";
      hash = "sha256-htCvM/ne+qri4wRQte3HUY4mwcdPP+3yjQUf9ZhGxAM=";
    };
  };

  platform =
    sources.${stdenv.hostPlatform.system}
    or (throw "Unsupported platform: ${stdenv.hostPlatform.system}");

  inherit (platform) version;

  src = fetchurl {
    url = "https://development.dl2.discordapp.net/distro/phoenix/development/linux/${platform.arch}/${version}/full.distro";
    inherit (platform) hash;
  };

  patcherSrc = fetchFromGitHub {
    owner = "Vendicated";
    repo = "DiscordPhoenixPatcher";
    rev = "839a0ad57e7e70b14f6f64bd3693b9b46e478e03";
    hash = "sha256-usV5dQ+7CKx8XOsy/3BLofog3NO3ZAX6UsiBYj0540M=";
  };

  findHostBin = ''
    if [ -f "$out/opt/discord-phoenix/bin/discord-phoenix" ]; then
      hostBin="$out/opt/discord-phoenix/bin/discord-phoenix"
    elif [ -f "$out/opt/discord-phoenix/bin/DiscordDevelopment" ]; then
      hostBin="$out/opt/discord-phoenix/bin/DiscordDevelopment"
    else
      echo "Expected bin/discord-phoenix or bin/DiscordDevelopment in full.distro" >&2
      exit 1
    fi
  '';

  updateScript = writeShellScript "update-discord-phoenix" ''
    set -euo pipefail
    target="''${1:-modules/features/discord/_discord-phoenix.nix}"

    fetch_arch() {
      local arch="$1"
      ${curl}/bin/curl -fsSL "https://updates.discord.com/distributions/phoenix/manifests/latest?platform=linux&arch=$arch&channel=development"
    }

    manifest_x64=$(fetch_arch x64)
    manifest_arm64=$(fetch_arch arm64)

    version_x64=$(printf '%s' "$manifest_x64" | ${jq}/bin/jq -r '.full.host_version | map(tostring) | join(".")')
    version_arm64=$(printf '%s' "$manifest_arm64" | ${jq}/bin/jq -r '.full.host_version | map(tostring) | join(".")')
    sri_x64=$(${nix}/bin/nix hash convert --hash-algo sha256 --to sri "$(printf '%s' "$manifest_x64" | ${jq}/bin/jq -r '.full.package_sha256')")
    sri_arm64=$(${nix}/bin/nix hash convert --hash-algo sha256 --to sri "$(printf '%s' "$manifest_arm64" | ${jq}/bin/jq -r '.full.package_sha256')")

    patcher_rev=$(${curl}/bin/curl -fsSL "https://api.github.com/repos/Vendicated/DiscordPhoenixPatcher/commits/main" | ${jq}/bin/jq -r '.sha')
    current_patcher_rev=$(${gnused}/bin/sed -n '/patcherSrc = fetchFromGitHub {/,/};/ s/.*rev = "\([^"]*\)";/\1/p' "$target")
    if [ "$patcher_rev" != "$current_patcher_rev" ]; then
      patcher_hash=$(${nix}/bin/nix store prefetch-file --unpack --json "https://github.com/Vendicated/DiscordPhoenixPatcher/archive/$patcher_rev.tar.gz" | ${jq}/bin/jq -r '.hash')
      ${gnused}/bin/sed -i \
        -e "/patcherSrc = fetchFromGitHub {/,/};/ s|rev = \"[^\"]*\";|rev = \"$patcher_rev\";|" \
        -e "/patcherSrc = fetchFromGitHub {/,/};/ s|hash = \"[^\"]*\";|hash = \"$patcher_hash\";|" \
        "$target"
      patcher_status="$patcher_rev $patcher_hash"
    else
      patcher_status="$patcher_rev (unchanged)"
    fi

    ${gnused}/bin/sed -i \
      -e "/x86_64-linux = {/,/};/ s|version = \"[^\"]*\";|version = \"$version_x64\";|" \
      -e "/x86_64-linux = {/,/};/ s|hash = \"[^\"]*\";|hash = \"$sri_x64\";|" \
      -e "/aarch64-linux = {/,/};/ s|version = \"[^\"]*\";|version = \"$version_arm64\";|" \
      -e "/aarch64-linux = {/,/};/ s|hash = \"[^\"]*\";|hash = \"$sri_arm64\";|" \
      "$target"
    echo "Updated $target (x64: $version_x64 $sri_x64, arm64: $version_arm64 $sri_arm64, patcher: $patcher_status)"
  '';
in
  stdenv.mkDerivation {
    inherit pname version src;

    dontUnpack = true;
    dontStrip = true;
    dontWrapGApps = true;

    nativeBuildInputs = [
      autoPatchelfHook
      brotli
      copyDesktopItems
      makeShellWrapper
      nodejs_24
      wrapGAppsHook3
    ];

    desktopItems = [
      (makeDesktopItem {
        name = "discord-phoenix";
        desktopName = "Discord Phoenix";
        genericName = "Internet Messenger";
        comment = "All-in-one voice and text chat for gamers that's free, secure, and works on both your desktop and phone.";
        exec = "discord-phoenix %u";
        icon = "discord";
        startupWMClass = "com.discord.libdiscord";
        categories = [
          "Network"
          "InstantMessaging"
        ];
        startupNotify = true;
      })
    ];

    buildInputs = [
      alsa-lib
      at-spi2-atk
      at-spi2-core
      atk
      cairo
      cups
      dbus
      expat
      fontconfig
      freetype
      gdk-pixbuf
      glib
      gst_all_1.gstreamer
      gst_all_1.gst-plugins-base
      gst_all_1.gst-plugins-good
      gst_all_1.gst-plugins-bad
      gst_all_1.gst-plugins-ugly
      gst_all_1.gst-libav
      gtk3
      libappindicator
      libdbusmenu
      libdrm
      libgbm
      libglvnd
      libnotify
      libpulseaudio
      libuuid
      libva
      libx11
      libxcb
      libxcomposite
      libxcursor
      libxdamage
      libxext
      libxfixes
      libxi
      libxkbcommon
      libxrandr
      libxrender
      libxscrnsaver
      libxshmfence
      libxtst
      nspr
      nss
      pango
      pipewire
      (lib.getLib stdenv.cc.cc)
      systemdLibs
      vulkan-loader
      wayland
    ];

    runtimeDependencies = map lib.getLib [
      fontconfig
      gst_all_1.gstreamer
      gst_all_1.gst-plugins-base
      gst_all_1.gst-plugins-bad
      libdrm
      libgbm
      libglvnd
      libpulseaudio
      libva
      libx11
      libxcb
      libxkbcommon
      pipewire
      systemdLibs
      vulkan-loader
      wayland
    ];

    appendRunpaths = [
      "${addDriverRunpath.driverLink}/lib"
    ];

    installPhase = ''
      runHook preInstall

      mkdir -p "$out/opt/discord-phoenix" "$out/bin"
      ${brotli}/bin/brotli -d < "$src" | tar xf - --strip-components=1 -C "$out/opt/discord-phoenix"

      ${findHostBin}

      chmod +x "$hostBin"

      ${nodejs_24}/bin/node --input-type=module -e '
        import { readFile, writeFile } from "node:fs/promises";
        import { pathToFileURL } from "node:url";
        const { patchPhoenixHost } = await import(pathToFileURL(process.argv[1]).href);
        const target = process.argv[2];
        const bytes = new Uint8Array(await readFile(target));
        const res = patchPhoenixHost(bytes, "${platform.patchAbi}");
        console.log("Patched Phoenix host at offset " + res.offset + " (" + res.length + " bytes)");
        await writeFile(target, bytes);
      ' "${patcherSrc}/src/native/host.ts" "$hostBin"

      mkdir -p "$out/share"
      if [ -d "$out/opt/discord-phoenix/share/doc" ]; then
        ln -s "$out/opt/discord-phoenix/share/doc" "$out/share/doc"
      fi
      if [ -d "$out/opt/discord-phoenix/share/icons" ]; then
        ln -s "$out/opt/discord-phoenix/share/icons" "$out/share/icons"
      fi

      runHook postInstall
    '';

    preFixup = ''
      addAutoPatchelfSearchPath "$out/opt/discord-phoenix/lib/discord-phoenix/modules/discord_cef-0/discord_cef"
    '';

    postFixup = ''
      ${findHostBin}

      if [ -d "$out/share/icons" ]; then
        chmod u+w "$out/share/applications/discord-phoenix.desktop"
        substituteInPlace "$out/share/applications/discord-phoenix.desktop" \
          --replace-fail "Icon=discord" "Icon=com.discord.libdiscord"
      fi

      makeShellWrapper "$hostBin" "$out/bin/discord-phoenix" \
        "''${gappsWrapperArgs[@]}" \
        --prefix LD_LIBRARY_PATH : "${addDriverRunpath.driverLink}/lib" \
        --suffix VK_ADD_DRIVER_FILES : "${addDriverRunpath.driverLink}/share/vulkan/icd.d"
    '';

    passthru = {
      inherit updateScript;
    };

    meta = {
      description = "Discord Phoenix desktop client patched with DiscordPhoenixPatcher";
      homepage = "https://github.com/Vendicated/DiscordPhoenixPatcher";
      mainProgram = "discord-phoenix";
      platforms = builtins.attrNames sources;
    };
  }
