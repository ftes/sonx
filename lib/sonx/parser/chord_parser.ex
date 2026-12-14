defmodule Sonx.Parser.ChordParser do
  @moduledoc """
  Parses individual chords in symbol, solfege, numeric and Roman numeral notation.
  """

  import NimbleParsec

  alias Sonx.{Chord, Key}

  accidental =
    choice([
      string("##"),
      string("bb"),
      string("♯♯") |> replace("##"),
      string("♭♭") |> replace("bb"),
      string("#"),
      string("b"),
      string("♯") |> replace("#"),
      string("♭") |> replace("b")
    ])

  # Match longer names first. Fadd9 and Faug start with F, not Fa.
  solfege =
    choice([
      choice(Enum.map(~w(Sol sol Do do Re re Mi mi La la Si si), &string/1)),
      choice([string("Fa"), string("fa")])
      |> lookahead_not(choice(Enum.map(~w(dd DD ug UG), &string/1)))
    ])

  numeral = choice(Enum.map(~w(III iii VII vii II ii IV iv VI vi I i V v), &string/1))

  notes = [
    numeral: optional(accidental) |> concat(numeral),
    numeric: optional(accidental) |> ascii_string([?1..?7], 1),
    solfege: solfege |> optional(accidental),
    symbol: ascii_string([?A..?G, ?a..?g], 1) |> optional(accidental)
  ]

  # Explicitly marked chords allow custom suffixes. ChordLine restricts
  # these to known spellings when a token could also be a lyric.
  extension = utf8_string([?a..?z, ?A..?Z, ?0..?9, ?#, ?+, ?-, ?♭, ?♯, ?Δ, ?°, ?ø], min: 1)

  suffix =
    optional(string("6/9"))
    |> repeat(choice([extension, string("(") |> concat(extension) |> string(")")]))
    |> reduce({Enum, :join, [""]})

  # In Roman notation V/vi is an applied chord and V/6 specifies a bass.
  variants =
    for {type, note} <- notes do
      note = reduce(note, {Enum, :join, [""]})
      bass = ignore(string("/")) |> concat(note)

      slash =
        if type == :numeral do
          numeric = ignore(string("/")) |> concat(notes[:numeric]) |> reduce({Enum, :join, [""]})
          choice([bass, numeric])
        else
          bass
        end

      rooted = note |> concat(suffix) |> optional(slash)
      choice([rooted, bass]) |> reduce({:build_chord, [type]})
    end

  chord = choice(variants)
  wrapped = ignore(string("(")) |> concat(chord) |> ignore(string(")")) |> map({:mark_optional, []})

  defparsec(:parse_chord, choice([wrapped, chord]) |> eos())

  @doc "Returns the chord, or nil if the whole string cannot be parsed."
  @spec parse(String.t()) :: Chord.t() | nil
  def parse(input) do
    case parse_chord(String.trim(input)) do
      {:ok, [chord], "", _, _, _} -> chord
      _ -> nil
    end
  end

  @doc "Parses a chord string or raises."
  @spec parse!(String.t()) :: Chord.t()
  def parse!(input), do: parse(input) || raise("Failed to parse chord: #{inspect(input)}")

  defp mark_optional(chord), do: %{chord | optional: true}

  defp build_chord([bass], _type), do: %Chord{bass: Key.parse(bass)}

  defp build_chord([root, suffix | bass], type) do
    key = Key.parse!(root)
    suffix = normalize_suffix(suffix)
    minor? = if type == :numeral, do: key.minor, else: Chord.minor_suffix?(suffix)
    %Chord{root: %{key | minor: minor?}, suffix: suffix, bass: Key.parse(List.first(bass))}
  end

  defp normalize_suffix(""), do: nil

  defp normalize_suffix(<<quality::binary-size(3), rest::binary>>) when quality in ~w(Dim DIM Aug AUG) do
    String.downcase(quality) <> rest
  end

  defp normalize_suffix(suffix), do: suffix
end
