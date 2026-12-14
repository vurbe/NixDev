# Context

What has been done in this workspace, where things stand, and how to work
here. Written for Claude at the start of a session; kept under 500 lines.

**Update this file at the end of every task**: add a work-log entry, move
items in or out of "Open", and record any new trap. Rules live in `CLAUDE.md`
and `NixMass/CLAUDE.md`; this file is state and know-how, not rules. When the
two disagree, the code and the rule books win and this file gets fixed.

Last updated: 2026-12-14.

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
| Hand a mechanical edit to aider | `bin/delegate "<task>" <file>...` |
| nixpkgs options and packages | the `mcp__nixos__nix` tool |
| NixMass's own shell (standalone) | `cd NixMass` with direnv, or `nx -C NixMass develop` |
| Move Claude Code to the newest release | `cd NixMass && tack update claude-code`, then `bin/nx flake lock` in the workspace |

The same commands are MCP tools on the `nixdev` server (`.mcp.json`, source
in `mcp/`): `nixmass_eval`, `nixmass_hosts`, `check`, `vmtest_list`,
`vmtest_run`, `module_sizes`, `context_read`. Prefer them when available:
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
| First password = host name | done 2026-12-13 | E; TPM-enrol guard untested on a machine |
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

- A `flake.nixosModules.<x>` imported by two features fails with "option
  already declared": flake-parts gives it no `key`. Give the feature one
  (`{ key = "nixmass-feature-<x>"; imports = [ module ]; }`, as `vscodium`
  and `flatpak` do).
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

- **2026-12-14, recompile failures (session on `horses`).** First full queue
  on `horses` finished: 3,010 built, 24 failed. It had hung 6 h on one
  `nix-store` whose connection to `cache.lantian.pub` sat in CLOSE-WAIT
  (Nix's stalled-download timeout did not fire); `stop --now` + `run`
  cleared it. The failures' logs showed a bug of ours: `-march` in
  NIX_CFLAGS_COMPILE reached `clang -target bpf` (systemd, NetworkManager,
  v4l-utils, scx, ananicy-cpp), and onnx turns its `env` into CMake
  arguments that are split at spaces. NixMass `d5acb0e2`:
  `_recompile/recipes.nix` `tune` now gives BPF builds (libbpf/bpftools in
  inputs, or `BPF_CLANG`) `CCC_OVERRIDE_OPTIONS` that rewrites `-march`
  into `-Xarch_x86_64 -march`, plus the same rewrite of
  `BINDGEN_EXTRA_CLANG_ARGS` in `preBuild` when the bindgen hook is there;
  onnx-like builds get a space-free flag. Every other recipe is
  byte-identical. Verified: manifests of all four hosts compared before and
  after: same entries, only those 7 recipes changed (iproute2 as a
  harmless extra: links libbpf, compiles with GCC); all 7 `horses` recipes
  build; `bin/check` PASS. Not done: the remaining failures (qtbase 5/6
  AVX-512 under GCC 15, lib2geom/iwd/tzdata tests, xen firmware, openssl
  unknown); the systemd `CPUAccounting=` warning; nothing switched.
  After a switch and retry: 24 -> 13 failed; their causes (AF_ALG, Qt,
  tzdata, xen, float tests) are in Traps, fixes in the entry above.

- **2026-12-13, programs on `horses`.** Features `gaming`, `streaming`,
  `creative`, `office`, `passwords`, `dev`, `speech`, `flatpak`, `vscodium`.
  Traps: a feature imported twice needs a module `key`; Vulkan lists the
  iGPU first (`GGML_VK_VISIBLE_DEVICES`). B, `nixmass-transcribe` run.

- **2026-12-13, caches and browser profiles on `horses`' Optane.** Host
  file: tmpfiles make `/nix/fast/plswork/{cache,zen,helium}` and link
  `~/.cache`, `~/.config/zen`, `~/.config/net.imput.helium` to them (`L`,
  never replacing what exists, so `~/.cache` and Zen's existing profile are
  moved by hand once; commands in the host file). No `~/.zen` link: Zen
  uses the XDG path here and a legacy dir would switch it to a new profile.
  Build dir needed nothing: Nix 2.34's default `build-dir` is
  `/nix/var/nix/builds`, already on the Optane (an earlier claim in this
  session that builds ran in `/tmp` was wrong). Optane is chipset-attached
  (root port `80:1b.0`, `8086:7f44`); CPU ports seen: `00:06.0` x16 GPU,
  `00:01.0` x4 990 PRO, `00:07.x` Thunderbolt; Arrow Lake's Gen4 x4 M.2
  port does not enumerate (empty slot, presumably). Verified: `bin/check`
  PASS; the rules run against a scratch root (links made, existing
  directories left alone). Not switched.

- **2026-12-13, rebuild warnings and a `horses` review (session on
  `horses`).** The user pasted a `nixos-rebuild` log: nodejs deprecation
  warnings and "channels exist, but channels have been disabled".
  nodejs: nixpkgs' `nodejs` is now a symlinkJoin whose passthru forwards
  nearly every attribute (`buildInputs`, even `drvAttrs`) to nodejs-slim with
  a warning; the `recompile` walk (`_recompile/recipes.nix`) read
  `buildInputs` on it. The walk now steps from a nodejs to its nodejs-slim
  (found as `pkgs.nodejs-slim_<major>`, kept only if its path is one of the
  join's `paths`) and reads nothing else from it. Channels: left by
  `nixos-install`'s channel copy; `minimal` now removes root's channel links
  with tmpfiles, and `install.sh` passes `--no-channel-copy`. horses'
  hardware read off the machine: Intel BE200 Wi-Fi (not MT7925), RTL8126
  confirmed, Optane is the 905P add-in card behind the chipset (the CPU x16
  slot holds the GPU), 990 PRO on CPU lanes, 20 threads, 62 GiB; VMD off.
  Host comments, `NixMass/CLAUDE.md`, `STARTUP.md`, `wifi.nix` header fixed.
  Verified: `bin/check` PASS; all four hosts evaluate with no warning
  (`--no-eval-cache`); recompile manifests identical on `horses`, `markov`,
  `aaa`, and on `ILoveYou` a superset (nodejs-slim 22 and 24 themselves
  added, nothing lost); Optane queue settings and APST read back live. Not
  verified: the tmpfiles cleanup (next switch; the pre-switch warning shows
  once more), `--no-channel-copy` in a real install (`test-install` does
  not run `nixos-install`). NixMass `d5acb0e2`.

- **2026-12-13, Claude Code from the flake, NixMass dev shell, bash LSP.**
  NixMass: tack pin `claude-code` (2.1.346) in `features/terminal.nix`;
  `modules/devshell.nix`, `.envrc`, `.gitignore`; `programs.direnv` moved
  into `terminal` (only the Yoga had it). Workspace: input `claude-code` at
  the same rev, `claude-pinned` and the shell's `claude` one wrapper
  (`mkClaude` hardcodes `pkgs.claude-code`), bash LSP in the plugin.
  Verified: `bin/check` PASS for both flakes; hosts evaluate to 2.1.346 with
  direnv on; plugin, `claude-pinned` and both shells build, and `direnv exec`
  enters NixMass's shell. Not verified: the bash LSP attaching; not switched.

- **2026-12-13, `recompile` fills the CPU (session on `horses`).** `_worker`
  admits a package while fewer than `nixmass.recompile.load` threads are
  runnable, capped by `jobs` (`horses`: 20 and 12; defaults 0 and 1);
  in-flight count kept as tally markers. The unit runs at SCHED_IDLE /
  idle IO, since its builds never ran under the daemon's policy. The walk
  moved to `_recompile/recipes.nix` (derivation paths identical). New
  override `NIXMASS_RECOMPILE_STOP`. Verified: `bin/check` PASS; the worker
  run by hand on throwaway derivations (56.5 s serial, 6.4 s at 12/20) and a
  graceful stop with 12 in flight. Also: `jj git init --colocate` in both
  repos on `horses`.

- **2026-12-13, QWERTY on `ILoveYou`.** NixMass `65a8e324`: the Yoga no
  longer imports `kanata` (`markov` never did); `aaa` and `horses` keep Hands
  Down Neu. `kanata.nix`/`kanata.kbd` unchanged apart from the header.
  Verified: `bin/check` passes; `services.kanata.enable` evaluates false on
  `ILoveYou` and `markov`, true on `aaa` and `horses`. Also this session:
  walked the user through installing `horses`; the login is `plswork` /
  `horses`, and the kanata service is `kanata-default` (`systemctl stop`
  gives QWERTY until reboot).

- **2026-12-13, hardware research, Plasma on `ILoveYou`, QuickBooks
  launcher.** NixMass `65a8e324`. `aaa`: whole-drive layout (2 GiB ESP by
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
