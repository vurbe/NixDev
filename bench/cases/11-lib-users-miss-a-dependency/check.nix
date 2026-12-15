{
  flake,
  pkgs,
  verify,
  ...
}:
let
  mine = flake.packages.x86_64-linux;
  other = pkgs.stdenv.mkDerivation {
    name = "other-user";
    dontUnpack = true;
    nativeBuildInputs = [ pkgs.pkg-config ];
    buildInputs = [ mine.libtrustline ];
    buildPhase = ''
      printf '#include <trustline.h>\nint main(void) { return trustline_count(gzopen("t", "rb")) != 1; }\n' > o.c
      $CC -o other o.c $(pkg-config --cflags --libs trustline)
    '';
    installPhase = "install -Dm755 other $out/bin/other";
  };
in
verify "propagate" { } ''
  printf '%s\n' "1 ok horses k -" "2 revoked x l -" > t
  expect "trustline counts trusted machines" [ "$(${mine.trustline}/bin/trustline t)" = 1 ]
  expect "a program that only names the library works" ${other}/bin/other
''
