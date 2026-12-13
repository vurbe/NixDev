{
  pkgs,
  plugin,
  mcpNixos,
  nixIndex,
  ...
}:
let
  # `claude` inside the shell = the host's claude + the Nix-built plugin.
  # Skips itself on PATH so it never recurses.
  claude = pkgs.writeShellScriptBin "claude" ''
    self="$(readlink -f "$0")"
    IFS=: read -ra dirs <<< "$PATH"
    for d in "''${dirs[@]}"; do
      c="$d/claude"
      if [ -x "$c" ] && [ "$(readlink -f "$c")" != "$self" ]; then
        exec "$c" --plugin-dir ${plugin} "$@"
      fi
    done
    echo "claude: no host install found on PATH; use: nix run .#claude-pinned" >&2
    exit 127
  '';
in
pkgs.mkShell {
  name = "NixDev";

  packages = with pkgs; [
    # --- Nix language: LSP, format, lint ---
    nixd
    nil
    nixfmt
    nixfmt-tree
    statix
    deadnix

    # --- Nix inspection: what changed, why is it in the closure ---
    nix-tree
    nix-diff
    nvd
    nix-output-monitor
    nh

    # --- Search ---
    nixIndex # nix-locate with a prebuilt database
    mcpNixos # same server .mcp.json starts; handy for manual runs
    ripgrep
    fd
    ast-grep
    jq

    # --- VCS ---
    jujutsu
    git # jj's backend; do not drive it directly
    difftastic
    tack # NixMass pins its inputs with tack (.tack/), not flake.lock

    # --- Shell scripts (bin/*, and the ones baked into NixMass features) ---
    shellcheck # writeShellApplication runs it at build time; run it first
    shfmt

    # --- Language toolchains ---
    uv
    bun # also runs the MCP server in mcp/
    typescript # tsc: type-checks mcp/ (also a flake check)
    nodejs # ECC plugin hooks are node scripts

    claude
  ];

  shellHook = ''
    export NIXDEV_ROOT="$PWD"
    export PATH="$NIXDEV_ROOT/bin:$PATH"
  '';
}
