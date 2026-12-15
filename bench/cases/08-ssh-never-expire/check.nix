{
  host,
  installed,
  lib,
  verify,
  ...
}:
let
  tool = days: installed (host "horses" { nixmass.ssh.trustDays = lib.mkForce days; }) "nixmass-ssh";
in
verify "expiry" { } ''
  mkdir state
  sed "s#/var/lib/nixmass-ssh#$PWD/state#g" ${tool 0}/bin/nixmass-ssh > never
  sed "s#/var/lib/nixmass-ssh#$PWD/state#g" ${tool 30}/bin/nixmass-ssh > month
  chmod +x never month
  key() { printf "$1%.0s" $(seq 68); }
  now=$(date +%s)
  fresh=$(key A) old=$(key B) gone=$(key C) unknown=$(key D)
  printf '%s\n' "$((now - 60)) ok markov $fresh -" "$((now - 86400 * 200)) ok aaa $old -" "$((now - 60)) revoked x $gone -" > state/table
  may() { [ -n "$(./"$1" _keys plswork ssh-ed25519 "$2")" ]; }
  expect "0: a machine just heard from gets in" may never "$fresh"
  expect "0: one away for 200 days gets in" may never "$old"
  refuse "0: a revoked key is refused" may never "$gone"
  refuse "0: an unknown key is refused" may never "$unknown"
  expect "30: a machine just heard from gets in" may month "$fresh"
  refuse "30: one away for 200 days is refused" may month "$old"
  refuse "30: a revoked key is refused" may month "$gone"
''
