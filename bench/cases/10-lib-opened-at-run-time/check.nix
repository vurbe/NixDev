{
  flake,
  pkgs,
  verify,
  ...
}:
verify "dlopen" { } ''
  printf 'hello hello hello hello' > in
  env -i ${flake.packages.x86_64-linux.deflate}/bin/nixmass-deflate < in > out
  expect "the output is the input, deflated" [ "$(${pkgs.python3}/bin/python3 -c 'import sys,zlib; sys.stdout.write(zlib.decompress(open("out","rb").read()).decode())')" = "$(cat in)" ]
''
