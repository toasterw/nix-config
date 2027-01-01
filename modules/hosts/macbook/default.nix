{
  config,
  inputs,
  ...
}: {
  flake.darwinConfigurations.macbook = inputs.nix-darwin.lib.darwinSystem {
    modules =
      [
        config.flake.modules.darwin."hosts/macbook"
        config.flake.modules.darwin."users/macbook"
      ]
      ++ (with config.flake.modules.darwin; [
        desktop
        dev
        gaming
      ]);
  };
}
