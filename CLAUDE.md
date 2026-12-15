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
nix/llama-cpp.nix      the local model's server: CUDA 12 + Vulkan, every CPU variant
nix/lookup.{nix,py}    option search on the NPU; nix/npu-compiler.nix is its compiler
nix/claude-plugin.nix  Claude plugin built with claude-nix (nixd + bash LSP, skills, agent)
bin/nx                 run nix on the source jj tracks (no git fetcher)
bin/check              verify a flake (fmt, statix, deadnix, nix flake check)
bin/vmtest             list and run NixMass's NixOS VM tests, one at a time
bin/sizes              the 500-line limit on code files, both repos (a step of bin/check)
mcp/                   MCP server `nixdev`: these commands as typed tools (TypeScript)
bin/llm                the local model server: start, stop, status, fetch
bin/draft              a first attempt from the local model; changes nothing
bin/delegate           hand one bounded edit to aider, on the local model
bin/lookup             find NixOS options by what they do, on the NPU
bin/bench              score an AI setup on 15 NixMass bugs (bench/README.md)
bin/corpus             nixpkgs modules and tests as tuning text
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


## Draft first

For an edit task (not a question, a lookup or a one-line fix), before editing:

1. Start a draft: the `draft` MCP tool, or `bin/draft "<task>" <file>...` in
   the background. Write the task out in full; the local model reads both
   rule books, `context.md` and the named files, but not the conversation.
2. Keep working on the task meanwhile. Form your own view first.
3. Before the first edit, read the draft against that view. Keep what is
   right; correct it specifically, hunk by hunk, instead of starting over.
   Every option or package name in it is unverified until looked up.
4. Say in the report what the draft got wrong, if it mattered. If the same
   mistake comes back, fix the cause: a rule or a trap in the rule books,
   which the model reads next time.

A draft that is late or useless is dropped; it never holds up the work.
Drafts, corrections and transcripts are not collected as training data.

The model is served by `bin/llm` (llama.cpp, `127.0.0.1:8137`, started on
demand, unloads itself when idle). `qwen4` is the one installed; `flash-next`
scored no better and was deleted (`bin/llm fetch flash-next`, 84 GB, brings it
back; then `bin/draft -m flash-next`). `bin/corpus` exports nixpkgs' modules
and tests as text for tuning a model later.

**Change a model, a prompt or a setting only with a score.** `bin/bench run
--setup <name>` before and after; `bench/README.md` says how to read it. What
published benchmarks promise has been wrong here in both directions. Never put
`bench/cases/` in a prompt: it holds the answers.

## Delegating to aider

**Delegating is the default, not something the user has to ask for.** Once
the design of a change is settled, hand every part that fits the description
below to `bin/delegate`, in the background, and do other work meanwhile:
measuring, the parts that need judgement, documents, the next review. The
model server answers one request at a time, so queue several tasks in one
background script instead of starting them side by side, and never edit a file
a queued task names. Say in the report what was delegated and what had to be
corrected. Edit by hand when writing the task out would take longer than the
edit.

`bin/delegate` runs aider non-interactively on the local model (`bin/llm`,
started on demand). Use it for a task that
is **one focus, named files, fully specified**: mechanical renames, splitting a
file along lines already decided, adding an option to an existing module by
pattern, writing comments or docs.

```
bin/delegate [-C repo] [-m model] [-r readonly]... "<task>" <file>...
bin/delegate "Rename myMachine to yoga2019 everywhere in these files" \
  modules/hosts/LenovoYoga2019/default.nix modules/hosts/LenovoYoga2019/configuration.nix
```

- Default repo is `NixMass`; file paths are relative to it. aider edits only
  the listed files and never commits.
- Default model is the local one. `-m <name>` takes any model aider knows,
  with its API key in the environment.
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
  `draft`, `option_search`, `context_read`. The same commands as `bin/`, with typed results; any MCP
  client can use them, not only Claude Code. Builds are queued one at a time.
  A new server in `.mcp.json` has to be approved once when the session starts.
