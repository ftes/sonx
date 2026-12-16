if Mix.target() == :fuzz do
  defmodule Sonx.Parser.FuzzTest do
    use ExUnit.Case, async: true
    use ExFuzz

    import Sonx.FuzzChecks

    @notes for letter <- ~w(C D E F G A B), mark <- ["", "b", "#", "bb", "##"], do: letter <> mark
    @tonics ~w(Cb Gb Db Ab Eb Bb F C G D A E B F# C# Abm Ebm Bbm Fm Cm Gm Dm Am Em Bm F#m C#m G#m D#m A#m)

    fuzz "chord", input <- string(), seeds: chord_seeds() do
      check_chord(input)
    end

    fuzz "harmony",
         root <- member_of(@notes),
         suffix <- member_of(["", "m", "maj7", "mMaj7", "7", "m7", "sus4", "dim7", "6/9", "7(b9)", "ø7"]),
         bass <- member_of(@notes),
         tonic <- member_of(@tonics),
         delta <- integer(-36..36),
         seeds: harmony_seeds() do
      check_harmony({root, suffix, bass, tonic, delta})
    end

    for format <- Sonx.Fixtures.formats() do
      fuzz Atom.to_string(format), input <- string(), seeds: songs(unquote(format)) do
        round_trip(unquote(format), input)
      end
    end
  end
else
  defmodule Sonx.Parser.SeedTest do
    use ExUnit.Case, async: true

    import Sonx.FuzzChecks

    alias Sonx.Chord

    test "mixed accidentals are double accidentals" do
      for {input, expected} <- [{"F♭b", "Fbb"}, {"Fb♭", "Fbb"}, {"C#♯", "C##"}, {"C♯#", "C##"}] do
        assert Chord.to_string(Chord.parse!(input)) == expected
      end
    end

    test "chord seeds" do
      Enum.each(chord_seeds(), &check_chord/1)
    end

    test "harmony seeds" do
      Enum.each(harmony_seeds(), &check_harmony/1)
    end

    for format <- Sonx.Fixtures.formats() do
      test "#{format} seeds" do
        for input <- songs(unquote(format)), do: round_trip(unquote(format), input)
      end
    end
  end
end
