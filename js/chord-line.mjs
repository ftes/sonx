import suffixes from "./suffixes.mjs";

const notes = [
  /^[#b]?(?:III|iii|VII|vii|II|ii|IV|iv|VI|vi|I|i|V|v)/,
  /^[#b]?[1-7]/,
  /^(?:Sol|Do|Re|Mi|La|Si|Fa(?!dd|DD|ug|UG))[#b]?/,
  /^[A-G][#b]?/,
];

function isChord(token) {
  if (token === "NC" || token === "N.C.") return true;
  if (token.startsWith("(") && token.endsWith(")")) token = token.slice(1, -1);
  const [head, bass, extra] = token.replaceAll("♭", "b").replaceAll("♯", "#").split("/");
  if (extra !== undefined) return false;

  // Commit to the first matching notation, including for slash basses.
  const note = notes.find(pattern => pattern.test(head || bass || ""));
  if (!note || (bass !== undefined && note.exec(bass)?.[0] !== bass)) return false;
  if (!head) return true;
  const suffix = head.slice(note.exec(head)[0].length)
    .replace(/^(Dim|DIM|Aug|AUG)/, quality => quality.toLowerCase());
  return !suffix || suffixes.has(suffix);
}

const segmenter = new Intl.Segmenter(undefined, { granularity: "grapheme" });
const rhythm = new Set(["/", "|", "-", "x"]);

/** Return aligned {chords, lyrics} pairs, or null if the row isn't chords. */
export function parseChordLine(line, lyrics = "") {
  const cells = Array.from(line.matchAll(/(\S+|^)\s*/gu));
  const repeat = /^x\d+$/i.test(cells.at(-1)[1]) ? cells.pop()[1] : "";
  let found = false;
  for (const [, token] of cells) {
    if (!token || rhythm.has(token)) continue;
    if (!isChord(token)) return null;
    found = true;
  }
  if (!found) return null;
  if (!lyrics && !cells[0][1]) cells.shift();

  const text = Array.from(segmenter.segment(lyrics), part => part.segment);
  let start = 0;
  return cells.map(([span, chords], index) => {
    const last = index === cells.length - 1;
    const end = last ? text.length : start + Array.from(segmenter.segment(span)).length;
    let fragment = text.slice(start, end).join("");
    if (last && repeat) fragment += (fragment ? " " : "") + repeat;
    start = end;
    return { chords, lyrics: fragment };
  });
}
