import { createRequire } from "node:module";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import { resolve } from "node:path";
import process from "node:process";

if (process.argv.length !== 3) throw new Error("Provide a scratch directory for compiled modules.");
const project = resolve(import.meta.dirname, "../..");
const output = resolve(process.argv[2]);
const require = createRequire(resolve(project, "package.json"));
const ts = require("typescript");
await mkdir(output, { recursive: true });

for (const name of ["directory-data", "directory", "directory-demo", "env"]) {
  const source = await readFile(resolve(project, "lib", name + ".ts"), "utf8");
  const { outputText } = ts.transpileModule(source, {
    fileName: name + ".ts",
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022 },
  });
  await writeFile(resolve(output, name + ".js"), outputText);
}
