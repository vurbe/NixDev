# Context

What has been done in this workspace, where things stand, and how to work
here. Written for Claude at the start of a session; kept under 500 lines.

**Update this file at the end of every task**: add a work-log entry, move
items in or out of "Open", and record any new trap. Rules live in `CLAUDE.md`
and `NixMass/CLAUDE.md`; this file is state and know-how, not rules. When the
two disagree, the code and the rule books win and this file gets fixed.

Last updated: 2026-12-13.

## Where things are

| Path | What | VCS |
|---|---|---|
| `/home/aaa/Projects/NixDev` | tooling workspace: dev shell, plugin, `bin/`, `mcp/` | jj; has a remote `origin`, pushed only when asked |
| `NixMass/` | the project flake (four NixOS hosts) | own jj repo, remote `main` |

This machine runs CachyOS, not NixOS. Nothing built here is ever switched to;
building proves evaluation and build, VM tests prove behaviour, and only the
user's machines prove hardware.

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
| Hand a mechanical edit to aider | `bin/delegate "<task>" <file>...` |
| nixpkgs options and packages | the `mcp__nixos__nix` tool |

The same commands are MCP tools on the `nixdev` server (`.mcp.json`, source
in `mcp/`): `nixmass_eval`, `nixmass_hosts`, `check`, `vmtest_list`,
`vmtest_run`, `module_sizes`, `context_read`. Prefer them when available:
results come back as checked JSON instead of text to parse. `bin/vmtest
--json` and `bin/sizes --json` print the same shapes.

Skills from the nixdev plugin (loaded when `claude` starts inside the direnv
shell): `nixmass-feature` (order of work for a change), `nixos-vm-test`
(writing and debugging tests), `nix-lint`, `nix-closure-diff`; agent
`nix-analyzer`; command `/nixdev:format-nix`. A change to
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
| `install` (`sudo ./install.sh <host>`) | done 2026-12-13 | partitioning V for all hosts (`test-install`); `nixos-install` step untested |
| First password = host name | done 2026-12-13 | E; TPM-enrol guard untested on a machine |
| `ssh` trust table (`nixmass-ssh`) | done 2026-12-13 | V with three VMs (`test-ssh`); mDNS, timer, desktop notification untested |
| `windows-vm` launcher (`nixmass-winapp`, RemoteApp, `runOn`) | done 2026-12-13 | B; usage and no-VM paths run by hand; never met a real Windows |
| `ILoveYou` on Plasma, MT7925 rule in `wifi`, Optane queue rules on `horses` | done 2026-12-13 | E |
| `secureboot`, `luks-tpm`, `fingerprint`, `backup`, `windows-vm`, desktops | in place | E |
| `wifi.age` bundle | tooling exists; the file is absent until the user makes it | E |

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
  not in host files: `markov` and `horses` both have an MT7925.
- **`aaa` has no ath12k suspend hook.** This machine's CachyOS hook fails on
  every suspend since the `ath12k_wifi7` module split and sleep works anyway.
- **VM tests are `legacyPackages`, not `checks`**, so `nix flake check` stays
  an evaluation check that finishes in seconds.

## Traps already met

Environment:

- **Fact-Forcing Gate (ECC hook).** The first Bash call of a session and the
  first Write/Edit of each file are denied until the reply text states: who
  imports or calls the file (for a new document: what it supersedes and
  where it is linked from), that nothing existing does the same job, any
  data schema, and the user's instruction verbatim. A search must have run
  in the same turn and its path must cover the file; only Grep/Glob/LS or a
  shell search (`rg`, `fd`, `ls`) counts, `cat` does not. State the facts,
  then send the same call again. Parallel calls are each denied separately,
  so run the search and state the facts for all of them first.
- `max-jobs = 1`: two nix builds at once wait on each other forever.
  Evaluations are fine in parallel.
- `nx eval` takes one installable.
- Edits made through a shell command are not stopped by the Fact-Forcing
  Gate; state the facts anyway.
- A VM test that already passed is a cache hit and prints nothing.
- `test-install` reruns after any change to NixMass, because the installer
  embeds the flake source. `test-ssh` only reruns when ssh itself changes.
- A command's stderr mixed into a JSON pipe (`2>&1 | jq`) breaks the parse;
  nix writes progress to stderr.
- A first run of `nix build` while an evaluation is using the eval cache
  prints a harmless "SQLite database is busy" line.
- Bare `nix` on `NixMass/` fails (SHA-256 git store); always `nx`.
- The shell's working directory may drift between the two repos; jj
  commands act on whichever repo the directory is in. Use `cd <repo> &&`.

Nix and NixOS:

- Two modules defining the same `legacyPackages` attribute fail evaluation:
  one attribute per test file (`test-<name>`).
- `writeShellApplication` shellchecks at build time. Nix-interpolated names
  trip SC2154, backticks inside single quotes SC2016: `excludeShellChecks`.
- userborn honours `initialPassword` (checked in the pinned nixpkgs).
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

## Open

Nothing is in progress. Not started, and only if the user asks:

- `aaa` today (CachyOS) still has the old Windows partitions on disk
  (`nvme0n1p3`-`p5`, about 98 GB); `install.sh aaa` now erases the whole
  drive. The installer's `kind = "partition"` target is no longer used by
  any host and no longer covered by `test-install`.
- Windows VM: create one and walk `nixmass-winapp setup`; confirm the
  QuickBooks path; decide whether `ILoveYou` should use `runOn = "horses"`.
- `horses`: read the real Wi-Fi/Ethernet/Optane model off the machine
  (`lspci -nn`, `nvme list`) and correct the host files if they differ.
- Run the installer on a real machine; then prune `STARTUP.md`'s untested
  list with what was seen.
- `markov`: set `nixmass.mirror.drives` to the real device names after its
  install (the installer prints the reminder).
- `nixmass-recompile apply` and a full-size swap.
- A VM test that carries the installer through `nixos-install` and a first
  boot (needs a host small enough to build without the CachyOS kernel).
- Home Manager, darwin: structure planned in `NixMass/CLAUDE.md`, nothing
  written.

## Work log

Newest first. One entry per task: what changed, how it was verified, where
it ended up.

- **2026-12-13, QWERTY on `ILoveYou`.** NixMass, not committed: the Yoga no
  longer imports `kanata` (`markov` never did); `aaa` and `horses` keep Hands
  Down Neu. `kanata.nix`/`kanata.kbd` unchanged apart from the header.
  Verified: `bin/check` passes; `services.kanata.enable` evaluates false on
  `ILoveYou` and `markov`, true on `aaa` and `horses`. Also this session:
  walked the user through installing `horses`; the login is `plswork` /
  `horses`, and the kanata service is `kanata-default` (`systemctl stop`
  gives QWERTY until reboot).

- **2026-12-13, hardware research, Plasma on `ILoveYou`, QuickBooks
  launcher.** NixMass, not committed. `aaa`: whole-drive layout (2 GiB ESP by
  label, LUKS in 4 KiB sectors), Wi-Fi notes from this machine. `ILoveYou`:
  niri/brightness/filemanager out, Plasma in, iio sensors, gnome-keyring
  kept. `wifi`: MT7925 power-save rule moved in from `markov`. `horses`:
  Optane queue rules, Bluetooth, board notes. `windows-vm`: virtio disk and
  driver CD at creation, `nixmass-winapp` with menu entries. Verified:
  `bin/check` passes; `test-install` passes after it caught an unaligned
  LUKS partition in the first version of the `aaa` layout; launcher and VM
  script build (shellcheck), usage and no-VM paths run, FreeRDP 3.31 accepts
  `/args-from:stdin`. Not verified: anything against Windows, Plasma on the
  Yoga, the udev rules on real devices; `horses`' Wi-Fi and Ethernet chips
  are from the board's specification.

- **2026-12-13, MCP server, 500-line limit, state inventory.** Workspace:
  `mcp/` (server `nixdev`, seven tools, contracts in TypeScript), `bin/sizes`,
  `--json` for `bin/vmtest`, a size step in `bin/check`, flake package
  `nixdev-mcp` and check `mcp`. NixMass (`3d59d693`, pushed to `main`): `ssh.nix` 588 to 283
  and `recompile.nix` 843 to 429 lines by moving their scripts to `_ssh/` and
  `_recompile/`; environment overrides documented in file headers; rules and
  the state table in `NixMass/CLAUDE.md`. Verified: derivation paths of all four host toplevels, every package
  and `test-ssh` are identical before and after the split (only `install`
  differs, by its embedded source); `test-install` reran and passes; `bin/check`
  passes for both flakes; the `mcp` check passes (`tsc` strict, 13 tests);
  every tool was called on the live server. Not verified: the server being
  picked up by a restarted Claude Code session.
- **2026-12-13, workspace tooling.** Added `bin/vmtest`, `shellcheck` and
  `shfmt` to the dev shell, the `nixos-vm-test` and `nixmass-feature` skills,
  and this file (imported by `CLAUDE.md`). Verified: `bin/check .` passes, the plugin builds with all four skills,
  `bin/vmtest` lists and runs both tests (cache hits) and is shellcheck
  clean. Not verified: the skills loading in a restarted session.
  Committed with the entry above as workspace `main`; not pushed.
- **2026-12-13, NixMass `d4d547df` (pushed to `main`).** Install script,
  host-name first password with the TPM-enrol guard, ssh trust table
  replacing the shared key. `test-ssh` and `test-install` pass; flake check
  evaluates. Found and fixed the 4 KiB LUKS alignment problem on `aaa`.
- **2026-12-13, NixMass `2a7d965f`.** "check bfr clone": the user's commit
  before cloning onto another machine.
- **2026-12-12, NixMass `5d5a6ef4`.** Four hosts, the feature modules and
  `STARTUP.md`; mirror and `recompile fetch` VM-tested then.
- **2026-12-11.** Workspace created (dev shell, plugin, `nx`, `check`,
  `delegate`); NixMass reorganised from the user's earlier flake.
