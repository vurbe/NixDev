// Tests for the contracts, the protocol and each tool. The tools run against
// a fake command runner, so nothing here needs nix, jj or the network.
import { expect, test } from "bun:test";
import { contracts, toJsonSchema, validate } from "./contracts.ts";
import { type RunResult, createSerial } from "./exec.ts";
import { handle, handleLine } from "./server.ts";
import { type Env, tools } from "./tools.ts";

interface Fake {
  readonly env: Env;
  readonly calls: string[][];
}

/** An Env whose commands are answered from `answers`, keyed by script name. */
function fake(answers: Record<string, Partial<RunResult>>): Fake {
  const calls: string[][] = [];
  const env: Env = {
    root: "/w",
    builds: createSerial(),
    readFile: () => "one\ntwo\n",
    env: {},
    run: async (command, args) => {
      calls.push([command, ...args]);
      const answer = answers[command.split("/").pop() ?? ""] ?? {};
      return { code: 0, stdout: "", stderr: "", ...answer };
    },
  };
  return { env, calls };
}

async function call(env: Env, name: string, args: unknown): Promise<Record<string, unknown>> {
  const reply = await handle({ jsonrpc: "2.0", id: 1, method: "tools/call", params: { name, arguments: args } }, env, tools);
  return (reply as { result: Record<string, unknown> }).result;
}

const passed = { name: "ssh", pass: true, cached: false, seconds: 412, log: "/l/ssh.log", subtests: ["join"], tail: "" };

test("validate accepts what the contract describes", () => {
  expect(validate(contracts.vmtest_run.input, { name: "ssh", rerun: true })).toEqual([]);
  expect(validate(contracts.vmtest_run.output, passed)).toEqual([]);
});

test("validate names every violation", () => {
  expect(validate(contracts.vmtest_run.input, {})).toEqual(["$.name: missing"]);
  expect(validate(contracts.vmtest_run.input, { name: "--rebuild" })).toEqual(["$.name: must match ^[a-z0-9][a-z0-9-]*$"]);
  expect(validate(contracts.vmtest_run.input, { name: "ssh", extra: 1 })).toEqual(["$.extra: not part of the contract"]);
  expect(validate(contracts.check.input, { target: "everything" })).toEqual(["$.target: must be one of nixmass, workspace"]);
  expect(validate(contracts.module_sizes.output, { limit: 500, over: [{ path: "a" }], largest: [] })).toEqual([
    "$.over[0].lines: missing",
  ]);
});

test("JSON Schema for clients is closed", () => {
  const schema = toJsonSchema(contracts.nixmass_eval.input) as { additionalProperties: boolean; required: string[] };
  expect(schema.additionalProperties).toBe(false);
  expect(schema.required).toEqual(["attr"]);
});

test("initialize, ping, tools/list, unknown method, notification", async () => {
  const { env } = fake({});
  const init = await handle({ jsonrpc: "2.0", id: 1, method: "initialize", params: { protocolVersion: "2025-03-26" } }, env, tools);
  expect((init as { result: { protocolVersion: string } }).result.protocolVersion).toBe("2025-03-26");
  expect(await handle({ jsonrpc: "2.0", id: 2, method: "ping" }, env, tools)).toEqual({ jsonrpc: "2.0", id: 2, result: {} });
  const list = await handle({ jsonrpc: "2.0", id: 3, method: "tools/list" }, env, tools);
  const names = (list as { result: { tools: { name: string }[] } }).result.tools.map((t) => t.name);
  expect(names).toEqual(Object.keys(contracts));
  const unknown = await handle({ jsonrpc: "2.0", id: 4, method: "resources/list" }, env, tools);
  expect((unknown as { error: { code: number } }).error.code).toBe(-32601);
  expect(await handle({ jsonrpc: "2.0", method: "notifications/initialized" }, env, tools)).toBeUndefined();
});

test("a line that is not JSON gets a parse error, an empty line nothing", async () => {
  const { env } = fake({});
  expect(await handleLine("{oops", env, tools)).toContain("-32700");
  expect(await handleLine("  ", env, tools)).toBeUndefined();
});

test("nixmass_hosts evaluates through bin/nx", async () => {
  const { env, calls } = fake({ nx: { stdout: '["aaa","horses"]' } });
  const result = await call(env, "nixmass_hosts", {});
  expect(result["structuredContent"]).toEqual({ hosts: ["aaa", "horses"] });
  expect(calls[0]).toEqual(["/w/bin/nx", "-C", "/w/NixMass", "eval", "--json", ".#nixosConfigurations", "--apply", "builtins.attrNames"]);
});

test("nixmass_eval reports an evaluation error as data", async () => {
  const { env } = fake({ nx: { code: 1, stderr: "error: attribute 'nope' missing\n" } });
  const result = await call(env, "nixmass_eval", { attr: "nope" });
  expect(result["structuredContent"]).toEqual({ ok: false, error: "error: attribute 'nope' missing" });
});

test("vmtest_run passes the script's result through when it keeps the contract", async () => {
  const { env, calls } = fake({ vmtest: { stdout: JSON.stringify(passed) } });
  const result = await call(env, "vmtest_run", { name: "ssh", rerun: true });
  expect(result["isError"]).toBe(false);
  expect(result["structuredContent"]).toEqual(passed);
  expect(calls[0]).toEqual(["/w/bin/vmtest", "--json", "--rerun", "ssh"]);
});

test("a script that breaks its contract is an error, not a result", async () => {
  const { env } = fake({ vmtest: { stdout: JSON.stringify({ ...passed, seconds: "long" }) } });
  const result = await call(env, "vmtest_run", { name: "ssh" });
  expect(result["isError"]).toBe(true);
  expect(JSON.stringify(result["content"])).toContain("$.seconds: expected an integer");
});

test("arguments outside the contract never reach a command", async () => {
  const { env, calls } = fake({});
  const result = await call(env, "vmtest_run", { name: "ssh; rm -rf /" });
  expect(result["isError"]).toBe(true);
  expect(calls).toEqual([]);
  expect((await call(env, "no_such_tool", {}))["isError"]).toBe(true);
});

test("module_sizes reads the JSON even when the script exits 1 for files over the limit", async () => {
  const sizes = { limit: 300, over: [{ path: "a.nix", lines: 301 }], largest: [{ path: "a.nix", lines: 301 }] };
  const { env, calls } = fake({ sizes: { code: 1, stdout: JSON.stringify(sizes) } });
  expect((await call(env, "module_sizes", { limit: 300 }))["structuredContent"]).toEqual(sizes);
  expect(calls[0]).toEqual(["/w/bin/sizes", "--json", "--limit", "300"]);
});

test("draft passes the task as one argument and holds the script to its contract", async () => {
  const answer = { draft: "plan", seconds: 9, prompt_tokens: 100, output_tokens: 5, truncated: false };
  const { env, calls } = fake({ draft: { stdout: JSON.stringify(answer) } });
  const result = await call(env, "draft", { task: "-t; echo hi", files: ["modules/theme.nix"] });
  expect(result["structuredContent"]).toEqual(answer);
  expect(calls[0]).toEqual(["/w/bin/draft", "--json", "-C", "/w/NixMass", "--", "-t; echo hi", "modules/theme.nix"]);
  expect((await call(env, "draft", { task: "x", files: ["/etc/shadow"] }))["isError"]).toBe(true);
  expect(calls.length).toBe(1);
});

test("draft and option_search pass their choices on", async () => {
  const found = { options: [{ name: "a.b", type: "boolean", default: "false", description: "B.", score: 71 }] };
  const { env, calls } = fake({ lookup: { stdout: JSON.stringify(found) } });
  expect((await call(env, "option_search", { text: "--devices", host: "markov", count: 3 }))["structuredContent"]).toEqual(found);
  expect(calls[0]).toEqual(["/w/bin/lookup", "--json", "-H", "markov", "-n", "3", "--", "--devices"]);
  expect((await call(env, "option_search", { text: "x", host: "../x" }))["isError"]).toBe(true);
  await call(env, "draft", { task: "x", model: "flash-next" });
  expect(calls[1]).toEqual(["/w/bin/draft", "--json", "-C", "/w/NixMass", "-m", "flash-next", "--", "x"]);
});

test("check and context_read", async () => {
  const { env } = fake({ check: { code: 1, stdout: "== FAIL\n" } });
  expect((await call(env, "check", { target: "workspace" }))["structuredContent"]).toEqual({ pass: false, tail: "== FAIL" });
  expect((await call(env, "context_read", {}))["structuredContent"]).toEqual({ lines: 2, text: "one\ntwo\n" });
});

test("a Serial runs jobs in order, one at a time, and survives a failure", async () => {
  const serial = createSerial();
  const seen: string[] = [];
  const job = (name: string, fail = false) => async () => {
    seen.push(`start ${name}`);
    await Promise.resolve();
    seen.push(`end ${name}`);
    if (fail) throw new Error(name);
    return name;
  };
  const results = await Promise.allSettled([serial.run(job("a")), serial.run(job("b", true)), serial.run(job("c"))]);
  expect(seen).toEqual(["start a", "end a", "start b", "end b", "start c", "end c"]);
  expect(results.map((r) => r.status)).toEqual(["fulfilled", "rejected", "fulfilled"]);
});
