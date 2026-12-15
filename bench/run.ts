// bench: score an AI setup on 15 bugs planted in NixMass. See bench/README.md.
//
// For each case: copy NixMass at the pinned revision, apply bug.patch, let the
// setup edit that copy, then build check.nix against it. The check exercises
// behaviour in Nix's sandbox; it never compares the edit with a known answer.
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync, appendFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { tmpdir } from "node:os";

type Case = { id: string; category: string; title: string; symptom: string; files: string[] };
type Result = {
  label: string; setup: string; case: string; category: string; run: number;
  pass: boolean; seconds: number; changedLines: number; changedFiles: string[];
  note: string; usage: Record<string, number>; at: string;
};

const here = import.meta.dir;
const root = resolve(here, "..");
const base = readFileSync(join(here, "base-revision"), "utf8").trim();
const data = join(process.env.XDG_DATA_HOME ?? join(process.env.HOME!, ".local/share"), "nixdev-bench");

const sh = (cmd: string[], opt: { cwd?: string; env?: Record<string, string>; timeout?: number; stdin?: string } = {}) => {
  // `timeout` signals its whole process group, so nothing a setup started lingers.
  const full = opt.timeout ? ["timeout", "-k", "10", String(opt.timeout), ...cmd] : cmd;
  const p = Bun.spawnSync(full, {
    cwd: opt.cwd, env: { ...process.env, ...opt.env }, stdout: "pipe", stderr: "pipe",
    stdin: opt.stdin === undefined ? "ignore" : Buffer.from(opt.stdin),
  });
  return { code: p.exitCode ?? 1, out: p.stdout.toString(), err: p.stderr.toString() };
};

const cases: Case[] = readdirSync(join(here, "cases")).sort().map((id) => ({
  id, ...JSON.parse(readFileSync(join(here, "cases", id, "case.json"), "utf8")),
}));

let pristine = "";
const reference = () => {
  if (pristine) return pristine;
  const r = sh([join(root, "bin/nx"), "-C", join(root, "NixMass"), "-r", base, "--src"]);
  if (r.code) throw new Error(`cannot export NixMass ${base}: ${r.err}`);
  return (pristine = r.out.trim());
};

const patch = (dir: string, file: string, reverse = false) => {
  const r = sh(["patch", "-p1", "-E", "--no-backup-if-mismatch", "-s", ...(reverse ? ["-R"] : []), "-i", file], { cwd: dir });
  if (r.code) throw new Error(`${file} does not apply: ${r.out}${r.err}`);
};

const broken = (c: Case) => {
  const dir = mkdtempSync(join(tmpdir(), "nixbench-"));
  cpSync(reference(), dir, { recursive: true });
  sh(["chmod", "-R", "u+w", dir]);
  patch(dir, join(here, "cases", c.id, "bug.patch"));
  return dir;
};

const task = (c: Case) => `${c.symptom.trim()}

Find the cause in this repository and fix it by editing files. Fix the cause,
keep everything else behaving as it does now, and change no more than needed.

Files to look at first: ${c.files.join(", ")}
`;

const check = (c: Case, dir: string) => {
  const expr = `import ${join(here, "harness.nix")} { work = "${dir}"; reference = "${reference()}"; check = ${join(here, "cases", c.id, "check.nix")}; }`;
  const build = () => sh(["nix", "build", "--impure", "--no-link", "-L", "--expr", expr], { timeout: 900 });
  // A download that failed says nothing about the answer: wait, try again, and
  // rather stop than score it.
  const offline = /Could not resolve host|unable to download|Connection (refused|reset|timed out)/;
  let r = build();
  for (let i = 0; i < 5 && r.code && offline.test(r.err); i++) { Bun.sleepSync(30_000); r = build(); }
  if (r.code && offline.test(r.err)) throw new Error(`${c.id}: the network is down, nothing scored`);
  const lines = r.err.split("\n").filter((l) => l.trim() && !/^(warning|evaluating|copying|building)/.test(l.trim()));
  return { pass: r.code === 0, note: r.code === 0 ? "" : lines.slice(-12).join("\n").slice(-1800) };
};

const diffOf = (c: Case, dir: string) => {
  const was = broken(c);
  try {
    return sh(["diff", "-ruN", "-x", ".git", "-x", ".jj", "-x", ".aider*", "-x", ".bench*", was, dir]).out
      .replaceAll(was, "a").replaceAll(dir, "b");
  } finally { rmSync(was, { recursive: true, force: true }); }
};

const one = (c: Case, setup: string, label: string, run: number, timeout: number): Result => {
  const dir = broken(c);
  try {
    const [name, ...arg] = setup.split(":");
    const began = Date.now();
    let fail = "";
    let usage = {};
    if (name === "fix") {
      const own = join(here, "cases", c.id, "fix.patch");
      if (existsSync(own)) patch(dir, own); else patch(dir, join(here, "cases", c.id, "bug.patch"), true);
    } else if (name !== "noop") {
      const out = mkdtempSync(join(tmpdir(), "nixbench-out-"));
      writeFileSync(join(out, "task"), task(c));
      const r = sh([join(here, "setups", name), arg.join(":")], {
        cwd: dir, timeout, env: { BENCH_TASK: join(out, "task"), BENCH_FILES: c.files.join("\n"), BENCH_OUT: out, NIXDEV_ROOT: root },
      });
      if (r.code) fail = `setup exited ${r.code}: ${(r.err || r.out).slice(-600)}`;
      if (existsSync(join(out, "usage.json"))) usage = JSON.parse(readFileSync(join(out, "usage.json"), "utf8"));
      rmSync(out, { recursive: true, force: true });
    }
    const seconds = Math.round((Date.now() - began) / 1000);
    const diff = diffOf(c, dir);
    const verdict = check(c, dir);
    const keep = join(data, label);
    mkdirSync(keep, { recursive: true });
    writeFileSync(join(keep, `${c.id}.${run}.diff`), diff);
    return {
      label, setup, case: c.id, category: c.category, run, pass: verdict.pass, seconds,
      changedLines: diff.split("\n").filter((l) => /^[+-](?![+-]{2} )/.test(l)).length,
      changedFiles: [...diff.matchAll(/^diff .* b\/(.*)$/gm)].map((m) => m[1]!),
      note: [fail, verdict.note].filter(Boolean).join("\n"), usage, at: new Date().toISOString(),
    };
  } finally { rmSync(dir, { recursive: true, force: true }); }
};

const report = (only?: string) => {
  const file = join(data, "results.jsonl");
  if (!existsSync(file)) return console.log("no results yet");
  const all: Result[] = readFileSync(file, "utf8").trim().split("\n").map((l) => JSON.parse(l));
  const labels = [...new Set(all.map((r) => r.label))].filter((l) => !only || l === only);
  const cats = [...new Set(cases.map((c) => c.category))];
  console.log(["setup", "solved", ...cats, "median s", "median lines"].join(" | "));
  for (const l of labels) {
    const rs = all.filter((r) => r.label === l);
    const mid = (xs: number[]) => xs.sort((a, b) => a - b)[Math.floor(xs.length / 2)] ?? 0;
    const of = (x: Result[]) => `${x.filter((r) => r.pass).length}/${x.length}`;
    console.log([l, of(rs), ...cats.map((k) => of(rs.filter((r) => r.category === k))), mid(rs.map((r) => r.seconds)), mid(rs.map((r) => r.changedLines))].join(" | "));
  }
  console.log("\ncase | " + labels.join(" | "));
  for (const c of cases)
    console.log([c.id, ...labels.map((l) => {
      const rs = all.filter((r) => r.label === l && r.case === c.id);
      return rs.length ? `${rs.filter((r) => r.pass).length}/${rs.length}` : "-";
    })].join(" | "));
};

const argv = process.argv.slice(2);
const opt = (name: string) => { const i = argv.indexOf(name); return i < 0 ? undefined : argv[i + 1]; };
const wanted = opt("--case")?.split(",");
const chosen = cases.filter((c) => !wanted || wanted.some((w) => c.id.startsWith(w)));

switch (argv[0]) {
  case "list":
    for (const c of cases) console.log(`${c.id}  [${c.category}]  ${c.title}`);
    break;
  case "task":
    for (const c of chosen) console.log(`--- ${c.id}\n${task(c)}`);
    break;
  case "selftest": {
    let bad = 0;
    for (const c of chosen) {
      const no = one(c, "noop", "selftest-noop", 1, 60), yes = one(c, "fix", "selftest-fix", 1, 60);
      const ok = !no.pass && yes.pass;
      if (!ok) bad++;
      console.log(`${ok ? "ok  " : "BAD "} ${c.id}  unfixed ${no.pass ? "passes" : "fails"}, fixed ${yes.pass ? "passes" : "fails"}`);
      if (argv.includes("--why")) console.log(no.note.replace(/^/gm, "      | "));
      if (!yes.pass) console.log(yes.note.replace(/^/gm, "      ! "));
    }
    process.exit(bad ? 1 : 0);
  }
  case "run": {
    const setup = opt("--setup");
    if (!setup) throw new Error("run needs --setup <name[:argument]>");
    const label = opt("--label") ?? setup.replace(/[^A-Za-z0-9._-]+/g, "-");
    mkdirSync(data, { recursive: true });
    for (let run = 1; run <= Number(opt("--repeat") ?? 1); run++)
      for (const c of chosen) {
        const r = one(c, setup, label, run, Number(opt("--timeout") ?? 1800));
        appendFileSync(join(data, "results.jsonl"), JSON.stringify(r) + "\n");
        console.log(`${r.pass ? "PASS" : "fail"}  ${c.id}  ${r.seconds}s  ${r.changedLines} lines`);
      }
    report(label);
    break;
  }
  // Check saved answers again, after a change to a check or a bad grading.
  case "regrade": {
    const file = join(data, "results.jsonl"), label = opt("--label");
    const all: Result[] = readFileSync(file, "utf8").trim().split("\n").map((l) => JSON.parse(l));
    for (const x of all) {
      const c = chosen.find((k) => k.id === x.case);
      if (!c || (label && x.label !== label)) continue;
      const dir = broken(c);
      try {
        const diff = join(data, x.label, `${x.case}.${x.run}.diff`);
        if (readFileSync(diff, "utf8").trim()) patch(dir, diff);
        const now = check(c, dir);
        if (now.pass !== x.pass) console.log(`${x.label}  ${x.case}: ${x.pass ? "PASS" : "fail"} -> ${now.pass ? "PASS" : "fail"}`);
        Object.assign(x, now, { regraded: new Date().toISOString() });
      } finally { rmSync(dir, { recursive: true, force: true }); }
    }
    writeFileSync(file, all.map((x) => JSON.stringify(x) + "\n").join(""));
    break;
  }
  case "report": report(opt("--label")); break;
  default:
    console.log("bench list | task | selftest [--why] | run --setup <name[:arg]> [--label L] [--repeat N] [--timeout S] | regrade [--label L] | report [--label L]\n       all take --case <id,id>");
    process.exit(2);
}
