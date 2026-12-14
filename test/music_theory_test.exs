defmodule Sonx.MusicTheoryTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Sonx.{Chord, Key}

  # Independent oracle: key signatures in circle-of-fifths order, not semitone arithmetic.
  @major ~w(Cb Gb Db Ab Eb Bb F C G D A E B F# C#)
  @minor ~w(Abm Ebm Bbm Fm Cm Gm Dm Am Em Bm F#m C#m G#m D#m A#m)
  @letters ~w(C D E F G A B)
  @degrees ~w(I II III IV V VI VII)
  @marks %{-2 => "bb", -1 => "b", 0 => "", 1 => "#", 2 => "##"}

  test "all seven degrees and their alterations in the 30 major and natural minor signatures" do
    for keys <- [@major, @minor],
        {tonic, fifths} <- Enum.with_index(keys, -7),
        {degree, step} <- Enum.with_index(@degrees),
        alteration <- -1..1 do
      order = if fifths < 0, do: ~w(B E A D G C F), else: ~w(F C G D A E B)
      start = Enum.find_index(@letters, &(&1 == String.first(tonic)))
      letter = Enum.at(@letters, rem(start + step, 7))
      in_signature? = letter in Enum.take(order, abs(fifths))
      offset = if in_signature?, do: div(fifths, abs(fifths)), else: 0
      expected = letter <> @marks[offset + alteration]
      roman = @marks[alteration] <> degree

      assert symbol(roman, tonic) == expected, "#{roman} in #{tonic} should be #{expected}"
      assert render(expected, :numeral, tonic) == roman
      assert symbol(String.downcase(roman), tonic) == expected <> "m"
    end
  end

  test "Nashville numbers use the relative major; Roman numerals use the tonic" do
    assert symbol("6m", "C") == "Am"
    assert symbol("6m", "Am") == "Am"
    assert symbol("i", "Am") == "Am"
    assert symbol("III", "Am") == "C"
    assert render("6m", :numeral, "Am") == "i"
    assert render("i", :numeric, "Am") == "6m"
    assert Key.effective_grade(Key.parse!("vi")) == Key.effective_grade(Key.parse!("VI"))
  end

  test "fixed do, bass-only notes and applied chords" do
    assert render("C/E", :solfege, "D") == "Do/Mi"
    assert symbol("Do/Mi", "D") == "C/E"
    assert symbol("/3", "D") == "/F#"
    assert symbol("/vi", "C") == "/A"
    assert symbol("V/vi", "C") == "E"
    assert symbol("V7/V", "C") == "D7"
    assert symbol("5/6", "C") == "G/A"
    assert symbol("V/6", "C") == "G/A"
    assert symbol("V/6", "Am") == "E/F"
    assert render("E/F", :numeral, "Am") == "V/6"
    assert Sonx.ChordDiagrams.lookup_frets("/E") == nil
  end

  test "quality markers survive rendering and reparsing" do
    assert Chord.minor?(Chord.parse!("C-7"))
    assert render("Am7", :numeral, "C") == "vi7"
    assert render("Am7", :numeric, "C") == "6m7"
    assert symbol("ivmaj7", "C") == "FmMaj7"
    assert symbol("viidim7", "C") == "Bdim7"
    assert symbol("vii°7", "C") == "B°7"
    assert symbol("viiø7", "C") == "Bø7"
    refute Chord.minor?(Chord.parse!("vii°7"))
  end

  test "changing key preserves diatonic spelling, including slash bass and enharmonic keys" do
    song = Sonx.parse!(:chord_pro, "{key: C}\n[C/E][F][G/B][Am]")
    assert Sonx.get_chords(Sonx.change_key(song, "F")) == ~w(F/A Bb C/E Dm)
    assert Sonx.get_chords(Sonx.change_key(song, "F#")) == ~w(F#/A# B C#/E# D#m)
    assert Sonx.get_chords(Sonx.change_key(song, "Gb")) == ~w(Gb/Bb Cb Db/F Ebm)
    assert Sonx.get_chords(Sonx.transpose(song, 3)) == ~w(Eb/G Ab Bb/D Cm)
    assert Sonx.get_chords(Sonx.transpose(song, 6, accidental: :flat)) == ~w(Gb/Bb Cb Db/F Ebm)
    assert Sonx.key(Sonx.change_key(song, "Gb")) == "Gb"
  end

  property "transposition moves the root and bass by the same number of semitones" do
    check all(
            root <- member_of(@major),
            bass <- member_of(@major),
            tonic <- member_of(@major ++ @minor),
            delta <- integer(-36..36)
          ) do
      song = Sonx.parse!(:chord_pro, "{key: #{tonic}}\n[(#{root}m7/#{bass})]Hello")
      [result] = song |> Sonx.transpose(delta) |> Sonx.get_chords()
      assert %Chord{optional: true, suffix: "m7"} = moved = Chord.parse!(result)
      assert Key.distance(root, moved.root) == Integer.mod(delta, 12)
      assert Key.distance(bass, moved.bass) == Integer.mod(delta, 12)
    end
  end

  property "transposing a song leaves relative chords alone, including case and bass" do
    check all(delta <- integer(-36..36), tonic <- member_of(@major ++ @minor)) do
      chords = ~w(I V vi IV bVII V/vi 6m7 5/1 /3)
      song = Sonx.parse!(:chord_pro, "{key: #{tonic}}\n" <> Enum.map_join(chords, &"[#{&1}]"))
      result = Sonx.transpose(song, delta)
      assert Sonx.get_chords(result) == chords
      assert Key.distance(tonic, Sonx.key(result)) == Integer.mod(delta, 12)
    end
  end

  property "converting to degrees and reparsing preserves roots, quality and bass" do
    check all(
            tonic <- member_of(@major ++ @minor),
            root <- member_of(@letters),
            suffix <- member_of(["", "m", "7", "m7", "maj7", "mMaj7", "sus4", "dim7"]),
            bass <- member_of(@letters),
            type <- member_of([:numeric, :numeral])
          ) do
      name = "#{root}#{suffix}/#{bass}"
      assert name |> render(type, tonic) |> symbol(tonic) == name
    end
  end

  defp symbol(name, tonic), do: render(name, :symbol, tonic)

  defp render(name, type, tonic) do
    chord = Chord.parse!(name)

    case type do
      :symbol -> Chord.to_chord_symbol(chord, tonic)
      :solfege -> Chord.to_chord_solfege(chord, tonic)
      :numeric -> Chord.to_numeric(chord, tonic)
      :numeral -> Chord.to_numeral(chord, tonic)
    end
    |> Chord.to_string()
  end
end
