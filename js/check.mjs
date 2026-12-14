import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { gzipSync } from "node:zlib";
import { parseChordLine } from "./chord-line.mjs";

const cases = JSON.parse(readFileSync("tmp/chord-lines.json"));
for (const [line, lyrics, expected] of cases) {
  assert.deepEqual(parseChordLine(line, lyrics), expected, JSON.stringify([line, lyrics]));
}
const files = ["js/chord-line.mjs", "js/suffixes.mjs"];
const size = files.reduce((sum, path) => sum + gzipSync(readFileSync(path)).length, 0);
console.log(`${cases.length} cases match Elixir; ${size} bytes gzipped`);
