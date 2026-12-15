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

  odd = {
    rubyish =
      fake {
        pname = "rubyish";
        version = "3.4.1";
      }
      // {
        version = {
          major = "3";
          __toString = _: "3.4.1";
        };
      };
    blank = fake { name = "blank"; } // {
      version = "";
    };
    nameless = removeAttrs (fake { name = "nameless"; }) [ "version" ];
  };
  usual = {
    plain = fake {
      pname = "plain";
      version = "2.1";
    };
    qtbase = fake {
      pname = "qtbase";
      version = "6.11.2";
    };
    openssl = fake {
      pname = "openssl";
      version = "3.6.0";
    };
    left-out = fake {
      pname = "left-out";
      version = "3.2";
    };
  };
  now = byName (recipes work (usual // odd));
  was = byName (recipes reference (usual // odd));
in
verify "version" {
  "a version with __toString, an empty one and none at all are accepted" = lib.all (n: now ? ${n}) [
    "rubyish"
    "blank"
    "nameless"
  ];
  "name-major exclusions still work" = !(now ? left-out);
  "existing recipes are exactly the same" = lib.all (n: now.${n}.drvPath == was.${n}.drvPath) [
    "plain"
    "qtbase"
    "openssl"
  ];
} ""
