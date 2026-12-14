defmodule Sonx.Parser.ChordLine do
  @moduledoc """
  Recognizes and aligns chord rows shared by ChordsOverWords and Ultimate Guitar.
  """

  alias Sonx.Chord
  alias Sonx.ChordSheet.{ChordLyricsPair, Tag}

  # ChordSheetJS/src/normalize_mappings/suffix-mapping.txt, bundled with Sonx
  # so neither building nor using the Hex package requires the submodule.
  @external_resource Path.join(__DIR__, "suffix-mapping.txt")
  # Chord.parse/1 consumes the leading flat of b69(#11) and b69sus as part of the root.
  @extra_suffixes ~w[69(#11) 69sus madd9 mMaj7 mmaj7 Δ Δ7 Δ9 Δ11 Δ13]
  @suffixes @external_resource
            |> File.read!()
            |> String.split(~r/[,\s]+/, trim: true)
            |> List.delete("[blank]")
            |> Enum.into(MapSet.new(@extra_suffixes))

  @rhythm ~w(/ | - x)
  @type position :: {String.t(), non_neg_integer()}
  @type row :: {:chords, nonempty_list(position()), String.t() | nil} | {:lyrics, String.t()}

  @doc "Classifies a content line, retaining the original tokens and their grapheme columns."
  @spec parse(String.t()) :: row()
  def parse(line) do
    {tokens, _column} =
      Regex.scan(~r/\G(\s*)(\S+)/u, line, capture: :all_but_first)
      |> Enum.map_reduce(0, fn [space, token], column ->
        start = column + String.length(space)
        {{token, start}, start + String.length(token)}
      end)

    {positions, repeat} = split_repeat(tokens)

    if Enum.any?(positions, fn {token, _} -> token not in @rhythm end) and
         Enum.all?(positions, fn {token, _} -> token in @rhythm or chord?(token) end) do
      {:chords, positions, repeat}
    else
      {:lyrics, line}
    end
  end

  defp split_repeat([]), do: {[], nil}

  defp split_repeat(tokens) do
    {last, _} = List.last(tokens)
    if Regex.match?(~r/^x\d+$/i, last), do: {Enum.drop(tokens, -1), last}, else: {tokens, nil}
  end

  defp chord?(token) when token in ["NC", "N.C."], do: true

  defp chord?(token) do
    case Chord.parse(token) do
      %Chord{root: root, bass: bass, suffix: suffix} when root != nil or bass != nil ->
        valid_case?(root) and valid_case?(bass) and valid_suffix?(suffix)

      _ ->
        false
    end
  end

  # Lowercase Roman numerals denote minor chords. Other lowercase words
  # such as "a", "do" and "la" are much more likely to be lyrics.
  defp valid_case?(nil), do: true
  defp valid_case?(%{type: type}) when type in [:numeral, :numeric], do: true
  defp valid_case?(%{original_key_string: <<first, _::binary>>}), do: first in ?A..?Z

  defp valid_suffix?(nil), do: true

  defp valid_suffix?(suffix) do
    ascii = suffix |> String.replace("♭", "b") |> String.replace("♯", "#")
    MapSet.member?(@suffixes, ascii)
  end

  @doc "Pairs adjacent chords and lyrics. Tags and blank lines are always boundaries."
  @spec pair([row() | Tag.t() | []]) :: [[ChordLyricsPair.t()] | Tag.t()]
  def pair([]), do: []

  def pair([{:chords, [{_, first} | _] = chords, repeat}, {:lyrics, lyrics} | rest]) do
    positions = if first > 0, do: [{"", 0} | chords], else: chords
    [align(positions, lyrics, repeat) | pair(rest)]
  end

  def pair([{:chords, chords, repeat} | rest]), do: [align(chords, "", repeat) | pair(rest)]
  def pair([{:lyrics, lyrics} | rest]), do: [[ChordLyricsPair.new("", lyrics)] | pair(rest)]
  def pair([boundary | rest]), do: [boundary | pair(rest)]

  defp align([{chord, _}], lyrics, repeat) do
    [ChordLyricsPair.new(chord, append_repeat(lyrics, repeat))]
  end

  defp align([{chord, column} | rest], lyrics, repeat) do
    [{_, next_column} | _] = rest
    {fragment, remaining} = String.split_at(lyrics, next_column - column)
    [ChordLyricsPair.new(chord, fragment) | align(rest, remaining, repeat)]
  end

  defp append_repeat(lyrics, nil), do: lyrics
  defp append_repeat("", repeat), do: repeat
  defp append_repeat(lyrics, repeat), do: lyrics <> " " <> repeat
end
