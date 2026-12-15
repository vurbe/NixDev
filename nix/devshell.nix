{
  pkgs,
  claude,
  mcpNixos,
  nixIndex,
  ...
}:
# `claude` inside the shell is the flake's own (flake.nix: the `claude-code`
# input plus --plugin-dir), not whatever the host happens to have installed.
# The host install is not consulted any more: it lagged (2.1.260 on horses
# against 2.1.346 in the pin), and a shell that silently ran a different
# Claude than `nx run .#claude-pinned` was its own trap.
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
    bash-language-server # same server the plugin's `bash` LSP runs

    # --- Language toolchains ---
    uv
    bun # also runs the MCP server in mcp/
    typescript # tsc: type-checks mcp/ (also a flake check)
    nodejs # ECC plugin hooks are node scripts

    # --- Local model; bin/llm builds llama.cpp itself when first used ---
    aider-chat
    aria2 # bin/llm fetch

    claude # the claude-code pin + --plugin-dir; see the note above
  ];

  shellHook = ''
    export NIXDEV_ROOT="$PWD"
    export PATH="$NIXDEV_ROOT/bin:$PATH"
  '';
}
