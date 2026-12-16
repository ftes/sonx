# Sonx

[![CI](https://github.com/ftes/sonx/actions/workflows/ci.yml/badge.svg)](https://github.com/ftes/sonx/actions/workflows/ci.yml)
[![Hex](https://img.shields.io/hexpm/v/sonx.svg)](https://hex.pm/packages/sonx)
[![HexDocs](https://img.shields.io/badge/docs-HexDocs-blue)](https://hexdocs.pm/sonx/)

Elixir library for parsing and formatting chord sheets.
An Elixir rewrite of [ChordSheetJS](https://github.com/martijnversluis/ChordSheetJS) (v14).

[![Run in Livebook](https://livebook.dev/badge/v1/blue.svg)](https://livebook.dev/run?url=https%3A%2F%2Fgithub.com%2Fftes%2Fsonx%2Fblob%2Fmain%2Fnotebooks%2Fdemo.livemd)

Start with three short HTML examples, then edit and transpose *Last Ferry* in the
[interactive demo](notebooks/demo.livemd). Compare HTML with a live Typst preview and download a PDF.
Typst runs in your browser using WebAssembly.

*Last Ferry* is an original example written for Sonx. Its lyrics and chord
sheet share Sonx's license (GPL-3.0-or-later).

## Supported formats

**Input (parsers):**

| Format | Atom | Example |
|--------|------|---------|
| [ChordPro](https://www.chordpro.org/) | `:chord_pro` | `{title: Last Ferry}\n[C]Two bikes` |
| Chords over words | `:chords_over_words` | `C\nTwo bikes` |
| Ultimate Guitar | `:ultimate_guitar` | `[Verse]\nC\nTwo bikes` |
| Typst/[conchord](https://typst.app/universe/package/conchord/) | `:typst` | `[C] Two bikes [G/B] lean against the rail` |
| LaTeX ([songs](http://songs.sourceforge.net/) package) | `:latex_songs` | `\beginsong{Last Ferry}[by={Sonx}]` |

**Output (formatters):**

| Format | Atom |
|--------|------|
| Plain text | `:text` |
| ChordPro | `:chord_pro` |
| Chords over words | `:chords_over_words` |
| Ultimate Guitar | `:ultimate_guitar` |
| HTML (div-based) | `:html_div` |
| HTML (table-based) | `:html_table` |
| LaTeX ([songs](http://songs.sourceforge.net/) package) | `:latex_songs` |
| Typst/[conchord](https://typst.app/universe/package/conchord/) | `:typst` |

### Chord lines in plain text

Chords over words and Ultimate Guitar use the same rule: every word on a chord
line must be recognized. A single unknown word keeps the whole line as lyrics.
Use capitalized note names (`Am`, `Re`) or scale degrees (`vi`, `5/1`).
`NC` and `N.C.` count as chords. Rhythm marks (`|`, `/`, `-`, `x`) can
accompany chords. A trailing repeat such as `x2` is appended to the last
lyric fragment without moving the chords.

Some lyrics, such as `I Am`, consist entirely of valid chords. Sonx reads
these as chords. Use ChordPro (`[G]I Am`) to make the distinction explicit.

## Installation

Add `sonx` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:sonx, "~> 0.2.0"}
  ]
end
```

## Quick start

Parse a ChordPro string, inspect metadata, and format as plain text:

```elixir
{:ok, song} = Sonx.parse(:chord_pro, "{title: Last Ferry}\n{key: C}\n[C]Two bikes [G/B]lean against the rail")

Sonx.title(song)
# => "Last Ferry"

Sonx.get_chords(song)
# => ["C", "G/B"]

Sonx.format(:text, song)
# => "Last Ferry\n\nC         G/B\nTwo bikes lean against the rail"
```

### Transposing and changing key

```elixir
transposed = Sonx.transpose(song, 3)
Sonx.get_chords(transposed)
# => ["Eb", "Bb/D"]

changed = Sonx.change_key(song, "G")
Sonx.get_chords(changed)
# => ["G", "D/F#"]
```

With a key directive, Sonx transposes by letter and semitone. For example,
changing from C to F♯ sends `G/B` to `C#/E#`. To prefer G♭ instead, use
`Sonx.transpose(song, 6, accidental: :flat)` or `Sonx.change_key(song, "Gb")`.
`change_key/2` requires a key directive and preserves the original mode:
changing C major to the tonic A gives A major, even if you pass `"Am"`.
Relative chords like `I V vi IV` and `1 5 6m 4`
already follow the tonic, so transposing a song leaves them in place.

### Chord notation

```elixir
alias Sonx.Chord

Chord.parse!("vi7") |> Chord.to_chord_symbol("C") |> Chord.to_string()
# => "Am7"

Chord.parse!("Am7") |> Chord.to_numeral("Am") |> Chord.to_string()
# => "i7"
```

Roman numerals count from the tonic using the major or natural minor scale.
Lowercase indicates minor quality; it doesn't move the root. Nashville numbers
use the relative major in minor keys (`6m` is Am in both C and Am). Solfège
uses fixed do (`Do` is always C).

In Roman notation, a second numeral names a local tonic: `V/vi` in C is E,
the dominant of Am. Use a digit for a bass degree: `V/6` in C means `G/A`.
The bass in `5/6` follows Nashville numbering. Accidentals can be doubled
(`F##`, `Bbb`), including mixed ASCII and Unicode marks (`F#♯`, `B♭b`).

### Switching accidentals

```elixir
{:ok, song} = Sonx.parse(:chord_pro, "[C#]Two bikes")
flat = Sonx.use_accidental(song, :flat)
Sonx.get_chords(flat)
# => ["Db"]
```

### HTML formatting with CSS

The HTML formatters provide default CSS via `css_string/0`:

```elixir
alias Sonx.Formatter.HtmlDivFormatter

html = Sonx.format(:html_div, song)
css = HtmlDivFormatter.css_string()

"<style>#{css}</style>\n#{html}"
```

`HtmlTableFormatter.css_string/0` works the same way.

### Chord diagrams

The `:chord_diagrams` option enables guitar chord diagrams (opt-in, default `false`).
Only supported by the `:latex_songs` and `:typst` formatters.

Pass `true` for defaults, or a keyword list of formatter-specific options:

```elixir
# LaTeX: inserts \gtab{Chord}{Frets} commands
Sonx.format(:latex_songs, song, chord_diagrams: true)

# Typst: adds sized-chordlib import and call (default N: 4, full width)
Sonx.format(:typst, song, chord_diagrams: true)

# Typst: customize sized-chordlib parameters
Sonx.format(:typst, song, chord_diagrams: [n: 6])
Sonx.format(:typst, song, chord_diagrams: [n: 6, width: "400pt"])
```

### Chord diagram markup (raw text injection)

`Sonx.chord_diagrams/2` generates format-specific chord diagram markup
for injection into raw text (e.g. passthrough mode):

```elixir
# LaTeX: generates \gtab lines from chord names (with barre notation)
Sonx.chord_diagrams(:latex_songs, ["Am", "F", "C"])
# => "\\gtab{Am}{X02210}\n\\gtab{F}{(133211)}\n\\gtab{C}{X32010}"

# Typst: generates sized-chordlib preamble
Sonx.chord_diagrams(:typst, n: 4, width: "310pt")
# => "#import \"@preview/conchord:0.4.0\": sized-chordlib\n#context sized-chordlib(N: 4, width: 310pt)"
```

### Serialization

Songs can be serialized to JSON and back:

```elixir
json = Sonx.to_json(song)
{:ok, restored} = Sonx.from_json(json)
```

## Architecture

```
Input String → Parser → %Song{} → Formatter → Output String
```

All parsers produce a `Sonx.ChordSheet.Song` struct (the intermediate representation).
All formatters consume one. This makes it easy to mix and match any input format
with any output format, and to apply transformations (transpose, key change) in between.

See the [`Sonx` module documentation](https://hexdocs.pm/sonx/Sonx.html) for the full API reference.

## Contributing

Run `mix setup`, then `mix check`. See [Contributing](https://github.com/ftes/sonx/blob/main/CONTRIBUTING.md)
for the supported toolchains, integration tests and release process.

## License

GPL-3.0-or-later. See [LICENSE.md](https://github.com/ftes/sonx/blob/main/LICENSE.md).
