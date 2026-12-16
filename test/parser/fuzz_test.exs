defmodule Sonx.Parser.FuzzTest do
  use ExUnit.Case, async: true
  use ExFuzz

  alias Sonx.{Chord, Key}

  @notes for letter <- ~w(C D E F G A B), mark <- ["", "b", "#", "bb", "##"], do: letter <> mark
  @tonics ~w(Cb Gb Db Ab Eb Bb F C G D A E B F# C# Abm Ebm Bbm Fm Cm Gm Dm Am Em Bm F#m C#m G#m D#m A#m)

  test "mixed accidentals are double accidentals" do
    for {input, expected} <- [{"F♭b", "Fbb"}, {"Fb♭", "Fbb"}, {"C#♯", "C##"}, {"C♯#", "C##"}] do
      assert Chord.to_string(Chord.parse!(input)) == expected
    end
  end

  fuzz "chord", input <- string(), seeds: chord_seeds() do
    if chord = Chord.parse(input) do
      reparsed = reparse(chord)
      assert Key.equals?(chord.root, reparsed.root)
      assert Key.equals?(chord.bass, reparsed.bass)
      assert chord.optional == reparsed.optional
    end
  end

  fuzz "harmony",
       root <- member_of(@notes),
       suffix <- member_of(["", "m", "maj7", "mMaj7", "7", "m7", "sus4", "dim7", "6/9", "7(b9)", "ø7"]),
       bass <- member_of(@notes),
       tonic <- member_of(@tonics),
       delta <- integer(-36..36),
       seeds: [{"F#", "m7", "A", "Bbm", -5}, {"Bbb", "7(b9)", "E##", "F#", 13}] do
    chord = Chord.parse!("(#{root}#{suffix}/#{bass})")
    moved = chord |> Chord.transpose(delta) |> reparse()
    assert Key.distance(root, moved.root) == Integer.mod(delta, 12)
    assert Key.distance(bass, moved.bass) == Integer.mod(delta, 12)
    assert moved.suffix == chord.suffix
    assert moved.optional

    for {type, convert} <- [
          solfege: &Chord.to_chord_solfege/2,
          numeric: &Chord.to_numeric/2,
          numeral: &Chord.to_numeral/2
        ] do
      converted = chord |> convert.(tonic) |> reparse()
      assert converted.root.type == type
      restored = Chord.to_chord_symbol(converted, tonic)
      assert Key.distance(root, restored.root) == 0
      assert Key.distance(bass, restored.bass) == 0
      assert restored.suffix == chord.suffix
      assert restored.optional
    end
  end

  defp chord_seeds do
    suffixes =
      "lib/sonx/parser/suffix-mapping.txt"
      |> File.read!()
      |> String.split(~r/[,\s]+/, trim: true)
      |> List.delete("[blank]")
      |> Enum.uniq()

    ~w[C F♯m7/A V/vi V/6 F♭b C#♯ Sol7/Si b3m7/5 (vi) /G] ++ Enum.map(suffixes, &("C" <> &1))
  end

  defp reparse(chord), do: chord |> Chord.to_string() |> Chord.parse!()

  fuzz "chord_pro", input <- string(), seeds: songs(:chord_pro) do
    round_trip(:chord_pro, input)
  end

  fuzz "typst", input <- string(), seeds: songs(:typst) do
    round_trip(:typst, input)
  end

  fuzz "latex_songs", input <- string(), seeds: songs(:latex_songs) do
    round_trip(:latex_songs, input)
  end

  fuzz "chords_over_words", input <- string(), seeds: songs(:chords_over_words) do
    round_trip(:chords_over_words, input)
  end

  fuzz "ultimate_guitar", input <- string(), seeds: songs(:ultimate_guitar) do
    round_trip(:ultimate_guitar, input)
  end

  defp songs(format) do
    for {^format, path} <- Sonx.Fixtures.all(), do: File.read!(path)
  end

  defp round_trip(format, input) do
    assert {:ok, song} = Sonx.parse(format, input)
    output = Sonx.format(format, song)
    assert String.valid?(output)
    assert {:ok, _} = Sonx.parse(format, output)
  end
end
