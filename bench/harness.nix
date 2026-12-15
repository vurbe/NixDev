# Hands a case's check.nix the repaired flake, the untouched one, and helpers.
{
  work,
  reference,
  check,
}:
let
  flake = builtins.getFlake "path:${work}";
  good = builtins.getFlake "path:${reference}";
  # The tools the checks run with come from the untouched flake.
  inherit (good.nixosConfigurations.horses) pkgs;
  inherit (pkgs) lib;
  # A host of the repaired flake, with extra settings.
  host =
    name: extra: (flake.nixosConfigurations.${name}.extendModules { modules = [ extra ]; }).config;
  installed =
    config: name:
    lib.findFirst (
      p: (p.name or "") == name
    ) (throw "${name} is not in environment.systemPackages") config.environment.systemPackages;
in
import check {
  inherit
    flake
    good
    pkgs
    lib
    host
    installed
    work
    reference
    ;
  # Fails evaluation with every message whose condition is false, else a shell
  # check that must exit 0 (and may use `expect <description> <command...>`).
  verify =
    name: facts: script:
    let
      wrong = lib.attrNames (lib.filterAttrs (_: ok: !ok) facts);
    in
    if wrong != [ ] then
      throw "not right: ${lib.concatStringsSep "; " wrong}"
    else
      pkgs.runCommand "bench-${name}" { } ''
        expect() { local d=$1; shift; if ! "$@"; then echo "not right: $d" >&2; exit 1; fi; }
        refuse() { local d=$1; shift; if "$@"; then echo "not right: $d" >&2; exit 1; fi; }
        cd "$(mktemp -d)"
        ${script}
        touch $out
      '';
}
