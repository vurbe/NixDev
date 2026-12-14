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
nix/claude-plugin.nix  Claude plugin built with claude-nix (nixd + bash LSP, skills, agent)
bin/nx                 run nix on the source jj tracks (no git fetcher)
bin/check              verify a flake (fmt, statix, deadnix, nix flake check)
bin/vmtest             list and run NixMass's NixOS VM tests, one at a time
bin/sizes              the 500-line limit on code files, both repos (a step of bin/check)
mcp/                   MCP server `nixdev`: these commands as typed tools (TypeScript)
bin/delegate           hand one bounded edit to aider
context.md             what has been built, how far it was verified, traps, work log
.mcp.json              MCP servers: mcp-nixos, and nixdev (`./bin/nx run .#nixdev-mcp`)
.claude/settings.json  ECC plugin, project scope
```

## Rules

The rules for the project itself (jj, `nx`, never switch, do not guess names,
secrets) and everything about NixMass's layout live in `NixMass/CLAUDE.md`,
which travels with that repository and is imported here:

@NixMass/CLAUDE.md

State of the work, commands and traps:

@context.md

Workspace-only rules:

- **Keep `context.md` current.** It is the state of the work: what exists,
  how far each part was verified, decisions, traps, and a work log. At the
  end of every task, before the final report, add a work-log entry and fix
  whatever the task made stale. Keep it under 500 lines: shorten old log
  entries rather than letting it grow. It is imported below.

- **No code file over 500 lines**, here or in NixMass. `bin/sizes` reports,
  `bin/check` fails on it. Split along a real seam (a script out of its
  module, contracts out of the server) rather than trimming comments.
- **Every edge of `mcp/` has a contract.** A tool's input and output are one
  schema in `mcp/contracts.ts`; its TypeScript types, the JSON Schema clients
  see and the run-time checks all come from that schema. A `bin/` script the
  server reads (`vmtest --json`, `sizes --json`) is held to the same schema.
  Change the schema first, then the code; `nx build --no-link
  .#checks.x86_64-linux.mcp` type-checks and runs the tests.
- **No hidden state in `mcp/`.** Only `main.ts` touches the process (argv,
  environment, pipes). Everything else gets what it needs through `Env`: no
  module-level variables, no `process.env`, no current directory.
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
- **Claude Code itself comes from the flake**, input `claude-code`
  (`github:sadjow/claude-code-nix`, Anthropic's release channel; nixpkgs
  trails it by weeks). The dev shell's `claude` and `nx run .#claude-pinned`
  are the same derivation: that package plus `--plugin-dir`. The host install
  is no longer consulted. `nx flake lock` moves it here; NixMass pins the same
  flake under the same name in `.tack/pins.toml`, so bump both together.
- **nixdev plugin** (from `nix/claude-plugin.nix`): loaded by that wrapper.
  Gives two LSPs — `nix` (nixd) and `bash` (bash-language-server, on
  `.sh/.bash/.zsh/.ksh`; the workspace's own `bin/*` have no extension, so
  they are out of its reach and shellcheck remains their check) — plus
  `nix-lint`, `nix-closure-diff`, `nixos-vm-test` (writing and debugging VM
  tests), `nixmass-feature` (order of work for a NixMass change),
  `/nixdev:format-nix`, and the `nix-analyzer` agent. Every command in it is
  an absolute store path, which is what upstream LSP plugins such as
  `boostvolt/claude-code-lsps` install at run time instead; that repo is a
  pattern to copy from, not an input.
- **mcp-nixos**: from `.mcp.json`, available with or without the dev shell.
  Run through the flake input, not the README's `uvx mcp-nixos`, so the
  server is pinned and needs no Python fetch at session start.
- **nixdev** (MCP, from `.mcp.json`, source in `mcp/`): `nixmass_eval`,
  `nixmass_hosts`, `check`, `vmtest_list`, `vmtest_run`, `module_sizes`,
  `context_read`. The same commands as `bin/`, with typed results; any MCP
  client can use them, not only Claude Code. Builds are queued one at a time.
  A new server in `.mcp.json` has to be approved once when the session starts.
