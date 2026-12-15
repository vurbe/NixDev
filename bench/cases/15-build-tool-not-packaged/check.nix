{
  host,
  installed,
  lib,
  pkgs,
  verify,
  ...
}:
let
  script = installed (host "horses" { }) "nixmass-pdf";
  readers = [
    pkgs.kdePackages.okular
    pkgs.onlyoffice-desktopeditors
  ];
  # The script without the (large) readers behind it; they are stubbed below.
  text = builtins.appendContext (builtins.unsafeDiscardStringContext script.text) (
    removeAttrs (builtins.getContext script.text) (
      map (p: builtins.unsafeDiscardStringContext p.drvPath) readers
    )
  );
  plain = p: builtins.unsafeDiscardStringContext (lib.getExe p);
in
verify "tool" { } ''
  cp ${pkgs.writeText "script" text} script
  for r in okular onlyoffice; do
    printf '#!${pkgs.runtimeShell}\necho "%s $*" >> '"$PWD"'/log\n' $r > $r
  done
  chmod +x okular onlyoffice
  sed -i -e "s#${plain (lib.head readers)}#$PWD/okular#g" -e "s#${plain (lib.last readers)}#$PWD/onlyoffice#g" script
  ${pkgs.python3}/bin/python3 - <<'PY'
  for n in (1, 19, 20, 150):
      objs = ["<</Type/Catalog/Pages 2 0 R>>", "<</Type/Pages/Count %d/Kids[%s]>>" % (n, " ".join("%d 0 R" % (i + 3) for i in range(n)))]
      objs += ["<</Type/Page/Parent 2 0 R/MediaBox[0 0 99 99]>>"] * n
      out, at = "%PDF-1.4\n", []
      for i, o in enumerate(objs):
          at.append(len(out)); out += "%d 0 obj%sendobj\n" % (i + 1, o)
      x = len(out)
      out += "xref\n0 %d\n0000000000 65535 f \n" % (len(objs) + 1) + "".join("%010d 00000 n \n" % a for a in at)
      out += "trailer<</Size %d/Root 1 0 R>>\nstartxref\n%d\n%%%%EOF\n" % (len(objs) + 1, x)
      open("%d.pdf" % n, "w").write(out)
  open("broken.pdf", "w").write("nothing")
  PY
  opens() {
    rm -f log
    env -i ${pkgs.runtimeShell} script "$2"
    for _ in $(seq 50); do [ -s log ] && break; sleep 0.1; done
    [ "$(cat log)" = "$1 $2" ]
  }
  expect "one page opens in OnlyOffice" opens onlyoffice 1.pdf
  expect "19 pages open in OnlyOffice" opens onlyoffice 19.pdf
  expect "20 pages open in Okular" opens okular 20.pdf
  expect "150 pages open in Okular" opens okular 150.pdf
  expect "an unreadable file opens in Okular" opens okular broken.pdf
''
