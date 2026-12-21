# Context

What has been done in this workspace, where things stand, and how to work
here. Written for Claude at the start of a session; kept under 500 lines.

**Update this file at the end of every task**: add a work-log entry, move
items in or out of "Open", and record any new trap. Rules live in `CLAUDE.md`
and `NixMass/CLAUDE.md`; this file is state and know-how, not rules. When the
two disagree, the code and the rule books win and this file gets fixed.

Last updated: 2026-12-23.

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
| `windows-vm` launcher (`nixmass-winapp`, RemoteApp, `runOn`) | done 2026-12-13, repaired 2026-12-16 | H on `ILoveYou` (QuickBooks opens, closing sleeps, reopening wakes); `runOn` untested |
| `winboat` (WinBoat + rootless Podman, `nixmass-winboat`) | done 2026-12-20 | H on `ILoveYou` with Podman from the store: install from Tiny11, open/close/shutdown six times with Character Map, WinBoat's window sees it. Not switched; QuickBooks not installed in it |
| `googledrive` (rclone mount, `nixmass-gdrive`, menu entry) | done 2026-12-16, entry 2026-12-20 | H (signed in and mounted) |
| `googledrive.copies` (QuickBooks folder to the Drive) | done 2026-12-21 | V (`test-googledrive`); H once by hand, from the store; timer not yet switched on |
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
  Windows login lives in the user's keyring. On 2026-12-20 the user asked
  for WinBoat on `ILoveYou`: feature `winboat`, from nixpkgs (no new pin).
  WinBoat 0.9.2 cannot start one program from a command or an icon, so
  `nixmass-winboat` does that on WinBoat's container; `windows-vm` stays for
  the other hosts; `ILoveYou` dropped it once QuickBooks worked in WinBoat.
  Podman rootless, not Docker: no root-equivalent group.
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

- Nix's `path:` does not follow a symlink to a flake: use the real directory.
- Qt's SVG reader (Plasma wallpapers) draws `oklab()` colours black: in
  Typst write mixed colours as `rgb(color.mix(space: rgb, ..).to-hex())`.
- Dolphin 26.08 takes a key for a service menu only from the user's
  `dolphinui.rc` (`servicemenu_<file>::<action>`); `version="1"` in it makes
  Dolphin keep its own menus and read only the keys.
- KDE global shortcuts: kglobalacceld ignores a `share/kglobalaccel` file with
  `NoDisplay=true`, reads no system-wide default, and deletes user entries
  that equal the default (so they cannot serve as a "done" marker).
- Desktop Windows uses two CPU sockets at most, and libvirt makes every vCPU a
  socket unless told: give a topology. A VM that slept keeps its address after
  the DHCP lease is gone: ask the guest agent (`domifaddr --source agent`).
- Windows may refuse to start a program from W: ("no recognized file system").
- WinBoat/dockur (met on `ILoveYou`): FreeRDP 3.31 sometimes hangs on a
  connection Windows has closed (socket in CLOSE-WAIT, SIGTERM ignored), so
  the launcher watches the guest's `/rdp/status` and kills it. `podman start`
  leaves `rootlessport` running with every inherited fd: close a lock fd
  first (`9>&-`). Windows does not reconnect a remembered drive letter in a
  new RDP session: `net use` each time. The share is not reachable in the
  first seconds after boot: never name a script on it as the RemoteApp
  program. A second RDP login as the same user takes over the first one's
  session: no probing while the user is in Windows. The container's clock is UTC and
  Windows reads it as local time: mount `/etc/localtime`. Rootless Podman
  runs from the store on a NixOS host that has subuids, before any switch.
  `--device <directory>` is frozen into the device files there at creation,
  and the container never starts again once one is unplugged: bind the
  directory as a volume.
- The shell's directory may be `~/NixMass`, the symlink: `cd ..` from there
  is `~`, not the workspace. A config file for fastfetch must name its modules.
- Plasma puts `~/.config/kdedefaults` before `/etc/xdg`: a default there for
  anything a global theme sets (ksplashrc, kwinrc, kdeglobals) is never seen.
- KWin scripts: the fields of `window.frameGeometry` cannot be set and there
  is no `Qt.rect`; assign a new `{x, y, width, height}`. Test one live with
  `qdbus org.kde.KWin /Scripting loadScript <file> <name>`, then `run`.
- Windows signs an only, passwordless account in on its console at boot, and
  a passwordless RDP login is then a second session (refused, or thrown out
  a minute later): deny it "log on locally". Test a change to Windows' login
  across a restart. QMP (`port 7149`) `screendump` shows the console.
- FreeRDP without `/multimon` gives Windows one screen, the one it thinks the
  pointer is on: beyond it nothing is drawn or clicked. KWin's `_NET_WORKAREA`
  is wrong with two scales (patched out, `_winboat/freerdp-workarea.patch`).
  Reconnect only once `/rdp/status` says false, or Windows refuses.
- `podman start` passes on every open fd: close ALL lock fds (8 and 9).
- xdotool on the live Plasma raises a permission dialog; in a nested KWin send
  events with `XSendEvent` (pointer does not move there).
- FreeRDP 3.34 drops window sizes Windows sends within 1 s of the last: never
  resize a RemoteApp window twice in a second. Windows caches the listing of
  the share: files made on Linux are seen through a FileSystemWatcher only,
  under a new name each. `/rdp/status` answers 500 when nobody is signed in.
- A screen to test on: `kwin_wayland --virtual --xwayland` in its own
  `dbus-run-session`, `kscreen-doctor addCustomMode` for 1080p; FreeRDP aborts
  on its 0 mm size (preload `XRRGetMonitors`).
- polkit's "Not Authorized" for a program of the active user: read its
  `/proc/<pid>/cgroup`. `0::/` means something moved it out of the session
  (ananicy-cpp's `cgroup_realtime_workaround` did that to KWin).
- Plasma scripting: reading `height` (or any look) of a panel whose screen is
  unplugged crashes plasmashell 6.8.4; check `p.screen < screenCount` first.
- The external screen's preferred mode, 3440x1440@49.99, was not in use
  (probably KWin passing over modes below 50 Hz; not checked). `kscreen-doctor` setting mode and positions also
  swapped the screens' priorities: give `output.<x>.priority.<n>` as well.
- The kernel has one console for all screens, as large as the smallest, in the
  upper left corner of the others. A changed scale shows a Wayland client's old
  picture in that corner until it redraws.
- Test shells have `DISPLAY` set, for which plymouthd ignores udev: `env -u`.
- niri refuses software renderers on a TTY: in a VM, nest it in cage
  (`tests/clipboard.nix`). `pgrep -f` in a test script matches itself.

## Open

Nothing is in progress. Not started, and only if the user asks:

- `aaa` today (CachyOS) still has the old Windows partitions on disk
  (`nvme0n1p3`-`p5`, about 98 GB); `install.sh aaa` now erases the whole
  drive. The installer's `kind = "partition"` target is no longer used by
  any host and no longer covered by `test-install`.
- `ILoveYou`: test both cameras with the covers open. The external one reset
  itself three times when plugged in (`-71` in the kernel log).
- `ILoveYou`: unlock the lock screen with a finger, with and without suspend; use the fingerprint for a few days
  (cancel a prompt, suspend, battery) and read `journalctl -b -u fprintd |
  grep died`: it should be empty.
- `ILoveYou`: after the switch, look at boot splash, greeter and loading
  screen in a row, lid open with the monitor; click QuickBooks' icon while it
  is closed, open and minimised; the old VM's image (`/var/lib/libvirt/images/`) is the
  user's to delete.
- `ILoveYou`: after the switch, close QuickBooks and see `nixmass-gdrive
  status` report the copy. `_windows-vm/winapp.nix` still lacks `/multimon`.
- After the 2026-12-20 pin move: noctalia 5 on `aaa` and `horses` is
  unseen (bar layout, lock, the niri binds); every host's tuned packages
  are stale and the recompile queue starts over; the other hosts' kernels.
- `_windows-vm/winapp.nix`: "No virtual machine" still says `sudo`; it refuses sudo.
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

Newest first, one entry per task: what changed, how verified, where it is.

- **2026-12-23, startup screens off-centre, QuickBooks' icon (on `ILoveYou`).**
  Greeter in cage + foot on one screen (`oneScreen`); the spark's middle asked
  for at every picture; `nixmass-panel` waits for the loading screen. New
  `test-startup` PASS (login box was 18% high before; old spark script fails
  the late-screen case), `test-splash`, `test-login` PASS. Lost clicks of Dec 22
  were the leaked lock, already fixed in generation 49; now no podman call gets
  a lock, a dead launcher's lock is replaced, a click raises the window. Main
  window transparent until placed. Tried with stand-ins (nested KWin, fake
  podman), not with QuickBooks, which was in use. `bin/check` PASS, host
  builds. No draft (model does not fit). Not switched. NixMass `ac0c4070`.

- **2026-12-21, QuickBooks on two screens, copy to Google Drive (on
  `ILoveYou`).** Windows only knew the laptop's screen, so on the external one
  QuickBooks stopped short and its X was cut off: `/multimon`, FreeRDP patch,
  reconnect when screens change, `pages.js` keeps a maximised window off the
  task bar. Also: after a cold start Podman held the program's lock, so later
  clicks did nothing. Old and new launcher compared with the real Windows in a
  nested two-screen KWin; X clicked, closes. Once a repaint ghost after a move,
  not in six more. `googledrive.copies`: `test-googledrive` PASS; run by
  hand it waited for the open QuickBooks, then sent; checksums agree. `bin/check` PASS, host builds.
  No draft (model does not fit). Not switched. NixMass `ac0c4070`.

- **2026-12-21, second screen, printer, cameras (on `ILoveYou`).** External
  Samsung ran at 2560x1440, now 3440x1440@50 (its only native mode over this
  link; saved by KWin, not in the flake). Task bar and picture on every
  screen: `panelOnEveryScreen`, `nixmass-screens.target`; `test-screens` PASS,
  scripts run on the live desktop. Feature `printer` (M2020): one page sent,
  job done, paper not seen by me; `test-printer` PASS. Both cameras stream but
  dark (lens covers?). Keyboard and mouse listed and enabled in KWin, key
  presses not tested. `bin/check` PASS, host builds. The splash and lock-screen
  fixes below were already in the running system. No draft (model does not
  fit). Not switched. NixMass `ac0c4070`.

- **2026-12-21, earlier (on `ILoveYou`), all in the running system.** Own
  `XDG_CONFIG_DIRS` for `plasma-ksplash`; ananicy-cpp's workaround off
  (fingerprint at the lock screen); the wallpaper service checks Plasma's file.

- **2026-12-21, WinBoat:** lost clicks, resizing, buttons 48x27. My tests once
  took over the user's open QuickBooks: ask first.

- **2026-12-20, fingerprint driver reviewed (on `ILoveYou`).** Six fixes
  vendored; not taken: PR 76's reopen after resume, 67, 73 (`cb062dca`).
- **2026-12-20, Windows would not start; no Windows password; windows open
  left/right (on `ILoveYou`).** USB as a volume and `renew`; `run.ps1` removes
  the password and denies console sign-in; KWin script `nixmass-pages`.

- **2026-12-20, looks (on `ILoveYou`):** task bar pins and lock screen
  (`373c2457`), `wallpaper` in Typst (`eb2c14cb`; tracing the photo was
  rejected), `splash`, palette `robot`, fastfetch robot (`879e587c`).

- **2026-12-20, WinBoat for QuickBooks on `ILoveYou`.** New feature `winboat`;
  Tiny11 installed, QuickBooks installed by the user. Then the pin moved:
  nixpkgs 23bf328 (2026-12-16), noctalia 4 -> 5 (never run). NixMass `879e587c`.

- **2026-12-16:** `windows-vm` launcher repaired on the real VM, feature
  `googledrive` (`6d022e75`). **2026-12-15:** feature `dolphin` (`70ae485f`).

- **2026-12-15, local model and `bin/bench` (on `horses`).** `bin/llm`,
  `bin/draft`, `bin/corpus`, `bin/delegate` on Qwen4; thinking capped at
  3,000 tokens scores 11 of 15; Flash-Next no better, deleted.

- **2026-12-14 and before:** `clipboard` (cursor-clip from its own pin,
  `test-clipboard`; NixMass `cfaa449e`), `filemanager`, `nixmass-pdf`,
  `nixmass-displays`, recompile `quirks`, `apply` run by the user on `horses`
  (1,647 of 1,650 swapped in, H); Plasma on `ILoveYou`, `aaa` whole-drive.
