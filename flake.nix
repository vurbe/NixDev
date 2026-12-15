{
  description = "NixDev: workspace tooling for developing the NixMass multi-system flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # MCP server: real package/option/version data instead of guessed attr names.
    # Not following our nixpkgs on purpose: it carries its own FastMCP 4 stack.
    mcp-nixos.url = "github:utensils/mcp-nixos";

    # Claude Code itself, tracking Anthropic's own release channel (bumped
    # hourly upstream) instead of nixpkgs, which trails it by weeks.
    # Same pin as NixMass's `claude-code` (.tack/pins.toml), so the dev shell
    # and the machines run the same version.
    claude-code = {
      url = "github:sadjow/claude-code-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Build Claude Code plugins (skills, agents, LSP) as Nix derivations.
    claude-nix = {
      url = "github:arianvp/claude-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # llama.cpp for the local model (bin/llm), pinned to an upstream build:
    # nixpkgs' release does not know Qwen4 (`qwen4exp`) yet. Compiled here.
    llama-cpp = {
      url = "github:ggml-org/llama.cpp/b13304";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Prebuilt nix-locate database ("which package ships this file?").
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{ self, nixpkgs, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      forAllSystems =
        f:
        nixpkgs.lib.genAttrs systems (
          system:
          f rec {
            inherit system;
            pkgs = nixpkgs.legacyPackages.${system};
            claudeLib = inputs.claude-nix.lib.${system};
            mcpNixos = inputs.mcp-nixos.packages.${system}.default or pkgs.mcp-nixos;
            nixIndex = inputs.nix-index-database.packages.${system}.nix-index-with-db;
            llamaCpp = import ./nix/llama-cpp.nix {
              inherit nixpkgs system;
              src = inputs.llama-cpp;
            };
            plugin = import ./nix/claude-plugin.nix { inherit pkgs claudeLib; };
            # `claude` with the plugin already loaded. Not claudeLib.mkClaude:
            # that one takes pkgs.claude-code, which is weeks behind.
            claude = pkgs.writeShellApplication {
              name = "claude";
              runtimeInputs = [ inputs.claude-code.packages.${system}.claude-code ];
              text = ''exec claude --plugin-dir ${plugin} "$@"'';
            };
          }
        );
    in
    {
      packages = forAllSystems (
        {
          pkgs,
          claude,
          llamaCpp,
          mcpNixos,
          plugin,
          ...
        }:
        {
          # The server bin/llm starts.
          llama-cpp = llamaCpp;

          # Used by .mcp.json: `./bin/nx run .#nixdev-mcp -- --root .`
          # The workspace's own commands (nx eval, check, vmtest, sizes,
          # context.md) as MCP tools; contracts in mcp/contracts.ts.
          nixdev-mcp = pkgs.writeShellApplication {
            name = "nixdev-mcp";
            # Put in front of the caller's PATH, which still has to provide
            # nix (and the dev-shell linters, for the `check` tool).
            runtimeInputs = [
              pkgs.jq
              pkgs.jujutsu
            ];
            text = ''exec ${pkgs.lib.getExe pkgs.bun} ${./mcp}/main.ts "$@"'';
          };

          # Used by .mcp.json: `./bin/nx run .#mcp-nixos`
          mcp-nixos = mcpNixos;

          # The Nix-built Claude plugin (nixd LSP + nix skills/agent/command).
          claude-plugin = plugin;

          # Claude Code from the `claude-code` input with the plugin loaded:
          # `nx run .#claude-pinned`. Pinned by flake.lock, but to Anthropic's
          # release channel rather than nixpkgs. The dev shell puts this same
          # derivation on PATH as `claude`.
          claude-pinned = claude;
        }
        // pkgs.lib.optionalAttrs (pkgs.stdenv.hostPlatform.system == "x86_64-linux") {
          # Option search on the NPU, for bin/lookup.
          lookup = import ./nix/lookup.nix { inherit pkgs; };
        }
      );

      # Not built by `nix flake check --no-build` (bin/check); run it with
      # `nx build --no-link .#checks.x86_64-linux.mcp` after touching mcp/.
      checks = forAllSystems (
        { pkgs, ... }:
        {
          mcp =
            pkgs.runCommand "nixdev-mcp-check"
              {
                nativeBuildInputs = [
                  pkgs.typescript
                  pkgs.bun
                ];
              }
              ''
                cp -r ${./mcp} mcp
                chmod -R u+w mcp
                cd mcp
                tsc -p .
                HOME=$TMPDIR bun test
                touch $out
              '';
        }
      );

      devShells = forAllSystems (args: {
        default = import ./nix/devshell.nix args;
      });

      formatter = forAllSystems ({ pkgs, ... }: pkgs.nixfmt-tree);
    };
}
