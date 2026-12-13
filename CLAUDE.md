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

- **VCS is jj.** Never run mutating `git` commands (add, commit, checkout,
  stash, reset, rebase). Describe/commit/push only when asked.
- **Run nix through `nx`, never bare `nix` on a local flake.** `nx build .#x`,
  `nx flake check`, `nx eval .#y`, `nx develop`. It exports exactly the files
  jj tracks into the store and points Nix at that, so git is never consulted:
  new files are visible at once, nothing ignored or nested leaks in, and the
  eval cache works. `-r <revset>` evaluates another revision (`nx -r @- build
  .#x`), `-C <repo>` picks the repo (`nx -C NixMass ...` from the workspace
  root). `nx flake lock|update` writes `flake.lock` back into the repo (this
  workspace flake only; NixMass has no `flake.lock`, see tack below).
  Bare `nix` fails in NixMass anyway: its git store is SHA-256, which Nix's
  git fetcher cannot open. Do not convert or re-clone that repo unasked.
  Bare `nix` is fine for things that are not a local flake (`nix search`,
  `nix store`, `nix why-depends`, `nix run nixpkgs#x`).
- **Tools come from the flake.** Need a tool: add it to `nix/devshell.nix`.
  Python tooling goes through `uv`, JS through `bun`. No `pip install`,
  `npm -g`, `nix profile install`, or `nix-env`.
- **Never switch or deploy.** No `nixos-rebuild switch|boot|test`, no
  `darwin-rebuild switch`, no `home-manager switch`, no remote deploys, unless
  asked for that exact action. This machine runs CachyOS, not NixOS: building a
  host here proves it evaluates and builds, nothing more.
- **Do not guess attribute or option names.** Look them up (next section).
- ECC's `git-workflow` guidance does not apply here; jj replaces it. ECC rule
  packs are deliberately not installed (no Nix pack exists, and `common`
  assumes git).

## Looking things up

Cheapest source that can answer, in this order:

1. **This flake's own truth**: `nx eval`, `nx flake show`, or the
   nixd LSP. For "what does host X set option Y to":
   `nx eval .#nixosConfigurations.<host>.config.<option>`.
2. **`mcp__nixos__nix`** (mcp-nixos): packages, NixOS / Home Manager /
   nix-darwin options, Noogle functions, wiki, nix.dev, FlakeHub, binary cache
   status. `mcp__nixos__nix_versions` for the nixpkgs commit of an old version.
   `action="flake-inputs"` reads the source of a locked input.
3. **`nix-locate <path>`**: which package ships a file or binary.
4. **`rg` / `fd` / `ast-grep`** in the repo, or in an input's source
   (`nix flake metadata --json | jq '.locks'`, then the store path).
5. **Exa web search** for upstream docs, issues and changelogs of non-nixpkgs
   inputs (flake-parts, import-tree, nix-wrapper-modules, niri, noctalia).

## Verifying

- `bin/check` checks NixMass; `bin/check .` checks this workspace flake;
  `--build` also builds every `nixosConfigurations.<host>` toplevel.
- One host: `nx build --no-link .#nixosConfigurations.<host>.config.system.build.toplevel`
- One wrapped package: `nx build --no-link .#packages.x86_64-linux.<name>`
- Baseline on 2026-12-11: `nix flake check` passes for x86_64-linux
  (evaluation only; the host toplevel has not been built here). statix reports
  only style warnings (`repeated_keys`, one `manual_inherit_from`).
- "It evaluates" and "it builds" are different claims; say which one was run.
- The `nix-closure-diff` skill shows what a change did to a closure.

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

## NixMass as it is today

- `STARTUP.md` (repo root): the user's install guide, from pre-wipe exports
  to first boot and the recompile workflow. Keep it in step when a command,
  host name or install step changes.
- `flake.nix`: flake-parts + `import-tree ./modules`. **Every `.nix` file under
  `modules/` is a flake-parts module and is loaded automatically.** There is no
  import list to update; a file that exists is live. A non-module `.nix` file
  under `modules/` breaks evaluation (prefix it with `_` to make import-tree
  skip it). Data files like `noctalia.json` are fine.
- `modules/parts.nix`: the `systems` list (x86_64/aarch64, linux/darwin).
- `modules/features/<name>.nix`: defines `flake.nixosModules.<name>` and, where
  the feature wraps a program, `perSystem.packages.my<Name>` built with
  `inputs.wrapper-modules` (niri, noctalia) so the config is baked into the
  package rather than written to `$HOME`.
- **Inputs are pinned with tack, not flake.lock.** `flake.nix` has no `inputs`
  block; it imports `.tack/`. Add or change an input in `.tack/pins.toml`
  (`tack add <name> <url> --follows nixpkgs`), then `tack update <name>`.
  `nix flake update|lock` and `--override-input` do nothing. Never hand-edit
  `.tack/default.nix` or `.tack/pins.lock.json`. `tack update` with no name
  moves every pin, nixpkgs included: only do that when asked.
- Hosts (each `modules/hosts/<Dir>/{default,configuration,hardware}.nix`):
  | Dir | `nixosConfigurations` | Machine | Desktop | Disk |
  |---|---|---|---|---|
  | `LenovoYoga2019` | `ILoveYou` | Yoga C940-14IIL, i7-1065G7 (Ice Lake), 16 GB, P31 Gold 2 TB | niri + noctalia | LUKS, TPM unlock, restic |
  | `Framework13` | `aaa` | Ryzen AI 9 HX 370, 80 GB, 990 PRO 4 TB | niri + noctalia | LUKS, TPM unlock, restic |
  | `LenovoT480` | `markov` | i5 8th gen, 16 GB, MT7925 Wi-Fi | Plasma (or `gnome`) | btrfs RAID 1 (one-drive install allowed), unencrypted |
  | `IntelUltra7PC` | `horses` | Ultra 7 265K, GTX 1070 Ti, Optane 905P + 990 PRO 2 TB | niri + noctalia | `/nix` + swap on the Optane, `/` on the 990 PRO |

  The `nixosConfigurations` name is also `networking.hostName` and the name
  the machines reach each other by (`ssh horses`). Directories keep the
  hardware name.

  Hardware, as told by the user unless marked otherwise:
  | Host | CPU | RAM | Storage | Wi-Fi | Notes |
  |---|---|---|---|---|---|
  | `ILoveYou` | i7-1065G7, Ice Lake, AVX-512 (v4 kernel) | 16 GB | SK hynix P31 Gold 2 TB | soldered; assumed Intel AX201, not read from the machine | Yoga C940, 14 inch |
  | `aaa` | Ryzen AI 9 HX 370, Zen 5, AVX-512 (v4 kernel) | 80 GB | Samsung 990 PRO 4 TB, firmware 8B2QJXD7 (latest), 512-byte LBA only; PS3 6.9 ms, PS4 22.3 ms round trip, APST capped at 8 ms | Qualcomm WCN785x (measured) | Framework 13; has a Windows partition |
  | `markov` | 8th-gen i5 vPro, no AVX-512 (v3 kernel) | 16 GB | two drives in a btrfs RAID 1 mirror, sizes need not match; the host file assumes one `sd*` and one `nvme*`, user describes both as NVMe (main bay plus short M.2 in the WWAN slot): fix `nixmass.mirror.drives` keys at install | MediaTek MT7925, swapped in (`mt7925e`; power save off) | ThinkPad T480 |
  | `horses` | Ultra 7 265K, Arrow Lake, no AVX-512 (v3 kernel) | not recorded | Optane 905P 280 GB (`/nix`, swap) + Samsung 990 PRO 2 TB (ESP, `/`; APST off) | not recorded | GTX 1070 Ti; builds `markov`'s tuned packages (`buildFor`) |

  The host picks features by listing `self.nixosModules.<feature>` in
  `imports`. Only the Yoga's `hardware.nix` came from a real install; the
  others find file systems by label and are unverified on hardware.
- Features, by group. System: `base`, `kernel-cachyos` (CachyOS LTO kernel,
  x86-64-v3, v4 on the Framework; scx_lavd), `tuning` (port of
  cachyos-settings), `fastboot`, `rust-userland` (nixos-init, userborn, etc
  overlay, sudo-rs, uutils), `minimal`, `recompile` (per-package CPU-time
  table; every compiled package reachable from the system's package lists,
  about 1,200 on `markov`, gets a `-march=<arch>` recipe, built one at a time
  by `nixmass-recompile run` and swapped in by `apply` through
  `system.replaceDependencies`. Each host has its own arch: `aaa` znver5,
  `ILoveYou` icelake-client, `markov` skylake, `horses` arrowlake-s.
  `buildFor` compiles another host's set (`horses` for `markov`, `aaa` for
  `ILoveYou`; `horses` cannot build the two AVX-512 sets), `keepFor` only
  stores it (`horses` keeps everyone's). `where` shows who holds what,
  `fetch` copies missing packages over ssh with a picker, `clean` drops stale
  ones. `fetch`/`where`/`clean` VM-tested; swap-in tested on a minimal system
  with three packages; `apply` itself and a full-size swap are untested). Boot chain and data: `secureboot`
  (lanzaboote; imports `fingerprint`), `luks-tpm`, `fingerprint` (fprintd +
  TPM-sealed keyring secret), `mirror` (btrfs RAID 1, an ESP per drive,
  desktop warning while not whole; installs on one drive; `autoAdopt` erases
  the one spare internal drive without asking and makes it the mirror; an
  initrd service allows a one-drive boot after 15 s. VM-tested on a non-root
  mount; booting the root file system from one drive is untested), `backup` (restic). Hardware: `laptop` (lid, hibernate, idle timers;
  imports `power`), `power` (TuneD + tuned-ppd), `wifi` (iwd + NetworkManager),
  `brightness` (wluma, niri hosts only), `audio`, `nvidia-legacy` (580 branch),
  `ssh` (sshd, shared key plus a one-time code the target shows on its own
  screen, `nixmass.ssh.screenCode`, VM-tested on the console path; one shared key pair, `ssh.pub` + age-encrypted
  `ssh.age` next to the feature, `nixmass-ssh-init` / `sudo
  nixmass-ssh-unlock`; mDNS names), `windows-vm` (libvirt/KVM + swtpm,
  `sudo nixmass-windows-vm <iso>`; untested on hardware).
  Desktop: `theme`, `greeter` (greetd + tuigreet), `niri`, `noctalia`,
  `plasma`, `gnome` (brings GDM; never with `greeter`), `browsers` (Zen +
  Helium), `terminal`, `neovim`, `filemanager`, `downloads`.
  NixOS options live under `nixmass.*`.
- **niri's config is raw KDL** in `features/niri.nix` (`"config.kdl".content`),
  ported from the CachyOS laptop's `~/.config/niri`. The same package serves
  every host; per-machine outputs go in `environment.etc."niri/host.kdl"`,
  which the config includes if present. Check edits without building:
  `nix eval --raw path:$(nx --src)#packages.x86_64-linux.myNiri.configuration.'"config.kdl"'.content > f.kdl && niri validate -c f.kdl`.
  `features/kanata.nix` + `kanata.kbd` is the keyboard layout (Hands Down Neu,
  QWERTY positions under modifiers): niri binds are written for QWERTY
  positions. `packages.present` (`nixmass-present`, Mod+P) is the mirror toggle.
- **Theme is a flake-level setting, not a host one.** `modules/theme.nix`
  declares flake-parts options `nixmass.palettes.<name>`, `nixmass.palette`
  (the name in use) and `nixmass.fonts`; `modules/palettes/<name>.nix` holds
  one palette each. Features read `config.nixmass.theme` from the flake-parts
  `config` (bind it in a `let` outside the NixOS module, whose own `config`
  shadows it). Never write a literal colour or font family in a feature.
- Plaintext secrets never enter the flake. Machine-local files under
  `/etc/nixmass/` (`wifi.txt`, `restic-repo`, `restic-password`) and
  `/var/lib/sbctl` are read at runtime. The one encrypted exception is
  `modules/features/wifi.age` (age, passphrase mode): every known Wi-Fi
  network, written by `sudo nixmass-wifi-export` (`packages.wifi-export`) and
  installed into `/var/lib/iwd` by `sudo nixmass-wifi-unlock` once per machine.
  It is absent until the user creates and commits it.
  `nixmass-passphrase [n]` (`packages.passphrase`, `features/passphrase.nix`)
  prints a random passphrase for these bundles from Spanish, French, Italian,
  Portuguese, Romanian and English words, accents removed (about 13.5 bits a
  word).
- `modules/users/plswork.nix`: `flake.nixosModules.user-plswork`.
- This machine's Nix daemon has `max-jobs = 1`. Never run two `nix build`s at
  once here: they deadlock waiting on each other. Evaluations are fine.
- The CachyOS kernel is only substituted if `cache.lantian.pub` is a trusted
  substituter. On this CachyOS machine it is not, so building a host here
  compiles the kernel (about half an hour).
- Only NixOS so far. No Home Manager, no darwin, no secrets.

## Structure to grow into

Follow these when adding to NixMass, so new systems slot in without reshuffling.
They extend the existing pattern; they are not yet implemented.

```
modules/
  parts.nix                    systems, shared perSystem defaults
  features/<name>.nix          one concern per file; may define several classes
  hosts/<Host>/default.nix     the flake.<class>Configurations.<host> entry
  hosts/<Host>/configuration.nix, hardware.nix
  users/<user>.nix             user account + their feature selection
  lib/<name>.nix               helpers exposed as flake.lib.<name>
```

- **One feature file owns one concern across module classes.** If `terminal`
  needs a NixOS part and a darwin part, both go in `features/terminal.nix` as
  `flake.nixosModules.terminal` and `flake.darwinModules.terminal`
  (later `flake.homeModules.terminal`). A host of any class imports
  `self.<class>Modules.<feature>` by the same name.
- **Features are self-contained and opt-in by import.** A feature must not
  assume another feature is present; if it needs one, it imports it.
- **Hosts hold only what is unique to that machine**: hardware, hostname,
  stateVersion, the feature list. Anything a second host would copy becomes a
  feature first.
- **Name outputs after the host**, not `myMachine`: the directory name, the
  `nixosConfigurations` attr and `networking.hostName` should agree.
- **Per-system packages stay in `perSystem`** and are referenced via
  `self.packages.${pkgs.stdenv.hostPlatform.system}` from modules, as niri does.
- New input: add it to `.tack/pins.toml` with `follows.nixpkgs = "nixpkgs"`
  unless there is a stated reason not to.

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
