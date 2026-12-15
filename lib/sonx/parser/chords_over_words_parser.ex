defmodule Sonx.Parser.ChordsOverWordsParser do
  @moduledoc """
  Parses chord sheets in "chords over words" format.

  Supports:
  - Chords on one line, lyrics on the next
  - Optional YAML-style frontmatter delimited by `---`
  - ChordPro directives embedded in the text
  - Section headers like `Verse:` or `Chorus:`

  Example input:
      ---
      title: Last Ferry
      key: C
      ---
      Verse:
      C         G/B
      Two bikes lean against the rail
      Am                F
      Heads we stay and tails we sail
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
      {:error, reason} -> raise "ChordsOverWords parse error: #{reason}"
    end
  end

  # --- Core parsing ---

  defp do_parse(input) do
    {metadata, content_lines} = input |> String.split(~r/\r\n?|\n/) |> extract_frontmatter()

    builder =
      Enum.reduce(metadata, SongBuilder.new(), fn {key, value}, builder ->
        add_line(Tag.new(key, value), builder)
      end)

    content_lines
    |> Enum.map(&parse_line/1)
    |> ChordLine.pair()
    |> Enum.reduce(builder, &add_line/2)
    |> SongBuilder.build()
  end

  defp add_line(%Tag{} = tag, builder) do
    builder |> SongBuilder.add_line() |> SongBuilder.add_item(tag)
  end

  defp add_line(pairs, builder) do
    Enum.reduce(pairs, SongBuilder.add_line(builder), &SongBuilder.add_item(&2, &1))
  end

  # --- Frontmatter ---

  defp extract_frontmatter(["---" | rest]) do
    case Enum.find_index(rest, &(&1 == "---")) do
      nil ->
        {[], ["---" | rest]}

      idx ->
        frontmatter_lines = Enum.take(rest, idx)
        content_lines = Enum.drop(rest, idx + 1)
        metadata = parse_frontmatter(frontmatter_lines)
        {metadata, content_lines}
    end
  end

  defp extract_frontmatter(lines), do: {[], lines}

  defp parse_frontmatter(lines) do
    Enum.flat_map(lines, fn line ->
      case String.split(line, ":", parts: 2) do
        [key, value] ->
          [{String.trim(key), String.trim(value)}]

        _ ->
          []
      end
    end)
  end

  # --- Content processing ---

  @section_header_regex ~r/^([A-Za-z][A-Za-z0-9 ]*):$/
  @directive_regex ~r/^\{([^}]*)\}$/

  defp parse_line(line) do
    trimmed = String.trim(line)

    cond do
      trimmed == "" ->
        []

      match = Regex.run(@directive_regex, trimmed) ->
        [_, inner] = match
        parse_directive(inner)

      match = Regex.run(@section_header_regex, trimmed) ->
        [_, name] = match
        Tag.new(section_name_to_tag(name), name)

      true ->
        ChordLine.parse(line)
    end
  end

  # --- Directive parsing ---

  @tag_with_value_regex ~r/^([a-zA-Z_][a-zA-Z0-9_]*)(?:\s*:\s*(.*))?$/

  defp parse_directive(inner) do
    trimmed = String.trim(inner)

    case Regex.run(@tag_with_value_regex, trimmed) do
      [_, name, value] -> Tag.new(name, String.trim(value))
      [_, name] -> Tag.new(name)
      _ -> Tag.new(trimmed)
    end
  end

  # --- Section name mapping ---

  @section_map %{
    "verse" => "start_of_verse",
    "chorus" => "start_of_chorus",
    "bridge" => "start_of_bridge",
    "tab" => "start_of_tab",
    "grid" => "start_of_grid",
    "intro" => "start_of_part",
    "outro" => "start_of_part",
    "pre-chorus" => "start_of_part",
    "interlude" => "start_of_part",
    "instrumental" => "start_of_part"
  }

  defp section_name_to_tag(name) do
    lower = String.downcase(String.trim(name))
    # Strip trailing numbers/spaces: "Verse 1" -> "verse"
    base = Regex.replace(~r/\s*\d+$/, lower, "")
    Map.get(@section_map, base, "start_of_part")
  end
end
