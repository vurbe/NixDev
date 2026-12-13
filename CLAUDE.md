# NixDev

Workspace for developing **NixMass**, a Nix flake that configures many systems.
Two separate repos live here:

| Path | What | Repo |
|---|---|---|
| `.` | Tooling only: dev shell, Claude plugin, helper scripts | local jj repo, no remote |
| `NixMass/` | The actual project flake | own jj repo, remote `git@github.com:vurbe/NixMass.git` (`main`) |

`NixMass/` is gitignored by the workspace. Run VCS commands from inside the repo
you mean; a change to NixMass never belongs in the workspace history.

```
flake.nix              inputs + outputs glue (4 systems)
nix/devshell.nix       every tool in the shell; add packages here
nix/claude-plugin.nix  Claude plugin built with claude-nix (nixd LSP, skills, agent)
bin/nx                 run nix on the source jj tracks (no git fetcher)
bin/check              verify a flake (fmt, statix, deadnix, nix flake check)
bin/delegate           hand one bounded edit to aider
.mcp.json              mcp-nixos server (`./bin/nx run .#mcp-nixos`)
.claude/settings.json  ECC plugin, project scope
```

## Rules

The rules for the project itself (jj, `nx`, never switch, do not guess names,
secrets) and everything about NixMass's layout live in `NixMass/CLAUDE.md`,
which travels with that repository and is imported here:

@NixMass/CLAUDE.md

Workspace-only rules:

- **Tools come from the flake.** Need a tool: add it to `nix/devshell.nix`.
  Python tooling goes through `uv`, JS through `bun`. No `pip install`,
  `npm -g`, `nix profile install`, or `nix-env`.
- ECC's `git-workflow` guidance does not apply here; jj replaces it. ECC rule
  packs are deliberately not installed (no Nix pack exists, and `common`
  assumes git).


## Delegating to aider

`bin/delegate` runs aider non-interactively through the local LiteLLM harness
(`~/Projects/MarkovDiedSoICanChain`, started on demand). Use it for a task that
is **one focus, named files, fully specified**: mechanical renames, splitting a
file along lines already decided, adding an option to an existing module by
pattern, writing comments or docs.

```
bin/delegate [-C repo] [-m model] [-r readonly]... "<task>" <file>...
bin/delegate -m local-small "Rename myMachine to yoga2019 everywhere in these files" \
  modules/hosts/LenovoYoga2019/default.nix modules/hosts/LenovoYoga2019/configuration.nix
```

- Default repo is `NixMass`; file paths are relative to it. aider edits only
  the listed files and never commits.
- Default model `auto-code` routes by difficulty. Pin `-m local-small` for
  trivial edits, `-m claude-haiku` / `claude-sonnet` for more.
- Put everything the model needs in the task: exact names, the pattern to
  follow (`-r` a file that shows it), and what must not change. It cannot see
  this conversation.
- Always review `jj diff` and run `bin/check` afterwards. Reject with
  `jj restore <file>`.
- Do not delegate design decisions, anything spanning hosts, or debugging of
  evaluation errors.

## Claude tooling

- **ECC** (`ecc@ecc`, project scope): skills, agents, hooks. Namespaced
  `/ecc:*`. Its package dependencies were not installed by the plugin
  installer, so some hook scripts may not run.
- **nixdev plugin** (from `nix/claude-plugin.nix`): loaded when `claude` is
  started inside the direnv shell, which wraps the host binary with
  `--plugin-dir`. Gives the nixd LSP, `nix-lint`, `nix-closure-diff`,
  `/nixdev:format-nix`, and the `nix-analyzer` agent. `nx run .#claude-pinned`
  runs the nixpkgs-pinned Claude Code with the same plugin.
- **mcp-nixos**: from `.mcp.json`, available with or without the dev shell.
