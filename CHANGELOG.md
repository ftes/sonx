# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Changed
- The README, API docs and Livebook now use *Last Ferry*, an original example with a full verse and chorus.

### Fixed
- The HexDocs Livebook demo now includes the editor attachment and previews of the rendered score.
- Chords with mixed ASCII and Unicode double accidentals (`F♭b`, `C#♯`) now keep their pitch across formatting and reparsing.

## [0.2.1] 2026-12-14

### Added
- Livebook examples for rendering HTML and an interactive editor with HTML and Typst previews, live transposition and PDF downloads.

### Fixed
- The Livebook demo uses Sonx 0.2 and runs its examples independently of the converter form.

## [0.2.0] 2026-12-14

### Added
- `Sonx.chord_diagrams/2` — generates format-specific chord diagram markup for injection into raw text (e.g. passthrough mode in sonx_book). Supports `:latex_songs` (list of chord names) and `:typst` (keyword options).
- Integration tests (`mix test.integration`) — verify that generated Typst, LaTeX, and ChordPro output actually compiles with real tools (typst, pdflatex, chordpro)

### Fixed
- Chord conversion now separates chord quality from the reference scale, preserves diatonic spelling, and handles fixed-do solfège and bass-only chords.
- Transposing songs keeps Roman and Nashville degrees intact and spells roots and bass notes in the destination key.
- Compile without protocol deprecation warnings on Elixir 1.20.
- Chords over words and Ultimate Guitar: preserve chord alignment with Unicode and trailing repeats, recognize extended chords and rhythm marks, and keep lines like `Go Go Go` and `2024` as lyrics.
- Chords over words: preserve embedded directives immediately after chord lines.
- Chord parsing: recognize Unicode accidentals on roots and bass notes, and keep the correct mode for major extensions and Roman numerals.
- Typst formatter: escape `#` as `\#` inside chord brackets so sharp chords like `[D/F#]` no longer break Typst compilation
- LaTeX songs formatter: use `\textnote` instead of `\textcomment` (which doesn't exist in the songs package)
- LaTeX songs formatter: map bridge/tab/grid/part sections to `\beginverse`/`\endverse`
- LaTeX songs formatter: auto-wrap orphan chord lines in `\beginverse`/`\endverse` so `\[chord]` isn't misinterpreted as LaTeX display math

### Changed
- Roman numerals use the tonic in minor keys; Nashville numbers use the relative major. Roman slash numerals denote applied chords (`V/vi`); use `V/6` for a bass degree.
- Formatter option `:chord_diagrams` now accepts a keyword list of formatter-specific options (e.g., `chord_diagrams: [n: 6]` for Typst `sized-chordlib`). `true` still works.
- Typst formatter: `sized-chordlib` no longer hardcodes `width: 300pt` — omitted by default, letting conchord use its own default
- Typst formatter: consecutive chords without lyrics are now concatenated into a single bracket (`[F C Dm]`) instead of using `#h(2em)` spacing, per [conchord recommendation](https://github.com/sitandr/conchord/issues/18#issuecomment-3925155940). When `chord_diagrams` is enabled, falls back to `#h(2em)` spacing since `sized-chordlib` can't parse concatenated chord names.
- Typst parser: strips inline `#h(...)` Typst function calls (spacing artifacts), splits multi-chord brackets (`[F C Dm]` → three separate chords), and skips `#context` preamble lines
- LaTeX formatter: chord diagrams now use barre notation (parentheses) for barre chords like F, rendering a full bar line instead of individual dots

## [0.1.6] 2026-02-18
### Added
- Formatter option `:chord_diagrams` — opt-in guitar chord diagrams for LaTeX (`\gtab`) and Typst (`sized-chordlib`) formatters
- `Sonx.ChordDiagrams` module — chord name to fret position lookup for common guitar chords

## [0.1.5] 2026-02-18
### Fixed
- Formatter: LaTeX songs — auto-close open sections (`\endverse`/`\endchorus`) before a new section or `\endsong`, fixing errors when input (e.g. from Typst parser) lacks explicit end-of-section tags

## [0.1.4] 2026-02-17
### Added
- Parser: LaTeX songs package (`:latex_songs`) — `\beginsong`/`\endsong` format for the [songs](http://songs.sourceforge.net/) LaTeX package
- Parser: Typst/conchord (`:typst`) — `[Chord] lyrics` inline syntax for the [conchord](https://typst.app/universe/package/conchord/) Typst package
- Formatter: Typst/conchord (`:typst`) — generates Typst files with `chordify` show rule

## [0.1.3] 2026-02-15
### Added
- `Html*Formatter.css_string/0` for default HTML formatter styles

## [0.1.2] 2026-02-15
### Added
- Formatter: UltimateGuitar (`:ultimate_guitar`) — chords-over-words with `[Section]` headers
- Formatter: LaTeX songs package (`:latex_songs`) — `\beginsong`/`\endsong` format for the [songs](http://songs.sourceforge.net/) LaTeX package

## [0.1.1] 2026-02-15
### Fixed
- Small output format issues


## [0.1.0] 2026-02-15
### Added
- Initial release
- Parsers: ChordPro, ChordsOverWords, UltimateGuitar
- Formatters: Text, ChordPro, ChordsOverWords, HtmlDiv, HtmlTable
- Chord operations: transpose, change key, switch accidentals
- JSON serialization
