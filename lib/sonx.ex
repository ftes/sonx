defmodule Sonx do
  @moduledoc """
  Main entry point for parsing and formatting chord sheets.

  See the [README](README.md) for supported formats, installation, and usage examples.

  ## Examples

      iex> line = "[C]Two bikes [G/B]lean against the rail"
      iex> {:ok, song} = Sonx.parse(:chord_pro, "{title: Last Ferry}\\n{key: C}\\n" <> line)
      iex> Sonx.title(song)
      "Last Ferry"
      iex> Sonx.get_chords(song)
      ["C", "G/B"]
      iex> Sonx.format(:text, song)
      "Last Ferry\\n\\nC         G/B\\nTwo bikes lean against the rail"

      iex> {:ok, song} = Sonx.parse(:chord_pro, "{key: C}\\n[C]Two bikes [G/B]lean against the rail")
      iex> transposed = Sonx.transpose(song, 3)
      iex> Sonx.get_chords(transposed)
      ["Eb", "Bb/D"]
      iex> changed = Sonx.change_key(song, "G")
      iex> Sonx.get_chords(changed)
      ["G", "D/F#"]

      iex> {:ok, song} = Sonx.parse(:chord_pro, "{title: Last Ferry}\\n[C]Two bikes")
      iex> json = Sonx.to_json(song)
      iex> {:ok, restored} = Sonx.from_json(json)
      iex> Sonx.title(restored)
      "Last Ferry"
  """

  alias Sonx.ChordSheet.Metadata
  alias Sonx.ChordSheet.Song

  alias Sonx.Formatter.{
    ChordProFormatter,
    ChordsOverWordsFormatter,
    HtmlDivFormatter,
    HtmlTableFormatter,
    LatexSongsFormatter,
    TextFormatter,
    TypstFormatter,
    UltimateGuitarFormatter
  }

  alias Sonx.Key

  alias Sonx.Parser.{
    ChordProParser,
    ChordsOverWordsParser,
    LatexSongsParser,
    TypstParser,
    UltimateGuitarParser
  }

  alias Sonx.Serializer

  @formatter_schema [
    unicode_accidentals: [
      type: :boolean,
      default: false,
      doc: "Use unicode accidentals (sharp/flat)"
    ],
    normalize_chords: [
      type: :boolean,
      default: false,
      doc: "Normalize chord formatting"
    ],
    evaluate: [
      type: :boolean,
      default: false,
      doc: "Evaluate ternary meta expressions"
    ],
    chord_diagrams: [
      type: {:or, [:boolean, :keyword_list]},
      default: false,
      doc:
        "Include guitar chord diagrams (`:latex_songs` and `:typst` formatters only). Pass `true` or a keyword list of formatter-specific options (e.g., `[n: 6]` for Typst)."
    ],
    css_classes: [
      type: {:map, :atom, :string},
      default: %{},
      doc: "Custom CSS class map (HTML formatters)"
    ]
  ]

  @type parser_format() :: :chord_pro | :chords_over_words | :ultimate_guitar | :typst | :latex_songs
  @type formatter_format() ::
          :text
          | :chord_pro
          | :chords_over_words
          | :html_div
          | :html_table
          | :ultimate_guitar
          | :latex_songs
          | :typst

  # --- Parsing ---

  @doc """
  Parses a chord sheet string in the given format into a Song.

  ## Examples

      iex> {:ok, song} = Sonx.parse(:chord_pro, "{title: Last Ferry}\\n[C]Two bikes")
      iex> Sonx.title(song)
      "Last Ferry"

      iex> {:ok, song} = Sonx.parse(:chords_over_words, "C\\nTwo bikes")
      iex> Sonx.get_chords(song)
      ["C"]

      iex> {:ok, song} = Sonx.parse(:ultimate_guitar, "[Verse]\\nC\\nTwo bikes")
      iex> Sonx.get_chords(song)
      ["C"]
  """
  @spec parse(parser_format(), String.t(), keyword()) :: {:ok, Song.t()} | {:error, term()}
  def parse(format, input, opts \\ [])

  def parse(:chord_pro, input, opts), do: ChordProParser.parse(input, opts)
  def parse(:chords_over_words, input, opts), do: ChordsOverWordsParser.parse(input, opts)
  def parse(:ultimate_guitar, input, opts), do: UltimateGuitarParser.parse(input, opts)
  def parse(:typst, input, opts), do: TypstParser.parse(input, opts)
  def parse(:latex_songs, input, opts), do: LatexSongsParser.parse(input, opts)

  @doc """
  Parses a chord sheet string, raising on error.
  """
  @spec parse!(parser_format(), String.t(), keyword()) :: Song.t()
  def parse!(format, input, opts \\ []) do
    case parse(format, input, opts) do
      {:ok, song} -> song
      {:error, reason} -> raise "Parse error (#{format}): #{reason}"
    end
  end

  # --- Formatting ---

  @doc """
  Formats a Song into a string in the given output format.

  ## Options

  - `:normalize_chords` — Parse and reformat chord names in `:chord_pro`, `:latex_songs`
    and `:typst` output (default: false). Text and HTML formats always do this.
  - `:unicode_accidentals` — Render ♯ and ♭ instead of `#` and `b` (default: false).
    For `:chord_pro`, `:latex_songs` and `:typst`, also set `normalize_chords: true`.
  - `:evaluate` — Evaluate ternary expressions in `:chord_pro`, `:latex_songs` and
    `:typst` output (default: false). Text and HTML formats always evaluate them.
  - `:css_classes` — Custom CSS class map (HTML formatters only)
  - `:chord_diagrams` — Include guitar chord diagrams (`:latex_songs` and `:typst` only; default: false).
    Pass `true` for defaults, or a keyword list of formatter-specific options (e.g., `[n: 6]` for Typst).

  ## Examples

      iex> {:ok, song} = Sonx.parse(:chord_pro, "{title: Last Ferry}\\n[C]Two bikes [G/B]lean against the rail")
      iex> Sonx.format(:text, song)
      "Last Ferry\\n\\nC         G/B\\nTwo bikes lean against the rail"

      iex> {:ok, song} = Sonx.parse(:chord_pro, "[C]Two bikes")
      iex> Sonx.format(:chord_pro, song)
      "[C]Two bikes"

      iex> song = Sonx.parse!(:chord_pro, "[F#]Two bikes [C#/E#]lean against the rail")
      iex> Sonx.format(:chord_pro, song, normalize_chords: true, unicode_accidentals: true)
      "[F♯]Two bikes [C♯/E♯]lean against the rail"
  """
  @spec format(formatter_format(), Song.t(), keyword()) :: String.t()
  def format(format, song, opts \\ []) do
    opts = NimbleOptions.validate!(opts, @formatter_schema)
    do_format(format, song, opts)
  end

  defp do_format(:text, song, opts), do: TextFormatter.format(song, opts)
  defp do_format(:chord_pro, song, opts), do: ChordProFormatter.format(song, opts)
  defp do_format(:chords_over_words, song, opts), do: ChordsOverWordsFormatter.format(song, opts)
  defp do_format(:html_div, song, opts), do: HtmlDivFormatter.format(song, opts)
  defp do_format(:html_table, song, opts), do: HtmlTableFormatter.format(song, opts)
  defp do_format(:ultimate_guitar, song, opts), do: UltimateGuitarFormatter.format(song, opts)
  defp do_format(:latex_songs, song, opts), do: LatexSongsFormatter.format(song, opts)
  defp do_format(:typst, song, opts), do: TypstFormatter.format(song, opts)

  # --- Chord Operations ---

  @doc """
  Transposes the song by the given number of semitones.

  With a key directive, pass `accidental: :flat` or `accidental: :sharp` to
  prefer a spelling for the new tonic. Roman and Nashville degrees stay relative.

  ## Examples

      iex> {:ok, song} = Sonx.parse(:chord_pro, "{key: C}\\n[C]You flip a [G]silver dime")
      iex> transposed = Sonx.transpose(song, 2)
      iex> Sonx.key(transposed)
      "D"
      iex> Sonx.get_chords(transposed)
      ["D", "A"]
  """
  @spec transpose(Song.t(), integer(), keyword()) :: Song.t()
  defdelegate transpose(song, delta, opts \\ []), to: Song

  @doc """
  Transposes the song to the target tonic, preserving its original major or minor mode.

  Raises `RuntimeError` if the song has no key directive.

  ## Examples

      iex> {:ok, song} = Sonx.parse(:chord_pro, "{key: C}\\n[C]Take the moon in [Am]tow")
      iex> changed = Sonx.change_key(song, "G")
      iex> Sonx.key(changed)
      "G"
      iex> Sonx.get_chords(changed)
      ["G", "Em"]
      iex> Sonx.key(Sonx.change_key(song, "Am"))
      "A"
  """
  @spec change_key(Song.t(), String.t() | Key.t()) :: Song.t()
  defdelegate change_key(song, new_key), to: Song

  @doc """
  Switches all chords in the song to use the given accidental (`:sharp` or `:flat`).

  ## Examples

      iex> {:ok, song} = Sonx.parse(:chord_pro, "[C#]Two bikes")
      iex> flat = Sonx.use_accidental(song, :flat)
      iex> Sonx.get_chords(flat)
      ["Db"]
  """
  @spec use_accidental(Song.t(), Key.accidental()) :: Song.t()
  defdelegate use_accidental(song, accidental), to: Song

  # --- Chord Diagrams ---

  @doc """
  Generates chord diagram markup for injection into raw format text.

  For `:latex_songs`, pass a list of chord name strings. Returns `\\gtab` commands.
  For `:typst`, pass keyword options (e.g. `[n: 4, width: "310pt"]`). Returns conchord import + sized-chordlib context.

  ## Examples

      iex> Sonx.chord_diagrams(:latex_songs, ["Am", "C"])
      "\\\\gtab{Am}{X02210}\\n\\\\gtab{C}{X32010}"
  """
  @spec chord_diagrams(:latex_songs, [String.t()]) :: String.t()
  @spec chord_diagrams(:typst, keyword()) :: String.t()
  def chord_diagrams(:latex_songs, chord_names), do: LatexSongsFormatter.chord_diagrams(chord_names)

  def chord_diagrams(:typst, opts), do: TypstFormatter.chord_diagrams(opts)

  # --- Metadata ---

  @doc "Returns the song's metadata."
  @spec metadata(Song.t()) :: Metadata.t()
  defdelegate metadata(song), to: Song

  @doc "Returns the song title, or nil."
  @spec title(Song.t()) :: String.t() | nil
  defdelegate title(song), to: Song

  @doc "Returns the song key, or nil."
  @spec key(Song.t()) :: String.t() | nil
  defdelegate key(song), to: Song

  @doc """
  Returns unique, parseable chord names in order of first appearance.
  Names are rendered with `Sonx.Chord.to_string/1` before deduplication.
  No-chord markers such as `NC` and `N.C.` are omitted.
  """
  @spec get_chords(Song.t()) :: [String.t()]
  defdelegate get_chords(song), to: Song

  # --- Serialization ---

  @doc "Serializes a Song to a map."
  @spec serialize(Song.t()) :: map()
  defdelegate serialize(song), to: Serializer

  @doc "Deserializes a map back to a Song."
  @spec deserialize(map()) :: {:ok, Song.t()} | {:error, term()}
  defdelegate deserialize(map), to: Serializer

  @doc "Serializes a Song to a JSON string."
  @spec to_json(Song.t()) :: String.t()
  defdelegate to_json(song), to: Serializer

  @doc "Deserializes a JSON string back to a Song."
  @spec from_json(String.t()) :: {:ok, Song.t()} | {:error, term()}
  defdelegate from_json(json), to: Serializer
end
