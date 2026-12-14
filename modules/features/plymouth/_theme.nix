{
  runCommand,
  themeName ? "nixos",
}:
runCommand "plymouth-theme-${themeName}" {} ''
  themeDir="$out/share/plymouth/themes/${themeName}"
  mkdir -p "$themeDir"
  cp -r ${./nixos}/* "$themeDir/"
  chmod u+w "$themeDir/${themeName}.plymouth"
  substituteInPlace "$themeDir/${themeName}.plymouth" \
    --replace-fail "@imageDir@" "$themeDir"
''
