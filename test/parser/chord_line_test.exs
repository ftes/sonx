defmodule Sonx.Parser.ChordLineTest do
  use ExUnit.Case, async: true, parameterize: [%{format: :chords_over_words}, %{format: :ultimate_guitar}]
  use ExUnitProperties

  property "chords stay above their original lyric fragments, with or without a repeat", %{format: format} do
    check all(
            pickup <- member_of(["", "Oh ", "Über ", "🎵 "]),
            cells <- list_of(cell(), min_length: 1, max_length: 8),
            count <- integer(1..99)
          ) do
      expected = if pickup == "", do: cells, else: [{"", pickup} | cells]
      chords = Enum.map_join(expected, fn {chord, text} -> String.pad_trailing(chord, String.length(text)) end)
      lyrics = Enum.map_join(expected, &elem(&1, 1))

      assert pairs(format, "#{chords}\n#{lyrics}") == expected

      repeated = List.update_at(expected, -1, fn {chord, text} -> {chord, "#{text} x#{count}"} end)
      assert pairs(format, "#{chords}x#{count}\n#{lyrics}") == repeated
    end
  end

  property "even short lyrics survive arbitrary spacing and transposition", %{format: format} do
    check all(
            chords <- list_of(chord(), min_length: 1, max_length: 8),
            gap <- member_of([" ", "     ", "\t", "\u2003"]),
            text <- string(:alphanumeric, max_length: 60),
            delta <- integer(-11..11)
          ) do
      lyrics = "♪" <> text
      song = Sonx.parse!(format, Enum.join(chords, gap) <> "\n" <> lyrics)
      assert [line] = song.lines
      assert Enum.map(line.items, & &1.chords) == chords
      assert [transposed] = Sonx.transpose(song, delta).lines
      assert Enum.map_join(transposed.items, & &1.lyrics) == lyrics
    end
  end

  property "one non-musical word anywhere makes the whole row lyrics", %{format: format} do
    check all(
            left <- list_of(chord(), max_length: 6),
            word <- member_of(~w(Ein Go Bob God goodbye 2024)),
            right <- list_of(chord(), max_length: 6)
          ) do
      lyrics = Enum.join(left ++ [word | right], "  ")
      assert pairs(format, "G\n#{lyrics}") == [{"G", lyrics}]
    end
  end

  test "every ChordSheetJS suffix is recognized inside a progression", %{format: format} do
    mapping = File.read!("lib/sonx/parser/suffix-mapping.txt")

    for suffix <- String.split(mapping, ~r/[,\s]+/, trim: true), suffix != "[blank]" do
      assert pairs(format, "F C#{suffix} G") == [{"F", ""}, {"C#{suffix}", ""}, {"G", ""}]
    end
  end

  test "an unknown token keeps the entire line as lyrics, even after transposition", %{format: format} do
    for lyrics <- [
          "Ein endlos weites Feld",
          "A breath from God",
          "Go Go Go",
          "Bob",
          "2024",
          "a",
          "la la la",
          "C words G",
          "C x2 G",
          "C x2 x3",
          "Sing it x2",
          "x2",
          "| / - x"
        ] do
      song = Sonx.parse!(format, "F\n#{lyrics}")
      assert Sonx.format(:chord_pro, song) == "[F]#{lyrics}"
      assert Sonx.format(:chord_pro, Sonx.transpose(song, 2)) == "[G]#{lyrics}"
    end
  end

  test "recognizes complete progressions without dropping or normalizing tokens", %{format: format} do
    for line <- [
          "CM7 Eb(no3) Amadd9 BDim",
          "Fadd9 Faug (C/G) G7(b9) D/F# /F#",
          "Do#m Reb/Sol Fa Si",
          "Imaj7 V/vi vi bVII",
          "V/6 vii°7 viiø7 #iv7b5 C6/9 G7alt Cmaj11",
          "E# F## Gbb B♭♭",
          "1 5/1 6m #4/b3",
          "C | G / - x C",
          "NC N.C. Am"
        ] do
      song = Sonx.parse!(format, line)
      assert [parsed] = song.lines
      assert Enum.map(parsed.items, & &1.chords) == String.split(line)
      assert Enum.all?(parsed.items, &(&1.lyrics == ""))
    end
  end

  test "transposed diminished chords reparse as chords rather than solfège or lyrics", %{format: format} do
    song = format |> Sonx.parse!("Co7/Eb G7") |> Sonx.transpose(2)
    output = Sonx.format(format, song)
    assert pairs(format, output) == [{"Ddim7/F", ""}, {"A7", ""}]
  end

  test "a repeat preserves leading lyrics, spacing and the original marker", %{format: format} do
    song = Sonx.parse!(format, "  Am    G   X12  \nOh hello world")
    assert Sonx.format(:chord_pro, song) == "Oh[Am] hello[G] world X12"
    assert pairs(format, "C     G x2\nHey") == [{"C", "Hey"}, {"G", "x2"}]
    assert pairs(format, "   C   G x2") == [{"C", ""}, {"G", "x2"}]
  end

  test "counts graphemes in both lines and transposes Unicode accidentals", %{format: format} do
    song = Sonx.parse!(format, "CΔ7 F♯m B♭\nCafe\u0301 au lait")
    assert Sonx.format(:chord_pro, song) == "[CΔ7]Cafe\u0301[F♯m] au [B♭]lait"
    assert Sonx.format(:chord_pro, Sonx.transpose(song, 2)) == "[DΔ7]Cafe\u0301[G#m] au [C]lait"
  end

  test "only the final chord row takes lyrics and each repeat is applied once", %{format: format} do
    song = Sonx.parse!(format, "Am G x2\nC | G\nOh hello\nN.C.\nSpoken intro\nNC x3")
    assert Sonx.format(:chord_pro, song) == "[Am][G]x2\n[C]Oh[|] h[G]ello\n[N.C.]Spoken intro\n[NC]x3"

    assert Sonx.format(:chord_pro, Sonx.transpose(song, 2)) ==
             "[Bm][A]x2\n[D]Oh[|] h[A]ello\n[N.C.]Spoken intro\n[NC]x3"
  end

  test "blank lines and section headers break pairing", %{format: format} do
    header = if format == :ultimate_guitar, do: "[Verse]", else: "Verse:"
    song = Sonx.parse!(format, "C\n\nD\n#{header}\nG\nHello")
    assert [c, blank, d, section, lyric | _] = song.lines
    assert [%{chords: "C", lyrics: ""}] = c.items
    assert blank.items == []
    assert [%{chords: "D", lyrics: ""}] = d.items
    assert [%{name: "start_of_verse"}] = section.items
    assert [%{chords: "G", lyrics: "Hello"}] = lyric.items
  end

  defp pairs(format, input) do
    assert [line] = Sonx.parse!(format, input).lines
    Enum.map(line.items, &{&1.chords, &1.lyrics})
  end

  defp chord do
    member_of(~w[C Am7 D/F# (G) B♭ F♯m CΔ7 G7(b9) Sol#m IV vi 5/1 N.C. NC])
  end

  # Generate the expected alignment first, then render the input from it.
  defp cell do
    gen all(
          chord <- chord(),
          gap <- integer(1..6),
          text <- list_of(member_of(["ä", "e\u0301", "歌", "🎵", "r"]), length: String.length(chord) + gap)
        ) do
      {chord, Enum.join(text)}
    end
  end
end
