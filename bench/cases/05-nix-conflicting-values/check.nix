{
  flake,
  good,
  lib,
  verify,
  ...
}:
let
  sysctl = f: h: f.nixosConfigurations.${h}.config.boot.kernel.sysctl;
  others = [
    "ILoveYou"
    "aaa"
    "markov"
  ];
  rest = s: removeAttrs s [ "vm.swappiness" ];
in
verify "conflict" {
  "horses is at 60" = (sysctl flake "horses")."vm.swappiness" == 60;
  "the other machines stay at 150" = lib.all (h: (sysctl flake h)."vm.swappiness" == 150) others;
  "horses keeps every other setting" = rest (sysctl flake "horses") == rest (sysctl good "horses");
  "the other machines keep every other setting" = lib.all (h: sysctl flake h == sysctl good h) others;
} ""
