{
  lib,
  stdenv,
  fetchurl,
  fetchFromGitHub,
  autoPatchelfHook,
  brotli,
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
  version = "2.0.2";

  sources = {
    x86_64-linux = {
      arch = "x64";
      patchAbi = "x86_64";
      hash = "sha256-VonmR5vcy1RwMDSbNHXfmLN7mHTtdRttkn6mg4iP8IQ=";
    };
    aarch64-linux = {
      arch = "arm64";
      patchAbi = "arm64-v8a";
      hash = "sha256-htCvM/ne+qri4wRQte3HUY4mwcdPP+3yjQUf9ZhGxAM=";
    };
  };

  platform =
    sources.${stdenv.hostPlatform.system}
    or (throw "Unsupported platform: ${stdenv.hostPlatform.system}");

  src = fetchurl {
    url = "https://development.dl2.discordapp.net/distro/phoenix/development/linux/${platform.arch}/${version}/full.distro";
    inherit (platform) hash;
  };

  patcherSrc = fetchFromGitHub {
    owner = "Vendicated";
    repo = "DiscordPhoenixPatcher";
    rev = "f4ba800b0ab81b22495ac8a162972565d339a7c2";
    hash = "sha256-C4k5vCzTfIp5/Vk+DkPy85+BIIQwiyLe3hg8fjdIZ10=";
  };

  updateScript = writeShellScript "update-discord-phoenix" ''
    set -euo pipefail
    target="''${1:-modules/features/discord/_discord-phoenix.nix}"

    fetch_arch() {
      local arch="$1"
      ${curl}/bin/curl -fsSL "https://updates.discord.com/distributions/phoenix/manifests/latest?platform=linux&arch=$arch&channel=development"
    }

    manifest_x64=$(fetch_arch x64)
    manifest_arm64=$(fetch_arch arm64)

    version=$(printf '%s' "$manifest_x64" | ${jq}/bin/jq -r '.full.host_version | map(tostring) | join(".")')
    sri_x64=$(${nix}/bin/nix hash convert --hash-algo sha256 --to sri "$(printf '%s' "$manifest_x64" | ${jq}/bin/jq -r '.full.package_sha256')")
    sri_arm64=$(${nix}/bin/nix hash convert --hash-algo sha256 --to sri "$(printf '%s' "$manifest_arm64" | ${jq}/bin/jq -r '.full.package_sha256')")

    ${gnused}/bin/sed -i \
      -e "s|version = \"[^\"]*\";|version = \"$version\";|" \
      -e "/x86_64-linux = {/,/};/ s|hash = \"[^\"]*\";|hash = \"$sri_x64\";|" \
      -e "/aarch64-linux = {/,/};/ s|hash = \"[^\"]*\";|hash = \"$sri_arm64\";|" \
      "$target"
    echo "Updated $target to version $version (x64: $sri_x64, arm64: $sri_arm64)"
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
      makeShellWrapper
      nodejs_24
      wrapGAppsHook3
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

      chmod +x "$out/opt/discord-phoenix/bin/DiscordDevelopment"

      ${nodejs_24}/bin/node --input-type=module -e '
        import { readFile, writeFile } from "node:fs/promises";
        import { pathToFileURL } from "node:url";
        const { patchPhoenixHost } = await import(pathToFileURL(process.argv[1]).href);
        const target = process.argv[2];
        const bytes = new Uint8Array(await readFile(target));
        const res = patchPhoenixHost(bytes, "${platform.patchAbi}");
        console.log("Patched Phoenix host at offset " + res.offset + " (" + res.length + " bytes)");
        await writeFile(target, bytes);
      ' "${patcherSrc}/src/lib/apk/native.ts" "$out/opt/discord-phoenix/bin/DiscordDevelopment"

      ln -s "$out/opt/discord-phoenix/share" "$out/share"

      runHook postInstall
    '';

    preFixup = ''
      addAutoPatchelfSearchPath "$out/opt/discord-phoenix/lib/discord-phoenix/modules/discord_cef-0/discord_cef"
    '';

    postFixup = ''
      makeShellWrapper "$out/opt/discord-phoenix/bin/DiscordDevelopment" "$out/bin/discord-phoenix" \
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
