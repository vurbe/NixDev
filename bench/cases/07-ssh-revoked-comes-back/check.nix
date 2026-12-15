{
  host,
  installed,
  verify,
  ...
}:
verify "revoked" { } ''
  sed "s#/var/lib/nixmass-ssh#$PWD/state#g" ${
    installed (host "horses" { }) "nixmass-ssh"
  }/bin/nixmass-ssh > tool
  chmod +x tool
  mkdir state
  key() { printf "$1%.0s" $(seq 68); }
  now=$(date +%s)
  a=$(key A) b=$(key B) c=$(key C) h=$(key H)
  printf '%s\n' "$((now - 500)) revoked stolen $a -" "$((now - 50)) ok phone $b -" "$((now - 900)) ok ? $c -" > state/table
  # A newer sighting of the revoked key, an older revocation of a trusted one,
  # and an ordinary newer sighting that brings a name and a host key.
  printf '%s\n' "$((now - 5)) ok stolen $a -" "$((now - 300)) revoked phone $b -" "$((now + 9999)) ok horses $c $h" | ./tool _merge
  cat state/table
  expect "a newer sighting does not bring a revoked key back" grep -q " revoked stolen $a" state/table
  expect "an older revocation still revokes" grep -q " revoked phone $b" state/table
  expect "ordinary news is still taken" grep -q " ok horses $c $h" state/table
  expect "a time in the future counts as now" [ "$(awk -v k="$c" '$4 == k { print $1 }' state/table)" -le "$(date +%s)" ]
  expect "one line a key" [ "$(wc -l < state/table)" = 3 ]
  printf '%s\n' "$((now - 1)) ok stolen $a -" | ./tool _merge
  expect "it stays revoked at the next swap" grep -q " revoked stolen $a" state/table
''
