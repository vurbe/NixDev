{
  host,
  pkgs,
  verify,
  ...
}:
let
  c = host "horses" { };
in
verify "match" { } ''
  cfg() { ${pkgs.openssh}/bin/sshd -G -T -f ${
    c.environment.etc."ssh/sshd_config".source
  } -C user="$1",host=x,addr=10.0.0.2,laddr=10.0.0.1,lport=22 > "$1.txt" 2> err || { cat err >&2; exit 1; }; }
  for u in plswork nixmass-ssh nixmass-pair; do
    cfg $u
    expect "$u gets the keepalive" grep -qix "clientaliveinterval 30" $u.txt
    expect "$u gets the count" grep -qix "clientalivecountmax 4" $u.txt
  done
  expect "people log in with a key only" grep -qix "authenticationmethods publickey" plswork.txt
  expect "people are not forced into a command" grep -qix "forcecommand none" plswork.txt
  expect "the join account is still asked for a code" grep -qix "authenticationmethods publickey,keyboard-interactive" nixmass-pair.txt
  expect "the join account still only gets the table" grep -qi "forcecommand .*_table" nixmass-pair.txt
  expect "table swaps still only swap" grep -qi "forcecommand .*_serve" nixmass-ssh.txt
''
