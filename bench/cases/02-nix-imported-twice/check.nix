{
  flake,
  good,
  lib,
  pkgs,
  verify,
  ...
}:
let
  names = c: map lib.getName c.environment.systemPackages;
  now = flake.nixosConfigurations;
  was = good.nixosConfigurations;
  # dev and terminal, each without the other.
  alone =
    feature:
    (import "${pkgs.path}/nixos/lib/eval-config.nix" {
      system = null;
      modules = [
        feature
        { nixpkgs.hostPlatform = "x86_64-linux"; }
        { nixpkgs.config.allowUnfree = true; }
      ];
    }).options.nixmass.vscodium.extensions.isDefined;
in
verify "twice" {
  "horses has the same extensions as before" =
    map lib.getName now.horses.config.nixmass.vscodium.extensions
    == map lib.getName was.horses.config.nixmass.vscodium.extensions;
  "horses has one VSCodium" =
    lib.count (n: lib.hasInfix "codium" n) (names now.horses.config)
    == lib.count (n: lib.hasInfix "codium" n) (names was.horses.config);
  "markov still has VSCodium" =
    lib.count (n: lib.hasInfix "codium" n) (names now.markov.config)
    == lib.count (n: lib.hasInfix "codium" n) (names was.markov.config);
  "dev brings VSCodium in by itself" = alone flake.nixosModules.dev;
  "terminal brings VSCodium in by itself" = alone flake.nixosModules.terminal;
} ""
