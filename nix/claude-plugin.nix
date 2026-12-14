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

  # Language servers. Claude Code's manifest takes `command` and
  # `extensionToLanguage` (keys with the leading dot) plus optional `args`;
  # the config object is strict, so an unknown key stops the plugin loading.
  # Both commands are absolute store paths, which is what the equivalent
  # upstream plugins (boostvolt/claude-code-lsps) install at run time instead.
  lspServers = {
    nix = {
      command = lib.getExe pkgs.nixd;
      extensionToLanguage.".nix" = "nix";
    };

    # Covers NixMass's install.sh and the scripts baked into features once
    # they are written out; the workspace's own bin/* have no extension, so
    # `extensionToLanguage` cannot reach them (shellcheck still does).
    bash = {
      command = lib.getExe pkgs.bash-language-server;
      args = [ "start" ];
      extensionToLanguage = {
        ".sh" = "bash";
        ".bash" = "bash";
        ".zsh" = "bash";
        ".ksh" = "bash";
      };
    };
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
    (claudeLib.mkSkill
      {
        name = "nixos-vm-test";
        description = "Write, run and debug a NixOS VM test in NixMass (modules/tests/<name>.nix, bin/vmtest). Use when a feature's behaviour can be exercised in a VM: services, sshd, disks, timers, scripts.";
      }
      ''
        A feature is not "working" until what can run in a VM has. Tests live
        in `NixMass/modules/tests/<name>.nix` and are exposed as
        `legacyPackages.<system>.test-<name>` (Linux only). They are not part
        of `nix flake check`.

        Run: `bin/vmtest` lists, `bin/vmtest <name>` runs and keeps the full
        log in `~/.cache/nixdev/vmtest/<name>.log`, `--rerun` forces a run
        that would be a cache hit, `--driver` builds the interactive driver.
        One test at a time: the daemon has `max-jobs = 1`.

        Writing one. Copy the shape of `modules/tests/ssh.nix` (several
        machines) or `modules/tests/install.nix` (disks):

        - The file is a flake-parts module:
          `perSystem.legacyPackages = lib.optionalAttrs isLinux { test-<name> = pkgs.testers.runNixOSTest { ... }; }`.
          Each test file needs its own attribute name; two files defining the
          same one is an evaluation error.
        - Nodes import the real feature (`self.nixosModules.<feature>`), not
          a copy of its settings. Import as little else as possible: a host's
          whole configuration pulls in the CachyOS kernel (half an hour).
        - To test a script against a real host's settings without booting
          that host, read `self.nixosConfigurations.<host>.config.<option>`
          at evaluation time and bake the value into the test script (the
          installer test does this for every host's file systems).
        - Wrap each behaviour in `with subtest("..."):`; `bin/vmtest` prints
          those names, so they should read as claims.
        - Disks: `virtualisation.emptyDiskImages = [ 40960 ]` (sparse, MiB).
          They appear as `/dev/vdb`, `/dev/vdc`.
        - Time: move the clock with `date -s` or write old timestamps into
          state files; do not sleep through real timeouts. Disable timers
          the test would race with and start the service by hand.
        - Interactive prompts: give the program an `SSH_ASKPASS`-style
          stand-in script, or feed stdin; never a real passphrase.

        Known traps, each met once already:

        - sshd `PerSourcePenalties` drops a source after repeated failures,
          which looks like a hang. In tests that fail logins on purpose set
          `services.openssh.settings.PerSourcePenaltyExemptList`.
        - `cryptsetup --sector-size 4096` refuses a partition whose size is
          not a multiple of 4 KiB.
        - Scripts built with `writeShellApplication` are shellchecked at
          build time; run `shellcheck` on tricky parts first. Nix-interpolated
          variables trip SC2154, backticks in single quotes SC2016: list them
          in `excludeShellChecks` instead of contorting the script.
        - `/nix/store` is group-writable, so sshd rejects an
          `AuthorizedKeysCommand` that lives there: copy it into `/etc`.
        - A failure late in a long test: read the log from the last
          `subtest:` line down, not the last 40 lines only.

        When it passes: say "VM test passed" (not "works"), list in
        `STARTUP.md`'s untested section what the VM could not cover
        (hardware, mDNS, desktop notifications), and add the test to
        `NixMass/CLAUDE.md`'s Verifying section.
      ''
    )
    (claudeLib.mkSkill
      {
        name = "nixmass-feature";
        description = "Checklist for adding or reworking a NixMass feature, host setting or baked-in script, from option lookup to docs. Use at the start of any NixMass change that is more than a one-line edit.";
      }
      ''
        Order of work for a NixMass change. Rules are in `NixMass/CLAUDE.md`;
        this is the sequence that has worked.

        1. Read `context.md` (workspace root) for what exists and what is
           still unverified, then the feature file's header comment.
        2. Look names up before writing them: `nx eval
           .#nixosConfigurations.<host>.config.<option>` for this flake,
           `mcp__nixos__nix` for nixpkgs options. One installable per
           `nx eval`. Confirm an option exists in the pinned nixpkgs, not
           only upstream.
        3. Put the code where it belongs: one concern per
           `modules/features/<name>.nix` (it is live as soon as the file
           exists); host-unique data in the host's own files, read by the
           feature through a `nixmass.*` option; scripts as
           `perSystem.packages.<name>` with `writeShellApplication`.
           A feature that needs another imports it.
        4. Anything that erases or overwrites: opt-in, a typed confirmation,
           and capitals in the header comment. Refuse rather than guess when
           a device or label is ambiguous.
        5. Secrets: nothing plaintext in the flake; machine-local state under
           `/etc/nixmass` or `/var/lib/<feature>`, created at runtime. Every
           new path or environment variable a script reads goes into
           "State on a machine" in `NixMass/CLAUDE.md` and the file header.
        6. Verify in this order, saying which were run: `nix-lint` skill on
           touched files, `bin/check` (evaluation, and no code file over
           500 lines: split a script into `modules/features/_<name>/`), `bin/vmtest <name>`
           (behaviour; see the `nixos-vm-test` skill), a host toplevel build
           only when asked or when the change is in the boot path.
        7. Docs in the same change: the feature's header comment,
           `NixMass/CLAUDE.md` (feature list, Verifying), `STARTUP.md` (the
           step the user follows, and the untested list at its end).
        8. Report what differs from what was asked and why, and what was
           verified at which level. Commit or push only when asked:
           `jj describe`, `jj bookmark set main -r @`,
           `jj git push --bookmark main`, from inside `NixMass/`.
        9. Update `context.md`: the work log, the open items, any new trap.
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
