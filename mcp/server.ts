// nixdev MCP server: the workspace's commands as typed tools, over the Model
// Context Protocol (JSON-RPC 2.0, one message a line, on stdin/stdout).
//
// `handle` is the whole protocol and is a pure function of its arguments plus
// whatever the handlers do through Env. main.ts builds the Env and connects
// the pipes.
import { type Json, type ToolName, contracts, toJsonSchema, validate } from "./contracts.ts";
import { type Env, type Handlers, ToolError } from "./tools.ts";

const DEFAULT_PROTOCOL = "2025-06-18";

type Reply = { [key: string]: Json };

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

function failure(id: Json, code: number, message: string): Reply {
  return { jsonrpc: "2.0", id, error: { code, message } };
}

function toolResult(value: Json, isError: boolean): Reply {
  const text = typeof value === "string" ? value : JSON.stringify(value, null, 2);
  return { content: [{ type: "text", text }], isError, ...(isError ? {} : { structuredContent: value }) };
}

export function listTools(): Json {
  return Object.values(contracts).map((c) => ({
    name: c.name,
    description: c.description,
    inputSchema: toJsonSchema(c.input),
    outputSchema: toJsonSchema(c.output),
  }));
}

/** Check the arguments, run the tool, check what it returned. Never throws. */
export async function callTool(name: unknown, args: unknown, env: Env, handlers: Handlers): Promise<Reply> {
  if (typeof name !== "string" || !(name in contracts)) return toolResult(`no tool named ${String(name)}`, true);
  const contract = contracts[name as ToolName];
  const input = args ?? {};
  const inputErrors = validate(contract.input, input);
  if (inputErrors.length > 0) return toolResult(`arguments break the contract of ${name}: ${inputErrors.join("; ")}`, true);
  // The one place the per-tool types are set aside: `input` has just been
  // checked against this tool's own schema, which is what its type is made from.
  const handler = handlers[name as ToolName] as (input: unknown, env: Env) => Promise<unknown>;
  try {
    const output = await handler(input, env);
    const outputErrors = validate(contract.output, output);
    if (outputErrors.length > 0) return toolResult(`${name} returned something outside its contract: ${outputErrors.join("; ")}`, true);
    return toolResult(output as Json, false);
  } catch (error) {
    if (error instanceof ToolError) return toolResult(error.message, true);
    return toolResult(`${name} failed unexpectedly: ${error instanceof Error ? error.message : String(error)}`, true);
  }
}

/** One incoming message to at most one reply (none for notifications). */
export async function handle(message: unknown, env: Env, handlers: Handlers): Promise<Reply | undefined> {
  if (!isRecord(message) || message["jsonrpc"] !== "2.0" || typeof message["method"] !== "string") {
    return failure(null, -32600, "not a JSON-RPC 2.0 request");
  }
  const rawId = message["id"];
  if (rawId === undefined) return undefined;
  if (typeof rawId !== "string" && typeof rawId !== "number") return failure(null, -32600, "id must be a string or a number");
  const id: Json = rawId;
  const params = isRecord(message["params"]) ? message["params"] : {};
  const ok = (result: Json): Reply => ({ jsonrpc: "2.0", id, result });

  switch (message["method"]) {
    case "initialize": {
      const asked = params["protocolVersion"];
      return ok({
        protocolVersion: typeof asked === "string" ? asked : DEFAULT_PROTOCOL,
        capabilities: { tools: {} },
        serverInfo: { name: "nixdev", version: "1" },
      });
    }
    case "ping":
      return ok({});
    case "tools/list":
      return ok({ tools: listTools() });
    case "tools/call":
      return ok(await callTool(params["name"], params["arguments"], env, handlers));
    default:
      return failure(id, -32601, `method not found: ${message["method"]}`);
  }
}

/** One line of input to one line of output, or none. */
export async function handleLine(line: string, env: Env, handlers: Handlers): Promise<string | undefined> {
  if (line.trim() === "") return undefined;
  let message: unknown;
  try {
    message = JSON.parse(line);
  } catch {
    return JSON.stringify(failure(null, -32700, "not JSON"));
  }
  const reply = await handle(message, env, handlers);
  return reply === undefined ? undefined : JSON.stringify(reply);
}
