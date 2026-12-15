{
  pkgs,
  lib,
  work,
  reference,
  verify,
  ...
}:
let
  fake =
    attrs:
    pkgs.stdenv.mkDerivation (
      {
        dontUnpack = true;
        installPhase = "touch $out";
      }
      // attrs
    );
  recipes =
    src: set:
    import "${src}/modules/features/_recompile/recipes.nix" {
      pkgs = pkgs // set;
      inherit lib;
      config = { };
      toolName = "nixmass-recompile";
      cfg = {
        arch = "arrowlake-s";
        everything = false;
        exclude = [ "left-out-3" ];
        packages = lib.attrNames set;
      };
    };
  byName = entries: lib.listToAttrs (map (e: lib.nameValuePair e.pname e.tuned) entries);

  set = {
    plain = fake {
      pname = "plain";
      version = "2.1";
    };
    rusty = fake {
      pname = "rusty";
      version = "1";
      env.NIX_RUSTFLAGS = "--cfg own";
    };
    flagged = fake {
      pname = "flagged";
      version = "1";
      env.NIX_CFLAGS_COMPILE = "-DOWN=1 -Wno-error";
    };
    oldstyle = fake {
      pname = "oldstyle";
      version = "1";
      NIX_CFLAGS_COMPILE = "-DOWN=2";
    };
    qtbase = fake {
      pname = "qtbase";
      version = "6.11.2";
      env.NIX_CFLAGS_COMPILE = "-DOWN=3";
    };
  };
  now = byName (recipes work set);
  was = byName (recipes reference set);
  flags =
    p:
    lib.filter (x: x != "") (
      lib.splitString " " (toString (p.env.NIX_CFLAGS_COMPILE or p.NIX_CFLAGS_COMPILE))
    );
in
verify "flags" {
  "a package keeps its own flags" = lib.all (f: lib.elem f (flags now.flagged)) [
    "-DOWN=1"
    "-Wno-error"
  ];
  "and is still tuned" = lib.elem "-march=arrowlake-s" (flags now.flagged);
  "ours comes last" = lib.last (flags now.flagged) == "-march=arrowlake-s";
  "recipes that were right are exactly the same" = lib.all (n: now.${n}.drvPath == was.${n}.drvPath) [
    "plain"
    "rusty"
    "oldstyle"
    "qtbase"
  ];
} ""
