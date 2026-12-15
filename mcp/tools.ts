// The tools: one function per contract in contracts.ts. Each gets its input
// (already checked against the contract) and an Env, and reads nothing else:
// no module-level variables, no process.env, no current directory.
import { join } from "node:path";
import { type Input, type Json, type Output, type Schema, type ToolName, draftJson, lookupJson, sizesJson, validate, vmtestJson } from "./contracts.ts";
import { type Runner, type RunResult, type Serial, tail } from "./exec.ts";

export interface Env {
  /** The workspace root (the directory holding bin/ and NixMass/). */
  readonly root: string;
  readonly run: Runner;
  /** Queue for everything that asks the Nix daemon to build. */
  readonly builds: Serial;
  readonly readFile: (path: string) => string;
  /** Environment given to every command the tools start. */
  readonly env: Readonly<Record<string, string | undefined>>;
}

/** A failure the client should see as the tool's error text. */
export class ToolError extends Error {}

export type Handlers = { readonly [N in ToolName]: (input: Input<N>, env: Env) => Promise<Output<N>> };

const MINUTE = 60_000;

function bin(env: Env, name: string, args: readonly string[], minutes: number): Promise<RunResult> {
  return env.run(join(env.root, "bin", name), args, { cwd: env.root, timeoutMs: minutes * MINUTE, env: env.env });
}

/** Parse a script's JSON output and hold it to the contract it claims to follow. */
function parseAs(schema: Schema, what: string, result: RunResult): unknown {
  let value: unknown;
  try {
    value = JSON.parse(result.stdout);
  } catch {
    throw new ToolError(`${what} did not print JSON (exit ${result.code}):\n${tail(result.stderr || result.stdout, 20)}`);
  }
  const errors = validate(schema, value);
  if (errors.length > 0) throw new ToolError(`${what} broke its contract: ${errors.join("; ")}`);
  return value;
}

async function evaluate(env: Env, attr: string, apply: string | undefined): Promise<Output<"nixmass_eval">> {
  const args = ["-C", join(env.root, "NixMass"), "eval", "--json", `.#${attr}`, ...(apply === undefined ? [] : ["--apply", apply])];
  const result = await bin(env, "nx", args, 15);
  if (result.code !== 0) return { ok: false, error: tail(result.stderr, 25) };
  try {
    return { ok: true, value: JSON.parse(result.stdout) as Json };
  } catch {
    return { ok: false, error: `nix printed something that is not JSON: ${result.stdout.slice(0, 200)}` };
  }
}

const stringList = { type: "array", items: { type: "string" } } as const;
const testList = { type: "object", properties: { tests: stringList }, required: ["tests"] } as const;

export const tools: Handlers = {
  nixmass_eval: (input, env) => evaluate(env, input.attr, input.apply),

  nixmass_hosts: async (_input, env) => {
    const result = await evaluate(env, "nixosConfigurations", "builtins.attrNames");
    if (!result.ok) throw new ToolError(result.error ?? "evaluation failed");
    const errors = validate(stringList, result.value);
    if (errors.length > 0) throw new ToolError(`unexpected host list: ${errors.join("; ")}`);
    return { hosts: result.value as string[] };
  },

  check: (input, env) =>
    env.builds.run(async () => {
      const result = await bin(env, "check", input.target === "workspace" ? ["."] : [], 30);
      return { pass: result.code === 0, tail: tail(result.stdout + result.stderr, 40) };
    }),

  vmtest_list: async (_input, env) => {
    const result = await bin(env, "vmtest", ["--json"], 15);
    return parseAs(testList, "bin/vmtest --json", result) as Output<"vmtest_list">;
  },

  vmtest_run: (input, env) =>
    env.builds.run(async () => {
      const args = ["--json", ...(input.rerun === true ? ["--rerun"] : []), input.name];
      const result = await bin(env, "vmtest", args, 120);
      return parseAs(vmtestJson, "bin/vmtest --json", result) as Output<"vmtest_run">;
    }),

  module_sizes: async (input, env) => {
    const args = ["--json", ...(input.limit === undefined ? [] : ["--limit", String(input.limit)])];
    const result = await bin(env, "sizes", args, 2);
    return parseAs(sizesJson, "bin/sizes --json", result) as Output<"module_sizes">;
  },

  // Not in the build queue: the model server has its own, one slot.
  draft: async (input, env) => {
    const repo = input.repo === "workspace" ? env.root : join(env.root, "NixMass");
    const args = ["--json", "-C", repo, ...(input.model === undefined ? [] : ["-m", input.model]), "--", input.task, ...(input.files ?? [])];
    const result = await bin(env, "draft", args, 25);
    return parseAs(draftJson, "bin/draft --json", result) as Output<"draft">;
  },

  // The first search of a host reads all its options, which takes minutes.
  option_search: async (input, env) => {
    const args = ["--json", ...(input.host === undefined ? [] : ["-H", input.host])];
    if (input.count !== undefined) args.push("-n", String(input.count));
    const result = await bin(env, "lookup", [...args, "--", input.text], 25);
    return parseAs(lookupJson, "bin/lookup --json", result) as Output<"option_search">;
  },

  context_read: async (_input, env) => {
    const text = env.readFile(join(env.root, "context.md"));
    return { lines: text.split("\n").length - (text.endsWith("\n") ? 1 : 0), text };
  },
};
