defmodule Sonx.FuzzChecks do
  @moduledoc "Seeds and assertions shared by ordinary ExUnit tests and the optional ExFuzz runner."

  import ExUnit.Assertions

  alias Sonx.{Chord, Key}

  def harmony_seeds, do: [{"F#", "m7", "A", "Bbm", -5}, {"Bbb", "7(b9)", "E##", "F#", 13}]

  def check_chord(input) do
    if chord = Chord.parse(input) do
      reparsed = reparse(chord)
      assert Key.equals?(chord.root, reparsed.root)
      assert Key.equals?(chord.bass, reparsed.bass)
      assert chord.optional == reparsed.optional
    end
  end

  def check_harmony({root, suffix, bass, tonic, delta}) do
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

  def chord_seeds do
    suffixes =
      "lib/sonx/parser/suffix-mapping.txt"
      |> File.read!()
      |> String.split(~r/[,\s]+/, trim: true)
      |> List.delete("[blank]")
      |> Enum.uniq()

    ~w[C F♯m7/A V/vi V/6 F♭b C#♯ Sol7/Si b3m7/5 (vi) /G] ++ Enum.map(suffixes, &("C" <> &1))
  end

  defp reparse(chord), do: chord |> Chord.to_string() |> Chord.parse!()

  def songs(format) do
    for {^format, path} <- Sonx.Fixtures.all(), do: File.read!(path)
  end

  def round_trip(format, input) do
    assert {:ok, song} = Sonx.parse(format, input)
    output = Sonx.format(format, song)
    assert String.valid?(output)
    assert {:ok, _} = Sonx.parse(format, output)
  end
end
