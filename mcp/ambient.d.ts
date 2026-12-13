// Just enough of Node's and Bun's API for `tsc` to check this directory with
// no packages installed. Only what the code uses is declared, so reaching for
// anything else from the runtime is a type error until it is written down here.

declare module "node:child_process" {
  interface Output {
    on(event: "data", listener: (chunk: unknown) => void): void;
  }
  interface Child {
    readonly stdout: Output;
    readonly stderr: Output;
    kill(signal: string): void;
    on(event: "error", listener: (error: Error) => void): void;
    on(event: "close", listener: (code: number | null) => void): void;
  }
  export function spawn(
    command: string,
    args: string[],
    options: { cwd: string; env: Record<string, string | undefined>; stdio: ["ignore", "pipe", "pipe"] },
  ): Child;
}

declare module "node:fs" {
  export function readFileSync(path: string, encoding: "utf8"): string;
}

declare module "node:path" {
  export function join(...parts: string[]): string;
  export function resolve(...parts: string[]): string;
}

declare module "node:readline" {
  interface Lines {
    on(event: "line", listener: (line: string) => void): void;
  }
  export function createInterface(options: { input: unknown; crlfDelay: number }): Lines;
}

declare module "bun:test" {
  interface Expectation {
    toBe(expected: unknown): void;
    toEqual(expected: unknown): void;
    toContain(expected: unknown): void;
    toBeUndefined(): void;
  }
  export function test(name: string, body: () => void | Promise<void>): void;
  export function expect(value: unknown): Expectation;
}

declare const process: {
  readonly argv: string[];
  readonly env: Record<string, string | undefined>;
  readonly stdin: unknown;
  readonly stdout: { write(text: string): void };
  readonly stderr: { write(text: string): void };
  cwd(): string;
  exit(code: number): never;
};

declare function setTimeout(callback: () => void, milliseconds: number): unknown;
declare function clearTimeout(timer: unknown): void;
