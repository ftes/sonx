defmodule Sonx.Parser.FuzzTest do
  use ExUnit.Case, async: true
  use ExFuzz

  alias Sonx.Chord

  fuzz "chord", input <- string(), seeds: ~w(C F♯m7/A V/vi V/6 Bbmaj7 Dsus4 F♭b C#♯) do
    if chord = Chord.parse(input) do
      assert %Chord{} = reparsed = Chord.parse(Chord.to_string(chord))
      assert Sonx.Key.equals?(chord.root, reparsed.root)
      assert Sonx.Key.equals?(chord.bass, reparsed.bass)
    end
  end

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
