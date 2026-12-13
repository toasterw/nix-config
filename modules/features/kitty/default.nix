{
  inputs,
  moduleWithSystem,
  ...
}: {
  flake.nixosModules.kitty = moduleWithSystem ({self', ...}: {
    environment.systemPackages = [
      self'.packages.kitty
    ];
  });
  perSystem = {pkgs, ...}: {
    packages.kitty = inputs.wrappers.wrappers.kitty.wrap {
      inherit pkgs;
      font.name = "JetBrainsMono Nerd Font";
      font.size = 12;
      themeFile = "rose-pine";
      settings.update_check_interval = 0;
    };
  };
}
