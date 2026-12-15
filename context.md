# Context

What has been done in this workspace, where things stand, and how to work
here. Written for Claude at the start of a session; kept under 500 lines.

**Update this file at the end of every task**: add a work-log entry, move
items in or out of "Open", and record any new trap. Rules live in `CLAUDE.md`
and `NixMass/CLAUDE.md`; this file is state and know-how, not rules. When the
two disagree, the code and the rule books win and this file gets fixed.

Last updated: 2026-12-15.

## Where things are

| Path | What | VCS |
|---|---|---|
| `~/Projects/NixDev` | tooling workspace: dev shell, plugin, `bin/`, `mcp/` | jj; has a remote `origin`, pushed only when asked |
| `NixMass/` | the project flake (four NixOS hosts) | own jj repo, remote `main` |

The development machine (user `aaa`) runs CachyOS, not NixOS. Nothing built
there is ever switched to; building proves evaluation and build, VM tests
prove behaviour, and only the user's machines prove hardware.

**A session may instead be on one of the NixOS hosts** (`horses` so far, user
`plswork`, same paths under `~`). Then a rebuild is possible, but the "never
switch" rule still holds: print the `nixos-rebuild`/`apply` command and let
the user run it. A fresh clone there is **git, not jj**, so `bin/nx` (it
needs `jj root`) and everything built on it fail until
`jj git init --colocate` is run in each repo — reversible with `rm -rf .jj`.
NixMass clones keep the SHA-256 object format, so bare `nix` on the
directory still fails there too. None of the dev-shell tools are on PATH on
such a machine; `bin/check` re-execs itself inside `nx develop` and works
once jj is there.

## Commands

Run from the workspace root unless noted.

| Want | Command |
|---|---|
| Any nix command on NixMass | `bin/nx -C NixMass <cmd> .#<attr>` (or `nx ...` from inside `NixMass/`) |
| What a host sets an option to | `nx eval .#nixosConfigurations.<host>.config.<option>` (one installable per call) |
| Format, lint, evaluate NixMass | `bin/check` |
| Same for the workspace flake | `bin/check .` |
| Also build every host | `bin/check --build` (kernel compile: about half an hour a host) |
| Code files over 500 lines | `bin/sizes` (also a step of `bin/check`) |
| Type-check and test the MCP server | `nx build --no-link -L .#checks.x86_64-linux.mcp` |
| List VM tests | `bin/vmtest` |
| Run a VM test | `bin/vmtest ssh`, `bin/vmtest --all`, `--rerun` to defeat the cache |
| Poke at a test's VMs by hand | `bin/vmtest --driver ssh` |
| One package | `nx build --no-link .#packages.x86_64-linux.<name>` |
| First attempt from the local model | `bin/draft "<task>" <file>...` (changes nothing) |
| Local model server | `bin/llm start [qwen4\|flash-next]`, `stop`, `status`, `fetch`, `log` |
| Which option does X | `bin/lookup [-H host] "<what it does>"` (NPU) |
| Score an AI setup | `bin/bench run --setup local:low@3000 --label <name>`, `bin/bench report` |
| Hand a mechanical edit to aider | `bin/delegate "<task>" <file>...` |
| nixpkgs options and packages | the `mcp__nixos__nix` tool |
| NixMass's own shell (standalone) | `cd NixMass` with direnv, or `nx -C NixMass develop` |
| Move Claude Code to the newest release | `cd NixMass && tack update claude-code`, then `bin/nx flake lock` in the workspace |

The same commands are MCP tools on the `nixdev` server (`.mcp.json`, source
in `mcp/`): `nixmass_eval`, `nixmass_hosts`, `check`, `vmtest_list`,
`vmtest_run`, `module_sizes`, `draft`, `option_search`, `context_read`. Prefer them when available:
results come back as checked JSON instead of text to parse. `bin/vmtest
--json` and `bin/sizes --json` print the same shapes.

Skills from the nixdev plugin (loaded when `claude` starts inside the direnv
shell): `nixmass-feature` (order of work for a change), `nixos-vm-test`
(writing and debugging tests), `nix-lint`, `nix-closure-diff`; agent
`nix-analyzer`; command `/nixdev:format-nix`; LSPs `nix` (nixd) and `bash`
(bash-language-server, `.sh/.bash/.zsh/.ksh` only). `claude` in the shell is
the flake's own package now (input `claude-code`, 2.1.346), not the host
install, so it is the same binary as `nx run .#claude-pinned`. A change to
`nix/claude-plugin.nix` or `nix/devshell.nix` reaches a session only after
direnv reloads and `claude` is restarted.

## How a task usually goes

1. Read the feature's header comment and the relevant rows in
   `NixMass/CLAUDE.md`.
2. Look up every option name before using it.
3. Edit. A new `.nix` file under `NixMass/modules/` is live at once.
4. `nixfmt` the touched files, then `bin/check`.
5. `bin/vmtest <name>` for behaviour; write a test if none covers it.
6. Update the header comment, `NixMass/CLAUDE.md`, `STARTUP.md` (including
   its untested list), then this file.
7. Report deviations from the request and the level of verification.
   Commit and push only when asked.

Pushing NixMass, when asked: from `NixMass/`, `jj describe -m ...`,
`jj bookmark set main -r @`, `jj git push --bookmark main`. Commit messages
end with the `Co-Authored-By` line given in the session. No passphrase,
name or address goes into a message.

## NixMass in one screen

Details are in `NixMass/CLAUDE.md`; this is the map.

- Hosts: `ILoveYou` (Yoga C940, Plasma since 2026-12-13), `aaa` (Framework 13,
  whole drive, no Windows partition), `markov` (T480, btrfs mirror), `horses` (desktop, Optane +
  990 PRO). The name is the `nixosConfigurations` attribute, the host name
  and the ssh name. Directories under `modules/hosts/` use hardware names.
- One user, `plswork` (`modules/users/plswork.nix`).
- Features under `modules/features/`, picked per host by import. Options
  under `nixmass.*`.
- Inputs pinned with tack (`.tack/`), no `flake.lock`.
- The user's guide is `NixMass/STARTUP.md`; its last section lists what has
  never run on hardware.

## What has been built, and how far each was verified

Levels: E = evaluates, B = builds, V = VM test passed, H = ran on hardware.

| Area | State | Level |
|---|---|---|
| Four hosts and their feature lists | in place | E |
| `ILoveYou` hardware file | from a real install | H (older config) |
| Other hosts' hardware files | by label, never booted | E |
| `mirror` (btrfs RAID 1, autoAdopt) | done | V on a non-root mount; root boot from one drive untested |
| `recompile` (per-host `-march` packages) | done | `fetch`/`where`/`clean` V; `apply` and a full swap untested |
| `recompile` load-aware dispatch (`jobs` + `load`) | done 2026-12-13 | the worker run by hand on throwaway derivations, serial vs gated vs load-capped, and a graceful stop with 12 in flight; not yet switched on a machine |
| `install` (`sudo ./install.sh <host>`) | done 2026-12-13 | partitioning V for all hosts (`test-install`); `nixos-install` step untested |
| First password = host name | done 2026-12-13, switch from another NixOS repaired 2026-12-15 | V (`test-login`: fresh, switched, greeter); TPM-enrol guard untested on a machine |
| `ssh` trust table (`nixmass-ssh`) | done 2026-12-13 | V with three VMs (`test-ssh`); mDNS, timer, desktop notification untested |
| `windows-vm` launcher (`nixmass-winapp`, RemoteApp, `runOn`) | done 2026-12-13 | B; usage and no-VM paths run by hand; never met a real Windows |
| `ILoveYou` on Plasma, MT7925 rule in `wifi` | done 2026-12-13 | E |
| `horses` installed and running; Optane queue rules, 990 PRO APST off | done 2026-12-13 | H (read back from `/sys` on the machine) |
| Stale root channels removed by tmpfiles; installer passes `--no-channel-copy` | done 2026-12-13 | E; takes effect at the next switch |
| `secureboot`, `luks-tpm`, `fingerprint`, `backup`, `windows-vm`, desktops | in place | E |
| `wifi.age` bundle | tooling exists; the file is absent until the user makes it | E |
| NixMass dev shell + `.envrc`, direnv on every host | done 2026-12-13 | shell entered for real with `direnv exec`; direnv itself only reaches the machines at the next rebuild |
| Claude Code from the `claude-code` pin (2.1.346) | done 2026-12-13 | B, and `--version` run; the machines still carry 2.1.260 |

## Decisions worth knowing before changing things

- **ssh has no shared key.** The old `ssh-init`/`ssh-unlock`/`ssh.age` scheme
  was removed. Each machine has its own key; trust is a gossiped table in
  `/var/lib/nixmass-ssh`. Global `AuthenticationMethods publickey`, so a
  plain `ssh` or a BatchMode connection never prompts; that is what keeps
  `nixmass-recompile fetch` working. The on-screen code is only asked for by
  `nixmass-ssh join`, through a separate account (`nixmass-pair`).
- **Trust is shared**: any trusted machine can vouch for another. Revocation
  (`forget`) wins over everything and is permanent until `rekey` + `join`.
- **The disk passphrase is never defaulted.** Only the login password starts
  as the host name, and TPM enrolment refuses while it still is.
- **Disk layouts live with the host** (`nixmass.install` in each
  `hardware.nix`), next to the `fileSystems` they must match; the installer
  package bakes one case per host. `ILoveYou` is recreated with the UUIDs its
  hardware file already names.
- **The installer refuses rather than guesses**: mounted drives are never
  offered, a stray `NIX*` label on another drive aborts, the host name must
  be typed back.
- **Big features are split with `_` helpers.** `modules/features/_ssh/tool.nix`
  and `_recompile/{tool,usage}.nix` are plain functions called by `ssh.nix`
  and `recompile.nix` with every value they read. To check such a move
  changed nothing, compare derivation paths before and after (host
  toplevels, packages, tests): only `install` may differ, because it embeds
  the flake source and so changes with any file.
- **Contracts are data.** `mcp/contracts.ts` holds one schema per tool; types,
  JSON Schema and run-time validation derive from it. No npm packages: the
  protocol is hand-written JSON-RPC, and `mcp/ambient.d.ts` declares the few
  runtime functions used so `tsc` can check it offline. Protobuf was not
  used: nothing in either repo speaks a binary protocol. The ssh table that
  machines exchange is line-based text, checked on receipt against the
  grammar `line_re` in `_ssh/tool.nix`.
- **Machine state is inventoried** in `NixMass/CLAUDE.md`, "State on a
  machine": every path and environment variable NixMass's scripts use.
- **Windows programs are shown, not ported.** QuickBooks Desktop does not run
  under Wine; distrobox/docker run Linux programs; dockur/WinBoat are the
  same KVM machine in a container. So the libvirt VM stays and
  `nixmass-winapp` shows single programs through FreeRDP RemoteApp. The
  Windows login lives in the user's keyring. WinApps/WinBoat were not added
  as inputs: the launcher is about 100 lines and uses the VM already there.
- **`ILoveYou` keeps gnome-keyring under Plasma** (`kwalletrc` stops KWallet
  claiming the Secret Service), because the TPM keyring unlock after a
  fingerprint login depends on it. `markov` uses KWallet (no fingerprint).
- **Per-chip Wi-Fi handling is in `features/wifi.nix`, matched by driver**,
  not in host files. Only `markov` has an MT7925; `horses` turned out to
  have an Intel BE200 (read off the machine), which needs nothing.
- **`aaa` has no ath12k suspend hook.** This machine's CachyOS hook fails on
  every suspend since the `ath12k_wifi7` module split and sleep works anyway.
- **VM tests are `legacyPackages`, not `checks`**, so `nix flake check` stays
  an evaluation check that finishes in seconds.

## Traps already met

Environment:

- **nixpkgs' NPU driver has no compiler**: every model then fails with
  ZE_RESULT_ERROR_UNSUPPORTED_FEATURE. `nix/npu-compiler.nix` adds Intel's; its
  version must equal `intel-npu-driver`'s (asserted).
- The local model without thinking is poor (4 of 15 in `bin/bench`), with
  unlimited thinking slow (13 minutes a case). Cap it: `thinking_budget_tokens`.
- `pkill -f`/`pgrep -f` match the calling shell too: write `ru[n].ts`.
- **Fact-Forcing Gate (ECC hook).** The first Bash call of a session and the
  first Write/Edit of each file are denied until the reply text states: who
  imports or calls the file (for a new document: what it supersedes and
  where it is linked from), that nothing existing does the same job, any
  data schema, and the user's instruction verbatim. A search must have run
  in the same turn and its path must cover the file; only Grep/Glob/LS or a
  shell search (`rg`, `fd`, `ls`) counts, `cat` does not. State the facts,
  then send the same call again. Parallel calls are each denied separately,
  so run the search and state the facts for all of them first.
- `max-jobs = 1` **on the CachyOS development machine**: two nix builds at
  once wait on each other forever. Evaluations are fine in parallel. The
  NixOS hosts have the default (`auto`), so concurrent builds are fine there.
- `nx eval` takes one installable.
- Edits made through a shell command are not stopped by the Fact-Forcing
  Gate; state the facts anyway.
- A VM test that already passed is a cache hit and prints nothing.
- `test-install` reruns after any change under `NixMass/modules` or `.tack`,
  because the installer embeds them. `test-ssh` only reruns when ssh changes.
- aider prints "Unterminated index entry path" in NixMass (SHA-256 git
  index); harmless, the edits are applied.
- A command's stderr mixed into a JSON pipe (`2>&1 | jq`) breaks the parse;
  nix writes progress to stderr.
- A first run of `nix build` while an evaluation is using the eval cache
  prints a harmless "SQLite database is busy" line.
- Bare `nix` on `NixMass/` fails (SHA-256 git store); always `nx`.
- The shell's working directory may drift between the two repos; jj
  commands act on whichever repo the directory is in. Use `cd <repo> &&`.

Nix and NixOS:

- A module that declares `options` must put its settings under `config = { }`;
  `options.x` beside a bare `systemd.…` or `environment.…` fails evaluation.
- A MoE model's speed is decided by the CPU code: check the build has AVX2
  (upstream's Nix package does not) before touching GPU settings.
- A `flake.nixosModules.<x>` imported by two features fails with "option
  already declared": flake-parts gives it no `key`. Give the feature one
  (`{ key = "nixmass-feature-<x>"; imports = [ module ]; }`, as `vscodium`
  and `flatpak` do).
- Two modules defining the same `legacyPackages` attribute fail evaluation:
  one attribute per test file (`test-<name>`).
- `writeShellApplication` shellchecks at build time. Nix-interpolated names
  trip SC2154, backticks inside single quotes SC2016: `excludeShellChecks`.
- userborn honours `initialPassword` only for an account with no shadow
  entry. On a switch from a perl-managed NixOS the /etc overlay hides the old
  shadow file and `userborn-import-legacy` writes locked stubs (`!*`), so
  nobody can log in; `rust-userland` drops those stubs first. The live file
  is `/.rw-etc/upper/shadow`; older generations use the one underneath.
- tuigreet passes `--cmd` on unquoted: one word only. With `--remember` it
  fills in the last user, so a test must clear `/var/cache/tuigreet`.
- perl's `crypt()` verifies yescrypt hashes, which is how the TPM-enrol
  guard compares a shadow hash to the host name.
- `/nix/store` is group-writable, so sshd rejects an `AuthorizedKeysCommand`
  in it: the script is copied to `/etc/ssh/`.
- sshd `PerSourcePenalties` silently drops a client after repeated
  failures; tests that fail on purpose need `PerSourcePenaltyExemptList`.
- `cryptsetup luksFormat --sector-size 4096` needs the partition size to be
  a multiple of 4 KiB; the installer's `align4k` trims the end. A partition
  made with `sgdisk -n2:0:0` is NOT aligned at its end (met twice now).
- `SSH_AUTH_INFO_0` in the PAM environment names the key that passed the
  first factor; the pairing code check relies on it.
- A systemd unit's closing line ("Consumed 1h 38min CPU time over 28min 44s
  wall clock time") divides into the number of threads it really kept busy:
  the cheapest measure of whether a build queue is using the machine.
- **`nix` as root does not use the daemon.** `store = auto` means "the local
  store if the caller can write it", and root can, so a root systemd unit
  running `nix-store --realise` builds in its own process and cgroup. That
  is why `nixmass-recompile.service` accumulates the queue's whole CPU time,
  and why `nix.daemonCPUSchedPolicy` never applied to it; the scheduling has
  to be on the unit (`CPUSchedulingPolicy = "idle"`, inherited by children).
  A client's `--max-jobs`/`--cores` are honoured for the same reason.
- Field 4 of `/proc/loadavg` is `runnable/total` processes: an instantaneous
  count of busy threads, where a load average is a one-minute mean. The
  recompile queue admits work against it.
- **Any change to `tune` in `_recompile/recipes.nix` rebuilds every package
  it touches** (thousands, all finished). Change recipes only for the
  packages that need it, and prove it by diffing each host's
  `config.nixmass.recompile.manifestText` before and after.
- `-march` in NIX_CFLAGS_COMPILE reaches every compiler call, including
  `clang -target bpf`, which rejects it. `CCC_OVERRIDE_OPTIONS` (read by
  the clang driver only) can rewrite it to `-Xarch_x86_64 -march`; libclang
  users (bindgen) never read it and need BINDGEN_EXTRA_CLANG_ARGS fixed.
- The cc wrapper puts NIX_CFLAGS_COMPILE **after** the package's own
  arguments, so our `-march` beats a package's per-file `-march` (Qt's
  runtime-dispatch code); NIX_CFLAGS_COMPILE_BEFORE goes in front.
- Linux 7.3 restricts AF_ALG (`/proc/sys/crypto/af_alg_restrict`, default
  1): unprivileged processes, build users included, get a short allowlist,
  so test suites that use kernel crypto (openssl afalg, iwd/ell) fail here.
- **Qt 6.11 cannot detect CPUID leaf 7 subleaf 1 features** (CMPCCXADD,
  AVX-IFMA, ...): QtCore built with them refuses to start ("Incompatible
  processor") on CPUs that have them. `-march=arrowlake-s` is right for the
  265K (CPUID shows all of it; `/proc/cpuinfo` lists none of these). The
  cc wrapper strips `-march=native`; ask the unwrapped gcc for it.
- A root `nix-store --realise` can hang for hours on a substituter
  connection left in CLOSE-WAIT (`ss -tni` shows `lastrcv`); stop and rerun.
- `pathExists` is true for a dir a failed build left: use `--check-validity`.
- libvirt's `secrets-encryption-key` is a TPM-sealed systemd credential made
  once; if the TPM no longer accepts it (horses: written at install, refused
  since) libvirtd fails CREDENTIALS. No secrets yet: delete it, restart.
- `bin/nx --src` is a snapshot. Edit a file and the old store path still
  holds the old text, so `nix build --expr` with `path:$SRC` silently
  rebuilds the same thing: re-run `nx --src` after every edit.
- `nixosConfigurations.<host>.extendModules` overrides an option a host file
  already sets only with `lib.mkForce`; useful for building one feature's
  script several ways without touching the repository.
- **`claudeLib.mkClaude` hardcodes `pkgs.claude-code`.** claude-nix builds
  its lib from its own `pkgs` (ours, through `inputs.nixpkgs.follows`), so
  there is no way to hand it a different Claude: wrapping another package
  means writing the four-line `writeShellApplication` yourself. `mkPlugin`
  has no `version`/`author` argument either, which is the only thing
  `claude plugin validate` complains about.
- **Claude Code's `lspServers` entries are strict objects** (`command` and
  `extensionToLanguage` required, keys with the leading dot; `args`, `env`,
  timeouts optional) and an unknown key stops the whole plugin loading.
  `extensionToLanguage` is the only selector, so a script without an
  extension — every file in `bin/` — gets no language server at all.
- A feature's script is baked into the system closure, so editing
  `features/*.nix` changes nothing on a running machine until it is rebuilt.
  To test a script's logic without switching, build just that package
  (`nix build --impure --expr` selecting it out of
  `nixosConfigurations.<host>.config.environment.systemPackages`) and run it
  with the environment overrides in its header. Building it also runs
  `writeShellApplication`'s shellcheck, which `nix flake check` does not.

- KDE global shortcuts: kglobalacceld ignores a `share/kglobalaccel` file with
  `NoDisplay=true`, reads no system-wide default, and deletes user entries
  that equal the default (so they cannot serve as a "done" marker).
- niri refuses software renderers on a TTY: in a VM, nest it in cage
  (`tests/clipboard.nix`). `pgrep -f` in a test script matches itself.

## Open

Nothing is in progress. Not started, and only if the user asks:

- `aaa` today (CachyOS) still has the old Windows partitions on disk
  (`nvme0n1p3`-`p5`, about 98 GB); `install.sh aaa` now erases the whole
  drive. The installer's `kind = "partition"` target is no longer used by
  any host and no longer covered by `test-install`.
- Windows VM: create one and walk `nixmass-winapp setup`; confirm the
  QuickBooks path; decide whether `ILoveYou` should use `runOn = "horses"`.
- `horses`: compare the Optane's firmware (E201HPS2) with Intel's last 905P
  release. Optional: AV1/VP9 video decode on the idle Arrow Lake iGPU
  (the 1070 Ti has no AV1); not done, it needs testing at the desk.
- Run the installer on a real machine; then prune `STARTUP.md`'s untested
  list with what was seen.
- `markov`: set `nixmass.mirror.drives` to the real device names after its
  install (the installer prints the reminder).
- `nixmass-recompile apply` and a full-size swap.
- `aaa` also runs the queue (`STARTUP.md` section 5) and still has
  `jobs = 1`, `load = 0`. Give it the same treatment once someone is on it
  and can read `nproc` off the machine; its thread count is not recorded.
- A VM test that carries the installer through `nixos-install` and a first
  boot (needs a host small enough to build without the CachyOS kernel).
- Home Manager, darwin: structure planned in `NixMass/CLAUDE.md`, nothing
  written.

## Work log

Newest first. One entry per task: what changed, how it was verified, where
it ended up.

- **2026-12-15, how nix builds, reviewed (session on `horses`).** One shared
  nixpkgs instance (`NixMass/modules/nixpkgs.nix`) instead of one per host:
  evaluating `horses` 17.3 -> 12.9 s, `nix flake check` 12.6 -> 9 s. The
  installer embeds only `flake.nix`, `.tack` and `modules`, so documents no
  longer rebuild it or rerun `test-install`. `bin/check --build` is one
  `nix build` for all hosts. The four toplevels and the other three VM tests
  keep their derivation paths; `test-install` and `bin/check` PASS;
  `--build` only dry-run. The edits were aider's (3 tasks, 2.5 min; layout
  corrected by hand); delegating is now the default in `CLAUDE.md`.
  Not changed, unmeasured: `max-jobs = auto` with `cores = 0` on `horses`
  (up to 20 builds of 20 threads). NixMass `6d022e75`, pushed
  (rebased onto the laptop's `6ecb24b2`; derivations compared again).

- **2026-12-15, nobody could log in to `ILoveYou` (session on `horses`).**
  Cause in Traps (userborn); reproduced in a VM, not read off the laptop.
  `rust-userland` drops the stubs before userborn runs; new `test-login`
  (lockout, repair, recovery, kept passwords, fresh install, real greeter).
  Recovery: STARTUP.md section 2. Verified: `test-login`, `bin/check` PASS.
  Not verified: on the laptop. Draft came too late. NixMass `6540c499`, pushed.

- **2026-12-15, bigger model, NPU and iGPU, `bin/bench` (session on `horses`).**
  `bench/`: 15 planted bugs, `selftest` ok on all. Solved, one run each:
  Qwen4 without thinking 4, with option hits added 4, thinking capped at
  3,000 tokens 11; aider 8, with that thinking 10; Qwen3.8-Flash-Next (125B,
  IQ3_XXS, 84 GB on disk) 10, at 165 s a case against 62. On the three both
  missed (06, 07, 10), 8,000 tokens of thinking: one each. So `qwen4` stays
  the default; `bin/draft` and `bin/delegate` now think (3,000). `bin/llm`
  serves either model and drafts from the context (`ngram-mod`: 24 -> 53
  tokens/s on edits). NPU: works, runs `bin/lookup` / `option_search` (25,346
  options indexed in 265 s, 26 ms a query). iGPU: can hold the experts, but is
  slower than the CPU (9.9 tokens/s all, 14.5 ten layers, 22.2 none); only a
  fallback for lookup. Bug found in the suite: a DNS outage was scored as a
  wrong answer; now retried, all answers regraded. Not verified: `claude`
  setup (costs quota), repeated runs, other machines. Flash-Next's
  weights were deleted afterwards; `bin/llm fetch flash-next` gets them back.

- **2026-12-15, local model, draft-first (session on `horses`).** Qwen4-35B-A3B
  (Q4_K_M, 35 GB, `~/.local/share/nixdev-llm`) on upstream llama.cpp b13304
  (`nix/llama-cpp.nix`, CUDA 12.9 + Vulkan): `bin/llm`, `bin/draft`, MCP tool
  `draft`, `bin/corpus`; `bin/delegate` moved off the missing LiteLLM harness.
  Verified: 18k-token prompt at 516 tok/s in, 24 out; two drafts (24 and
  46 s; one had the `options` mistake now in Traps); an aider edit in a
  scratch repo (14 s); `mcp` check and `bin/check .` PASS. Not verified:
  unloading when idle, other machines. Not used: the NPU (no driver in
  user space, no sign llama.cpp's preview backend runs this model on it);
  the Intel iGPU failed to load it. No weights tuned.

- **2026-12-14, cursor-clip replaces cliphist on every host.** New feature
  `clipboard` (imported by `niri`, `plasma`), tack pin `cursor-clip` v1.1.0
  (nixpkgs' snapshot has no image thumbnails); `nixmass-clipboard` is gone,
  and with it opening a chosen image in GIMP. Verified: `bin/check` PASS;
  `test-clipboard` (copied picture's pixels on screen after Super+V, Plasma
  twice across a reboot, niri nested in cage). `ILoveYou` was already QWERTY
  (`us`, kanata off): no change. Its full toplevel builds. NixMass `cfaa449e`, pushed; not switched.

- **2026-12-14, `nixmass-tpm-enroll` did not build on `ILoveYou`.** One LUKS
  device makes its `for dev in` loop a single literal word: shellcheck
  SC2043, fatal in `writeShellApplication`, unseen by `nix flake check`.
  Disabled on that line in `luks-tpm.nix`; the script builds for both LUKS
  hosts. NixMass `1ba3898a`, pushed.

- **2026-12-14, Nautilus, PDFs by page count, displays, recompile quirks
  (session on `horses`).** NixMass `d5acb0e2`. `filemanager`: Nautilus
  replaces Dolphin on the niri hosts (`aaa`, `horses`): Sushi, File Roller,
  GNOME Disks, open-in-kitty, FileManager1, file chooser through
  xdg-desktop-portal-gnome (`programs.niri.useNautilus`); Qt programs keep
  the KDE platform theme; Ventoy GTK (one Qt 5 user fewer; OnlyOffice and
  OpenSCAD still need Qt 5). `office`: `nixmass-pdf` is the PDF default,
  OnlyOffice below 20 pages, Okular from 20 or when pdfinfo fails. `niri`:
  `nixmass-displays` (nwg-displays 0.4.4, Mod+Ctrl+P, menu entry) saves
  `~/.config/niri/monitor.kdl`, included after `host.kdl` (niri expands
  `~`, reloads includes live). `recompile`: a `quirks` table in
  `recipes.nix` (tests off for lib2geom, openssl, iwd; qtbase 6 flags in
  NIX_CFLAGS_COMPILE_BEFORE plus `-mno-cmpccxadd -mno-avxifma`); `exclude`
  takes name-major and now defaults tzdata, xen, qtbase-5. Verified:
  `bin/check` PASS; recompile manifests on all hosts differ only in the
  intended entries (plus Dolphin's KDE closure out, Nautilus's in);
  lib2geom, iwd, openssl build; niri config validates; `nixmass-pdf`
  routing tested on 1/19/20/150-page and broken files with the readers
  stubbed; the `horses` toplevel builds with every desktop file and D-Bus
  service present. Not verified: anything in the running session (not
  switched). Then: the user's `apply "path:$HOME/NixMass"` failed (the
  checkout here is `~/Projects/NixDev/NixMass`) and carried on after the
  failed manifest read (`< <(nix eval)` escapes errexit). `apply` now reads
  the manifest into a variable and refuses a `path:` without flake.nix;
  STARTUP.md names both locations. Error paths run with a copy of the tool.
  Second `apply`: ~1,000 "does not depend on" warnings, then it built the
  tuned gdal-minimal (float test failed): `pathExists` saw a dead dir. `apply`
  now asks `nix-store --check-validity`, builds the unswapped system first
  and passes both lists via `applyFrom` (replaces `applyBuilt`), so only
  valid outputs the system holds are swapped; gdal-minimal tests off. Dry
  run: 1,684 replacements, no warning; `bin/check` PASS. The user then ran
  it: 1,647 of 1,650 swapped in, switch done (H). libvirtd fails, see Traps.

- **2026-12-14, recompile failures (session on `horses`).** NixMass
  `d5acb0e2`. First full queue: 3,010 built, 24 failed, 6 h lost to a hung
  substituter connection (Traps). `-march` had reached `clang -target bpf`
  and onnx's CMake arguments; `tune` in `_recompile/recipes.nix` now handles
  both, changing only those recipes. Verified: the manifests of all hosts
  compared, the 7 `horses` recipes build, `bin/check` PASS. After a retry 13
  still failed; their causes are in Traps, fixes in the entry above.

- **2026-12-13, programs on `horses`.** Features `gaming`, `streaming`,
  `creative`, `office`, `passwords`, `dev`, `speech`, `flatpak`, `vscodium`.
  Traps: a feature imported twice needs a module `key`; Vulkan lists the
  iGPU first (`GGML_VK_VISIBLE_DEVICES`). B, `nixmass-transcribe` run.

- **2026-12-13, caches and browser profiles on `horses`' Optane**, linked by
  tmpfiles (commands for the one-time move are in the host file); no
  `~/.zen` link, it would switch Zen to a new profile. `bin/check` PASS.

- **2026-12-13, rebuild warnings and a `horses` review.** NixMass `d5acb0e2`.
  Old channel links removed by tmpfiles, `--no-channel-copy` in the installer
  (untested in a real install); hardware read off the machine.

- **2026-12-13, Claude Code from the flake, NixMass dev shell, bash LSP.**
  Pin `claude-code` in both flakes, `modules/devshell.nix`, `.envrc`, direnv
  in `terminal`. Verified: both checks, shells build and are entered. Not
  verified: the bash LSP attaching.

- **2026-12-13, `recompile` fills the CPU.** `_worker` admits by runnable
  threads (`load`) up to `jobs`; the unit runs at SCHED_IDLE. Verified: run
  by hand on throwaway derivations (56.5 s serial, 6.4 s at 12/20).

- **2026-12-13, QWERTY on `ILoveYou`.** NixMass `65a8e324`: the Yoga no
  longer imports `kanata`; `aaa` and `horses` keep Hands Down Neu.

- **2026-12-13, hardware research, Plasma on `ILoveYou`, QuickBooks
  launcher.** NixMass `65a8e324`. `aaa` whole-drive layout; `ILoveYou` on
  Plasma; MT7925 rule moved to `wifi`; `horses` Optane rules; `windows-vm`
  virtio and `nixmass-winapp`. Verified: `bin/check`, `test-install`, scripts
  build and error paths run. Not verified: anything against Windows.

- **2026-12-13, MCP server, 500-line limit, state inventory.** Workspace:
  `mcp/`, `bin/sizes`, `--json` for `bin/vmtest`. NixMass `3d59d693`: `ssh`
  and `recompile` split into `_ssh/` and `_recompile/`, derivation paths
  identical before and after. Verified: both checks, 13 MCP tests.
- **2026-12-13, workspace tooling.** `bin/vmtest`, `shellcheck`, `shfmt`,
  two skills, and this file. Verified: `bin/check .`, plugin builds.
- **2026-12-13, NixMass `d4d547df` (pushed to `main`).** Install script,
  host-name first password with the TPM-enrol guard, ssh trust table
  replacing the shared key. `test-ssh` and `test-install` pass; flake check
  evaluates. Found and fixed the 4 KiB LUKS alignment problem on `aaa`.
- **2026-12-12, NixMass `5d5a6ef4`.** Four hosts, the feature modules and
  `STARTUP.md`; mirror and `recompile fetch` VM-tested then.
- **2026-12-11.** Workspace created; NixMass reorganised from an earlier flake.
