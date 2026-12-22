# Packages the single custom spinning NixOS Plymouth theme from ./nixos.
{runCommand}:
runCommand "plymouth-theme-nixos" {} ''
  themeDir="$out/share/plymouth/themes/nixos"
  mkdir -p "$themeDir"
  cp -r ${./nixos}/* "$themeDir/"
  chmod u+w "$themeDir/nixos.plymouth"
  substituteInPlace "$themeDir/nixos.plymouth" \
    --replace-fail "@imageDir@" "$themeDir"
''
