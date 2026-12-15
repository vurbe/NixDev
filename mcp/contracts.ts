// Contracts for every edge of the nixdev MCP server: what a client may send
// to each tool and what it gets back. A schema is written once, as data; the
// TypeScript type is derived from it (Infer), the JSON Schema that MCP clients
// see is derived from it (toJsonSchema), and the server checks both directions
// against it at run time (validate). Nothing here holds state.

export type Json = null | boolean | number | string | Json[] | { [key: string]: Json };

export type Schema =
  | { readonly type: "string"; readonly enum?: readonly string[]; readonly pattern?: string; readonly description?: string }
  | { readonly type: "boolean"; readonly description?: string }
  | { readonly type: "integer"; readonly minimum?: number; readonly maximum?: number; readonly description?: string }
  | { readonly type: "any"; readonly description?: string }
  | { readonly type: "array"; readonly items: Schema; readonly description?: string }
  | ObjectSchema;

export interface ObjectSchema {
  readonly type: "object";
  readonly properties: { readonly [key: string]: Schema };
  readonly required: readonly string[];
  readonly description?: string;
}

type InferObject<P, R> = { -readonly [K in keyof P as K extends R ? K : never]: Infer<P[K]> } & {
  -readonly [K in keyof P as K extends R ? never : K]?: Infer<P[K]>;
};

export type Infer<S> = S extends { type: "string"; enum: readonly (infer E)[] }
  ? E
  : S extends { type: "string" }
    ? string
    : S extends { type: "boolean" }
      ? boolean
      : S extends { type: "integer" }
        ? number
        : S extends { type: "any" }
          ? Json
          : S extends { type: "array"; items: infer I }
            ? Infer<I>[]
            : S extends { type: "object"; properties: infer P; required: readonly (infer R)[] }
              ? InferObject<P, R>
              : never;

/** Every way `value` breaks `schema`; empty when it conforms. Unknown keys are errors. */
export function validate(schema: Schema, value: unknown, at = "$"): string[] {
  switch (schema.type) {
    case "any":
      return [];
    case "string": {
      if (typeof value !== "string") return [`${at}: expected a string`];
      if (schema.enum && !schema.enum.includes(value)) return [`${at}: must be one of ${schema.enum.join(", ")}`];
      if (schema.pattern && !new RegExp(schema.pattern).test(value)) return [`${at}: must match ${schema.pattern}`];
      return [];
    }
    case "boolean":
      return typeof value === "boolean" ? [] : [`${at}: expected a boolean`];
    case "integer": {
      if (typeof value !== "number" || !Number.isInteger(value)) return [`${at}: expected an integer`];
      if (schema.minimum !== undefined && value < schema.minimum) return [`${at}: below ${schema.minimum}`];
      if (schema.maximum !== undefined && value > schema.maximum) return [`${at}: above ${schema.maximum}`];
      return [];
    }
    case "array":
      if (!Array.isArray(value)) return [`${at}: expected an array`];
      return value.flatMap((item, i) => validate(schema.items, item, `${at}[${i}]`));
    case "object": {
      if (typeof value !== "object" || value === null || Array.isArray(value)) return [`${at}: expected an object`];
      const record = value as Record<string, unknown>;
      const errors: string[] = [];
      for (const key of schema.required) if (!(key in record)) errors.push(`${at}.${key}: missing`);
      for (const [key, item] of Object.entries(record)) {
        const property = schema.properties[key];
        if (property === undefined) errors.push(`${at}.${key}: not part of the contract`);
        else errors.push(...validate(property, item, `${at}.${key}`));
      }
      return errors;
    }
  }
}

/** The same schema as standard JSON Schema, for `tools/list`. */
export function toJsonSchema(schema: Schema): Json {
  const described: { [key: string]: Json } = schema.description ? { description: schema.description } : {};
  switch (schema.type) {
    case "any":
      return described;
    case "string":
      return {
        type: "string",
        ...(schema.enum ? { enum: [...schema.enum] } : {}),
        ...(schema.pattern ? { pattern: schema.pattern } : {}),
        ...described,
      };
    case "boolean":
      return { type: "boolean", ...described };
    case "integer":
      return {
        type: "integer",
        ...(schema.minimum !== undefined ? { minimum: schema.minimum } : {}),
        ...(schema.maximum !== undefined ? { maximum: schema.maximum } : {}),
        ...described,
      };
    case "array":
      return { type: "array", items: toJsonSchema(schema.items), ...described };
    case "object":
      return {
        type: "object",
        properties: Object.fromEntries(Object.entries(schema.properties).map(([k, v]) => [k, toJsonSchema(v)])),
        required: [...schema.required],
        additionalProperties: false,
        ...described,
      };
  }
}

export interface Contract<I extends ObjectSchema, O extends ObjectSchema> {
  readonly name: string;
  readonly description: string;
  readonly input: I;
  readonly output: O;
}

const contract = <I extends ObjectSchema, O extends ObjectSchema>(c: Contract<I, O>): Contract<I, O> => c;
const noInput = { type: "object", properties: {}, required: [] } as const;
const fileSize = {
  type: "object",
  properties: { path: { type: "string" }, lines: { type: "integer", minimum: 0 } },
  required: ["path", "lines"],
} as const;

export const contracts = {
  nixmass_eval: contract({
    name: "nixmass_eval",
    description:
      "Evaluate one attribute of the NixMass flake as JSON, on the source jj tracks (uncommitted edits included). " +
      "Example attr: nixosConfigurations.aaa.config.networking.hostName. Evaluation only; nothing is built.",
    input: {
      type: "object",
      properties: {
        attr: { type: "string", pattern: "^[A-Za-z0-9_][A-Za-z0-9_.\"'+-]*$", description: "Flake attribute path, without the leading .#" },
        apply: { type: "string", description: "Optional Nix function applied to the value first, e.g. builtins.attrNames" },
      },
      required: ["attr"],
    } as const,
    output: {
      type: "object",
      properties: {
        ok: { type: "boolean" },
        value: { type: "any", description: "The value, when ok" },
        error: { type: "string", description: "The end of nix's error output, when not ok" },
      },
      required: ["ok"],
    } as const,
  }),
  nixmass_hosts: contract({
    name: "nixmass_hosts",
    description: "The names of NixMass's nixosConfigurations (also the host names and ssh names).",
    input: noInput,
    output: { type: "object", properties: { hosts: { type: "array", items: { type: "string" } } }, required: ["hosts"] } as const,
  }),
  check: contract({
    name: "check",
    description:
      "Run bin/check: formatting of changed files, statix, deadnix, the 500-line limit, and `nix flake check` (evaluation only).",
    input: {
      type: "object",
      properties: { target: { type: "string", enum: ["nixmass", "workspace"], description: "Which flake; default nixmass" } },
      required: [],
    } as const,
    output: {
      type: "object",
      properties: { pass: { type: "boolean" }, tail: { type: "string", description: "The last lines of the report" } },
      required: ["pass", "tail"],
    } as const,
  }),
  vmtest_list: contract({
    name: "vmtest_list",
    description: "The NixOS VM tests NixMass has (modules/tests/<name>.nix).",
    input: noInput,
    output: { type: "object", properties: { tests: { type: "array", items: { type: "string" } } }, required: ["tests"] } as const,
  }),
  vmtest_run: contract({
    name: "vmtest_run",
    description:
      "Run one NixOS VM test with bin/vmtest. Takes minutes. Builds run one at a time (the daemon has max-jobs = 1). " +
      "A test that passed and has not changed since is reported as cached without running.",
    input: {
      type: "object",
      properties: {
        name: { type: "string", pattern: "^[a-z0-9][a-z0-9-]*$", description: "Test name without the test- prefix" },
        rerun: { type: "boolean", description: "Run even if the result is cached" },
      },
      required: ["name"],
    } as const,
    output: {
      type: "object",
      properties: {
        name: { type: "string" },
        pass: { type: "boolean" },
        cached: { type: "boolean" },
        seconds: { type: "integer", minimum: 0 },
        log: { type: "string", description: "Path of the full log" },
        subtests: { type: "array", items: { type: "string" }, description: "Subtests that started, in order" },
        tail: { type: "string", description: "The end of the log when the test failed, else empty" },
      },
      required: ["name", "pass", "cached", "seconds", "log", "subtests", "tail"],
    } as const,
  }),
  module_sizes: contract({
    name: "module_sizes",
    description: "Line counts of the code files in the workspace and NixMass: those over the limit, and the ten largest.",
    input: {
      type: "object",
      properties: { limit: { type: "integer", minimum: 1, maximum: 100000, description: "Default 500" } },
      required: [],
    } as const,
    output: {
      type: "object",
      properties: {
        limit: { type: "integer", minimum: 1 },
        over: { type: "array", items: fileSize },
        largest: { type: "array", items: fileSize },
      },
      required: ["limit", "over", "largest"],
    } as const,
  }),
  draft: contract({
    name: "draft",
    description:
      "Ask the local model for a first attempt at a task: a plan, a unified diff, and the names it is unsure of. Changes nothing. " +
      "The answer is a guess to check and correct, never to apply unread. Takes a minute or more; start it, keep working, read it before editing.",
    input: {
      type: "object",
      properties: {
        task: { type: "string", pattern: "\\S", description: "The whole task: the model sees the rule books and the files, not this conversation" },
        files: {
          type: "array",
          items: { type: "string", pattern: "^[^-/]" },
          description: "Files to show the model, relative to the repo",
        },
        repo: { type: "string", enum: ["nixmass", "workspace"], description: "Default nixmass" },
        model: {
          type: "string",
          enum: ["qwen4", "flash-next"],
          description: "Default: the one running, else qwen4. flash-next is larger and takes several minutes",
        },
      },
      required: ["task"],
    } as const,
    output: {
      type: "object",
      properties: {
        draft: { type: "string" },
        seconds: { type: "integer", minimum: 0 },
        prompt_tokens: { type: "integer", minimum: 0 },
        output_tokens: { type: "integer", minimum: 0 },
        truncated: { type: "boolean", description: "Cut off at the token limit" },
      },
      required: ["draft", "seconds", "prompt_tokens", "output_tokens", "truncated"],
    } as const,
  }),
  option_search: contract({
    name: "option_search",
    description:
      "Find NixOS options by what they do, among those a NixMass host really has: NixOS at its pin, the inputs' modules and nixmass.*. " +
      "Runs on the NPU. Good for \"which option does X\"; of no use for explaining an error.",
    input: {
      type: "object",
      properties: {
        text: { type: "string", pattern: "\\S", description: "What the option should do, in words" },
        host: { type: "string", pattern: "^[A-Za-z0-9_][A-Za-z0-9_-]*$", description: "Default horses" },
        count: { type: "integer", minimum: 1, maximum: 50, description: "Default 10" },
      },
      required: ["text"],
    } as const,
    output: {
      type: "object",
      properties: {
        options: {
          type: "array",
          items: {
            type: "object",
            properties: {
              name: { type: "string" },
              type: { type: "string" },
              default: { type: "string" },
              description: { type: "string" },
              score: { type: "integer", description: "Closeness in percent; over 100 when the text names the option" },
            },
            required: ["name", "type", "default", "description", "score"],
          },
        },
      },
      required: ["options"],
    } as const,
  }),
  context_read: contract({
    name: "context_read",
    description: "The workspace's context.md: what has been built, how far it was verified, traps, the work log.",
    input: noInput,
    output: {
      type: "object",
      properties: { lines: { type: "integer", minimum: 0 }, text: { type: "string" } },
      required: ["lines", "text"],
    } as const,
  }),
} as const;

export type ToolName = keyof typeof contracts;
export type Input<N extends ToolName> = Infer<(typeof contracts)[N]["input"]>;
export type Output<N extends ToolName> = Infer<(typeof contracts)[N]["output"]>;

/** What the scripts print with --json: the same shapes the tools return. */
export const vmtestJson = contracts.vmtest_run.output;
export const sizesJson = contracts.module_sizes.output;
export const draftJson = contracts.draft.output;
export const lookupJson = contracts.option_search.output;
