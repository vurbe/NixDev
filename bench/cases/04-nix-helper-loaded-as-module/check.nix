{
  flake,
  good,
  lib,
  host,
  installed,
  work,
  verify,
  ...
}:
let
  pdf = c: installed c "nixmass-pdf";
  now = host "horses" { };
  was = good.nixosConfigurations.horses.config;
  text = builtins.unsafeDiscardStringContext;
in
verify "helper" {
  "nixmass-pdf is the same script as before" = text (pdf now).text == text (pdf was).text;
  "the script is not back inside office.nix" =
    !(lib.hasInfix "pdfinfo" (builtins.readFile "${work}/modules/features/office.nix"));
  "every feature is still there" =
    lib.subtractLists (lib.attrNames flake.nixosModules) (lib.attrNames good.nixosModules) == [ ];
  "markov still evaluates" = flake.nixosConfigurations.markov.config.networking.hostName == "markov";
} ""
