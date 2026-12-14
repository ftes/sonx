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
  @type cell :: {String.t(), non_neg_integer()}
  @type row :: {:chords, nonempty_list(cell()), String.t() | nil} | {:lyrics, String.t()}

  @doc false
  def suffixes, do: @suffixes

  @doc "Classifies a content line, retaining each chord and the width of its cell."
  @spec parse(String.t()) :: row()
  def parse(line) do
    # A chord owns the space up to the next chord. Initial whitespace is
    # an empty chord over the pickup, measured in the same units as the lyrics.
    cells = for [span, chord] <- Regex.scan(~r/(\S+|^)\s*/u, line), do: {chord, String.length(span)}
    {cells, repeat} = split_repeat(cells)
    chords = for {token, _} <- cells, token != "" and token not in @rhythm, do: token

    if chords != [] and Enum.all?(chords, &chord?/1) do
      {:chords, cells, repeat}
    else
      {:lyrics, line}
    end
  end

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

  def pair([{:chords, cells, repeat}, {:lyrics, lyrics} | rest]) do
    [align(cells, lyrics, repeat) | pair(rest)]
  end

  def pair([{:chords, cells, repeat} | rest]), do: [align(cells, "", repeat) | pair(rest)]
  def pair([{:lyrics, lyrics} | rest]), do: [[ChordLyricsPair.new("", lyrics)] | pair(rest)]
  def pair([boundary | rest]), do: [boundary | pair(rest)]

  defp align([{"", _} | rest], "", repeat), do: align(rest, "", repeat)

  defp align([{chord, _}], lyrics, repeat) do
    [ChordLyricsPair.new(chord, append_repeat(lyrics, repeat))]
  end

  defp align([{chord, width} | rest], lyrics, repeat) do
    {fragment, remaining} = String.split_at(lyrics, width)
    [ChordLyricsPair.new(chord, fragment) | align(rest, remaining, repeat)]
  end

  defp append_repeat(lyrics, nil), do: lyrics
  defp append_repeat("", repeat), do: repeat
  defp append_repeat(lyrics, repeat), do: lyrics <> " " <> repeat
end
