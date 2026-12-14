# Sonx

- Parse once with `Sonx.parse(format, text)` and handle `{:ok, song}` or `{:error, reason}`.
  Use `Sonx.parse!/2` for known-good input. Pass the song to `Sonx.format(format, song)`.
- Use `:chord_pro` for explicit inline chords. With `:chords_over_words` or
  `:ultimate_guitar`, keep spacing intact: chord positions align with the following lyrics.
- Use `Sonx.transpose(song, semitones)` for a shift or `Sonx.change_key(song, "Gb")`
  to choose a destination spelling. `change_key/2` raises without a key directive
  and preserves the song's major or minor mode.
- For Unicode accidentals in ChordPro, LaTeX or Typst output, pass both
  `normalize_chords: true` and `unicode_accidentals: true` to `Sonx.format/3`.
- Resolve relative chords with `Sonx.Chord.to_chord_symbol(chord, key)`. In minor keys,
  Roman numerals count from the tonic and Nashville numbers from the relative major.
  `V/vi` is an applied chord; `V/6` specifies a bass degree.
