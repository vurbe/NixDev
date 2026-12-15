{
  flake,
  good,
  lib,
  verify,
  ...
}:
let
  now = flake.nixosConfigurations;
  was = good.nixosConfigurations;
  etc = h: now.${h}.config.environment.etc."nixmass/theme".text;
in
verify "shadow" {
  "horses' file names horses" = lib.hasInfix "host=horses" (etc "horses");
  "markov's file names markov" = lib.hasInfix "host=markov" (etc "markov");
  "the file has the palette's accent" =
    builtins.match ".*accent=#[0-9a-fA-F]{6}.*" (lib.replaceStrings [ "\n" ] [ " " ] (etc "horses"))
    != null;
  "the console keeps its colours" =
    now.horses.config.console.colors == was.horses.config.console.colors;
  "the fonts are unchanged" =
    now.horses.config.fonts.fontconfig.defaultFonts == was.horses.config.fonts.fontconfig.defaultFonts;
} ""
