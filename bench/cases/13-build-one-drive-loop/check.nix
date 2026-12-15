{
  host,
  installed,
  lib,
  pkgs,
  verify,
  ...
}:
let
  tool = c: installed c "nixmass-tpm-enroll";
  one = tool (host "ILoveYou" { });
  aaa = tool (host "aaa" { });
  two = tool (host "aaa" { boot.initrd.luks.devices.second.device = "/dev/disk/by-label/SECOND"; });
  # Run the tool with root, the shadow file and systemd-cryptenroll faked.
  devices = c: lib.mapAttrsToList (_: d: d.device) c.boot.initrd.luks.devices;
in
verify "loop" { } ''
  mkdir bin
  printf '#!${pkgs.runtimeShell}\necho "$@" >> log\n' > bin/systemd-cryptenroll
  printf '#!${pkgs.runtimeShell}\necho 0\n' > bin/id
  chmod +x bin/*
  : > shadow
  run() {
    rm -f log
    sed -e "s#/etc/shadow#$PWD/shadow#" -e "s#^export PATH=\"#&$PWD/bin:#" "$1" > tool
    ${pkgs.runtimeShell} tool > /dev/null
  }
  run ${one}/bin/nixmass-tpm-enroll
  expect "ILoveYou's drive is enrolled" grep -q -- "--tpm2-pcrs=7.*${
    lib.head (devices (host "ILoveYou" { }))
  }" log
  run ${aaa}/bin/nixmass-tpm-enroll
  expect "aaa's drive is enrolled" [ "$(wc -l < log)" = 1 ]
  run ${two}/bin/nixmass-tpm-enroll
  expect "both drives are enrolled when there are two" [ "$(wc -l < log)" = 2 ]
  expect "the second one by name" grep -q /dev/disk/by-label/SECOND log
''
