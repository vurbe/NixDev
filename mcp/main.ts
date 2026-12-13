// Entry point: `bun main.ts --root <workspace>`. The only file that touches
// the process: it reads the arguments and the environment once, builds the Env
// the tools work through, and connects stdin/stdout to the protocol.
//
// Everything the server depends on is visible here:
//   --root   the workspace (bin/, NixMass/, context.md). Required; relative
//            paths are resolved against the directory the server was started in.
//   PATH     must provide nix, jj, jq and bash for the bin/ scripts. The flake
//            package `nixdev-mcp` puts jq and jj in front of the caller's PATH.
// The environment is passed to the commands as it is, so XDG_CACHE_HOME moves
// bin/vmtest's logs as it does on the command line.
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { createInterface } from "node:readline";
import { createSerial, runProcess } from "./exec.ts";
import { handleLine } from "./server.ts";
import { type Env, tools } from "./tools.ts";

function rootFrom(argv: readonly string[]): string {
  const at = argv.indexOf("--root");
  const value = at === -1 ? undefined : argv[at + 1];
  if (value === undefined) {
    process.stderr.write("usage: nixdev-mcp --root <workspace directory>\n");
    return process.exit(2);
  }
  return resolve(process.cwd(), value);
}

const env: Env = {
  root: rootFrom(process.argv.slice(2)),
  run: runProcess,
  builds: createSerial(),
  readFile: (path) => readFileSync(path, "utf8"),
  env: { ...process.env },
};

const lines = createInterface({ input: process.stdin, crlfDelay: Infinity });
// Requests are answered as they finish, not in the order they came: a long
// test must not hold up a quick lookup. JSON-RPC ids keep the replies apart.
lines.on("line", (line) => {
  void handleLine(line, env, tools).then((reply) => {
    if (reply !== undefined) process.stdout.write(`${reply}\n`);
  });
});
