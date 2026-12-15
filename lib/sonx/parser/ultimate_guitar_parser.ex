defmodule Sonx.Parser.UltimateGuitarParser do
  @moduledoc """
  Parses Ultimate Guitar format chord sheets.

  Ultimate Guitar uses a format similar to ChordsOverWords but with
  section markers in square brackets: `[Verse]`, `[Chorus]`, etc.

  Example:
      [Verse]
      C         G/B
      Two bikes lean against the rail
      Am                F
      Heads we stay and tails we sail

      [Chorus]
      F           G7
      Last ferry, off you go
  """

  @behaviour Sonx.Parser

  alias Sonx.ChordSheet.{Song, Tag}
  alias Sonx.Parser.ChordLine
  alias Sonx.SongBuilder

  @impl true
  @spec parse(String.t(), keyword()) :: {:ok, Song.t()} | {:error, term()}
  def parse(input, _opts \\ []) do
    song = do_parse(input)
    {:ok, song}
  rescue
    e -> {:error, Exception.message(e)}
  end

  @doc "Parses or raises."
  @spec parse!(String.t(), keyword()) :: Song.t()
  def parse!(input, opts \\ []) do
    case parse(input, opts) do
      {:ok, song} -> song
      {:error, reason} -> raise "UltimateGuitar parse error: #{reason}"
    end
  end

  # --- Core ---

  defp do_parse(input) do
    input
    |> String.split(~r/\r\n?|\n/)
    |> Enum.map(&parse_line/1)
    |> ChordLine.pair()
    |> Enum.reduce(SongBuilder.new(), &add_line/2)
    |> end_section()
    |> SongBuilder.build()
  end

  defp parse_line(line) do
    trimmed = String.trim(line)

    cond do
      trimmed == "" ->
        []

      match = Regex.run(~r/^\[([^\]]+)\]$/, trimmed) ->
        [_, label] = match
        section_tag(label)

      true ->
        ChordLine.parse(line)
    end
  end

  defp add_line([], builder), do: builder |> end_section() |> SongBuilder.add_line()

  defp add_line(%Tag{} = tag, builder) do
    builder |> end_section() |> SongBuilder.add_line() |> SongBuilder.add_item(tag)
  end

  defp add_line(pairs, builder) do
    Enum.reduce(pairs, SongBuilder.add_line(builder), &SongBuilder.add_item(&2, &1))
  end

  # --- Section helpers ---

  defp section_tag(label) do
    cond do
      Regex.match?(~r/^Verse/i, label) ->
        Tag.new("start_of_verse", label)

      Regex.match?(~r/^Chorus/i, label) ->
        Tag.new("start_of_chorus", label)

      Regex.match?(~r/^Bridge/i, label) ->
        Tag.new("start_of_bridge", label)

      Regex.match?(~r/^(Intro|Outro|Instrumental|Interlude|Solo|Pre-Chorus)(?:\s+\d+)?$/i, label) ->
        Tag.new("start_of_part", label)

      true ->
        Tag.new("comment", label)
    end
  end

  defp end_section(%SongBuilder{section_type: :none} = builder), do: builder

  defp end_section(builder) do
    builder
    |> SongBuilder.add_line()
    |> SongBuilder.add_item(Tag.new("end_of_#{builder.section_type}", ""))
  end
end
