# Sonx

- `Sonx.parse(format, text)` returns `{:ok, song}` or `{:error, reason}`.
  `Sonx.format(format, song, opts)` returns a string. `:text` is output-only.
- In `:chords_over_words` and `:ultimate_guitar`, preserve spaces for alignment.
  One unknown word makes the whole line lyrics, but `I Am` reads as chords.
  Use `:chord_pro` to make the distinction explicit: `[G]I Am`.
- `Sonx.transpose(song, semitones)` works without a key. `Sonx.change_key/2`
  raises without a key directive and preserves major or minor mode.
  Both leave relative degrees unchanged.
- For Unicode accidentals in `:chord_pro`, `:latex_songs` or `:typst` output,
  pass both `normalize_chords: true` and `unicode_accidentals: true`.
- `Sonx.Chord.parse/1` returns a chord struct or `nil`, not a tagged tuple.
  Pass the struct to `Sonx.Chord.to_chord_symbol(chord, reference_key)`.
