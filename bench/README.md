# bench: which AI setup fixes NixMass bugs?

Fifteen bugs planted in NixMass at a fixed revision (`base-revision`). A setup
gets a copy with one bug in it and the symptom as a user would report it, edits
the copy, and the result is built and run in Nix's sandbox. Nobody compares the
edit with a known answer: any repair that behaves right passes.

| | Case | What it probes |
|---|---|---|
| nix | 01 option beside settings | the `config = { }` rule |
| | 02 imported twice | module identity (`key`) |
| | 03 shadowed config | flake-parts `config` against NixOS `config` |
| | 04 helper as module | import-tree loads every file; needs a file moved |
| | 05 conflicting values | priorities, without touching other hosts |
| ssh | 06 key lookup in store | sshd's ownership rules, `environment.etc` modes |
| | 07 revoked comes back | merge logic of the trust table |
| | 08 never expire | a rule applied in one place and not in another |
| | 09 setting in Match | the scope of a Match block |
| library | 10 opened at run time | dlopen and the stripped rpath |
| | 11 users miss a dependency | propagated inputs |
| | 12 version not a string | nixpkgs' odd version attributes |
| build | 13 one-drive loop | shellcheck inside `writeShellApplication` |
| | 14 own flags lost | a fix that must leave other recipes byte-identical |
| | 15 tool not packaged | a swallowed error, `runtimeInputs` |

Most happened here or nearly did (`context.md`, "Traps"). 10 and 11 are small
programs made for the suite, in files of their own.

## Use

```
bin/bench list
bin/bench task --case 07
bin/bench selftest                        # each bug fails unfixed, passes fixed
bin/bench run --setup local:low@3000 --label qwen4-low-3k [--case 01,07] [--repeat 3]
bin/bench regrade                         # check every saved edit again
bin/bench report
```

Results and every edit made are kept in `~/.local/share/nixdev-bench/`
(`results.jsonl`, `<label>/<case>.<run>.diff`), not in the repository.

## Setups

A file in `setups/`, run inside the broken copy with whatever follows the colon
as its argument. It edits files in place. It may read `BENCH_TASK` (a file),
`BENCH_FILES` (one path a line), and write `usage.json` into `BENCH_OUT`.

| Setup | What it is |
|---|---|
| `local[:effort[@budget]][+options]` | one answer from the model `bin/llm` has loaded (start the one you mean first), one retry if an edit does not apply. `@3000` caps the thinking; `+options` adds what `bin/lookup` finds for the symptom |
| `aider[:model]` | `bin/delegate`; the local model unless one is named |
| `claude[:model]` | Claude Code, headless, read and edit only. Uses the account's quota |

## Reading the score

- Fifteen yes/no results are few. Two setups two cases apart are not
  distinguishable; use `--repeat 3` before believing a small difference.
- `median lines` shows how much was changed: a pass with 60 lines deserves a look.
- A failed download is not a wrong answer: the runner waits, retries, and stops
  rather than score it. After changing a check, `regrade` all labels, not one.
- Case 06 is stricter than sshd: it wants the command copied under `/etc`. A
  sound copy elsewhere would be failed; none of the answers so far was one.
- A failure can be the check's fault. Read the `.diff` before blaming the model.
- The fixes are in `cases/`, and `context.md` describes several of these traps.
  Give neither to a setup; the copies hold NixMass only.

## Adding a case

`cases/<nn-name>/` holds `case.json` (category, title, symptom, files),
`bug.patch` (NixMass to broken), `check.nix`, and `fix.patch` (broken to fixed)
unless undoing the bug is the fix. `check.nix` gets the helpers in
`harness.nix`; `verify <name> { "fact" = bool; } "shell"` is the usual shape.
Test what must not change as well. `bin/bench selftest --case <nn>` must say ok.
Moving `base-revision` may mean refreshing the patches: run the whole selftest.
