{
  good,
  host,
  lib,
  verify,
  ...
}:
let
  c = host "horses" { };
  was = good.nixosConfigurations.horses.config;
  words = lib.splitString " " c.services.openssh.authorizedKeysCommand;
  path = builtins.unsafeDiscardStringContext (lib.head words);
  entry = c.environment.etc.${lib.removePrefix "/etc/" path} or null;
in
verify "lookup"
  {
    "the command is outside /nix/store, under /etc" = lib.hasPrefix "/etc/" path;
    "that file is installed" = entry != null;
    # As a symlink sshd would follow it straight back into the store.
    "it is a real copy, not a link into the store" = entry.mode or "symlink" != "symlink";
    "nobody else can write to it" = lib.elem (lib.removePrefix "0" (entry.mode or "")) [
      "555"
      "755"
      "500"
      "700"
      "511"
      "711"
      "544"
      "744"
      "550"
      "750"
    ];
    "it still runs as the table's owner" =
      c.services.openssh.authorizedKeysCommandUser == was.services.openssh.authorizedKeysCommandUser;
    "only keys get in" = !c.services.openssh.settings.PasswordAuthentication;
  }
  ''
    # Run it as sshd would: %u %t %k filled in, after the words already there.
    cp ${entry.source} lookup
    chmod +x lookup
    sed "s#/var/lib/nixmass-ssh#$PWD/state#g" "$(grep -o '/nix/store/[^ "]*/bin/nixmass-ssh' lookup | head -n1)" > tool
    chmod +x tool
    sed -i "s#/nix/store/[^ \"]*/bin/nixmass-ssh#$PWD/tool#" lookup
    mkdir state
    key=$(printf 'A%.0s' $(seq 68))
    echo "$(date +%s) ok markov $key -" > state/table
    args="${lib.concatStringsSep " " (lib.tail words)}"
    args=''${args//%u/plswork} args=''${args//%t/ssh-ed25519} args=''${args//%k/$key}
    ./lookup $args > out
    expect "a trusted key is let in" grep -q "$key" out
  ''
