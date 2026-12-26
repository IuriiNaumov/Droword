import { build } from "esbuild";
import { readdirSync, mkdirSync, rmSync } from "node:fs";
import { spawnSync } from "node:child_process";
import { join } from "node:path";

const dir = new URL(".", import.meta.url).pathname;
const out = join(dir, "..", ".test-build");
rmSync(out, { recursive: true, force: true });
mkdirSync(out, { recursive: true });

const files = readdirSync(dir).filter((name) => name.endsWith(".test.ts"));
for (const file of files) {
  await build({
    entryPoints: [join(dir, file)],
    bundle: true,
    platform: "node",
    format: "esm",
    target: "node20",
    outfile: join(out, file.replace(/\.ts$/, ".mjs")),
    logLevel: "error",
  });
}

const result = spawnSync(process.execPath, ["--test", ...files.map((file) => join(out, file.replace(/\.ts$/, ".mjs")))], { stdio: "inherit" });
rmSync(out, { recursive: true, force: true });
process.exit(result.status ?? 1);
