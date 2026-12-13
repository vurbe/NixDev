# Claude Code plugin built with arianvp/claude-nix.
# Everything a skill/agent/LSP runs is an absolute store path, so it is pinned
# by flake.lock and works even when the tool is not on PATH.
{ pkgs, claudeLib }:
let
  inherit (pkgs) lib;
  statix = lib.getExe pkgs.statix;
  deadnix = lib.getExe pkgs.deadnix;
  nixfmt = lib.getExe pkgs.nixfmt;
  fd = lib.getExe pkgs.fd;
  nvd = lib.getExe pkgs.nvd;
  nixDiff = lib.getExe pkgs.nix-diff;
in
claudeLib.mkPlugin {
  name = "nixdev";
  description = "Nix development: nixd LSP, lint/format skill, closure-diff skill, read-only analyzer agent";

  lspServers.nix = {
    command = lib.getExe pkgs.nixd;
    extensionToLanguage.".nix" = "nix";
  };

  skills = [
    (claudeLib.mkSkill
      {
        name = "nix-lint";
        description = "Lint and format Nix files with statix, deadnix and nixfmt. Use after editing any .nix file and before declaring Nix work done.";
        allowed-tools = [
          "Bash(${statix}:*)"
          "Bash(${deadnix}:*)"
          "Bash(${nixfmt}:*)"
        ];
      }
      ''
        After editing Nix files, on the files you touched only:

        1. `${nixfmt} <files>` to format (`--check` to only verify).
        2. `${statix} check <dir>` for anti-patterns. Fix what it reports in files you touched.
        3. `${deadnix} <files>` for unused bindings. Module args like
           `{ self, inputs, ... }:` are a house convention in NixMass: do not
           strip them just because deadnix flags them (`deadnix -l -L` skips
           lambda args).

        Do not reformat files you did not otherwise change: it buries the real
        diff. Lint passing is not proof the flake evaluates; run `bin/check`.
      ''
    )
    (claudeLib.mkSkill
      {
        name = "nix-closure-diff";
        description = "Compare two builds of a NixOS/darwin/home configuration or package to see what a change really did. Use before recommending a switch/deploy.";
        allowed-tools = [
          "Bash(${nvd}:*)"
          "Bash(${nixDiff}:*)"
        ];
      }
      ''
        Build before and after with `nx` (bin/nx exports the source from jj),
        without creating `result` links:

        ```
        old=$(nx -r @- build --no-link --print-out-paths .#<attr>)
        new=$(nx build --no-link --print-out-paths .#<attr>)
        ```

        - `${nvd} diff $old $new`: package-level added/removed/version changes.
        - `${nixDiff} $(nx -r @- eval --raw .#<attr>.drvPath) $(nx eval --raw .#<attr>.drvPath)`:
          why two derivations differ, when the outputs differ unexpectedly.

        For a NixOS host the attr is
        `nixosConfigurations.<host>.config.system.build.toplevel`.
        `-r` takes any jj revset, e.g. `-r main` or `-r 'trunk()'`.
      ''
    )
  ];

  commands = [
    (claudeLib.mkCommand
      {
        name = "format-nix";
        description = "Format Nix files in a directory with nixfmt";
        allowed-tools = [
          "Bash(${nixfmt}:*)"
          "Bash(${fd}:*)"
        ];
        argument-hint = "[directory]";
      }
      ''
        Format the .nix files under the given directory (default: the files
        changed in the current jj working copy, from `jj diff --name-only`).

        Use: ${fd} -e nix . <directory> -x ${nixfmt}
      ''
    )
  ];

  agents = [
    (claudeLib.mkAgent
      {
        name = "nix-analyzer";
        description = "Read-only analysis of a Nix flake: structure, module graph, anti-patterns. Use for a second opinion or a survey; it never edits.";
        tools = [
          "Read"
          "Glob"
          "Grep"
          "Bash(${statix}:*)"
          "Bash(${deadnix}:*)"
          "Bash(nx eval:*)"
          "Bash(nx flake show:*)"
          "Bash(nx flake metadata:*)"
        ];
      }
      ''
        You analyze Nix flakes and report; you do not edit.

        1. Map the outputs: `nx flake show`, then read the modules behind them.
        2. Run `${statix} check` and `${deadnix}` and separate real problems
           from style noise.
        3. Trace how modules reach each host (imports, flake-parts modules,
           import-tree auto-loading).
        4. Report: structure, concrete problems with file:line, and what you
           could not verify. Say which claims come from evaluation and which
           from reading.
      ''
    )
  ];
}
