defmodule Sonx.Chord do
  @moduledoc """
  Represents a chord with a root, suffix, and optional slash component.
  The slash is a bass note except in applied Roman chords such as `V/vi`,
  where it names the local tonic. Use `V/6` for a bass on the sixth degree.

  Supports parsing, transposition, normalization, accidental switching,
  and conversion between chord notation types (symbol, solfege, numeric, numeral).
  """

  use TypedStruct

  alias Sonx.Key
  alias Sonx.Parser.ChordParser

  typedstruct do
    field(:root, Key.t() | nil, default: nil)
    field(:bass, Key.t() | nil, default: nil)
    field(:suffix, String.t() | nil, default: nil)
    field(:optional, boolean(), default: false)
  end

  @doc """
  Parses a chord string into a Chord struct.
  Returns nil if the string cannot be parsed.
  """
  @spec parse(String.t()) :: t() | nil
  def parse(chord_string) do
    ChordParser.parse(chord_string)
  end

  @doc "Parses a chord string or raises on failure."
  @spec parse!(String.t()) :: t()
  def parse!(chord_string) do
    ChordParser.parse!(chord_string)
  end

  @doc "Returns a deep copy of the chord."
  @spec clone(t()) :: t()
  def clone(chord), do: %{chord | root: chord.root, bass: chord.bass}

  @doc "Transposes the chord by the specified number of semitones."
  @spec transpose(t(), integer() | {integer(), integer()}) :: t()
  def transpose(chord, delta) do
    transform(chord, fn key -> Key.transpose(key, delta) end)
  end

  @doc "Transposes the chord up by one semitone."
  @spec transpose_up(t()) :: t()
  def transpose_up(chord) do
    transform(chord, &Key.transpose_up/1)
  end

  @doc "Transposes the chord down by one semitone."
  @spec transpose_down(t()) :: t()
  def transpose_down(chord) do
    transform(chord, &Key.transpose_down/1)
  end

  @doc "Switches the chord to the specified accidental."
  @spec use_accidental(t(), Key.accidental()) :: t()
  def use_accidental(chord, accidental) do
    transform(chord, fn key -> Key.use_accidental(key, accidental) end)
  end

  @doc "Normalizes the chord root and bass notes."
  @spec normalize(t(), Key.t() | String.t() | nil, keyword()) :: t()
  def normalize(chord, _key \\ nil, opts \\ []) do
    _normalize_suffix = Keyword.get(opts, :normalize_suffix, true)

    root = if chord.root, do: Key.normalize(chord.root)
    bass = if chord.bass, do: Key.normalize(chord.bass)

    %{chord | root: root, bass: bass}
  end

  @doc "Determines whether the chord is a chord symbol."
  @spec chord_symbol?(t()) :: boolean()
  def chord_symbol?(chord), do: type?(chord, :symbol)

  @doc "Determines whether the chord is a chord solfege."
  @spec chord_solfege?(t()) :: boolean()
  def chord_solfege?(chord), do: type?(chord, :solfege)

  @doc "Determines whether the chord is numeric."
  @spec numeric?(t()) :: boolean()
  def numeric?(chord), do: type?(chord, :numeric)

  @doc "Determines whether the chord is a numeral."
  @spec numeral?(t()) :: boolean()
  def numeral?(chord), do: type?(chord, :numeral)

  @doc "True for a Roman numeral relative to another Roman numeral, e.g. V/vi."
  @spec applied?(t()) :: boolean()
  def applied?(%{root: %Key{type: :numeral}, bass: %Key{type: :numeral}}), do: true
  def applied?(_), do: false

  @doc "Converts the chord to a chord symbol notation."
  @spec to_chord_symbol(t(), Key.t() | String.t() | nil) :: t()
  def to_chord_symbol(chord, reference_key), do: convert(chord, :symbol, reference_key)

  @doc "Converts the chord to solfege notation."
  @spec to_chord_solfege(t(), Key.t() | String.t() | nil) :: t()
  def to_chord_solfege(chord, reference_key), do: convert(chord, :solfege, reference_key)

  @doc "Converts the chord to numeric notation."
  @spec to_numeric(t(), Key.t() | String.t() | nil) :: t()
  def to_numeric(chord, reference_key), do: convert(chord, :numeric, reference_key)

  @doc "Converts the chord to numeral notation."
  @spec to_numeral(t(), Key.t() | String.t() | nil) :: t()
  def to_numeral(chord, reference_key), do: convert(chord, :numeral, reference_key)

  defp convert(chord, target, ref) do
    cond do
      type?(chord, target) ->
        chord

      applied?(chord) ->
        local = Key.to_chord_symbol(chord.bass, ref)
        %{chord | bass: nil} |> convert(:symbol, local) |> convert(target, ref)

      true ->
        root = if chord.root, do: Key.convert(chord.root, target, ref)
        bass = if chord.bass, do: convert_bass(chord, target, ref)
        %{chord | root: root, bass: bass} |> convert_quality(target)
    end
  end

  defp convert_bass(chord, target, ref) do
    # A numeric bass written under a Roman chord follows the tonic, even
    # in minor. A standalone Nashville number follows the relative major.
    bass = %{chord.bass | minor: false}
    bass = if numeral?(chord), do: %{bass | type: :numeral}, else: bass
    converted = Key.convert(bass, target, ref)
    if target == :numeral and chord.root != nil, do: %{converted | type: :numeric}, else: converted
  end

  defp convert_quality(%{root: nil} = chord, _target), do: chord

  defp convert_quality(chord, :numeral) do
    suffix = chord.suffix || ""
    minor? = chord.root.minor or diminished?(suffix)
    extension = if minor_suffix?(suffix), do: strip_minor(suffix), else: suffix
    %{chord | root: %{chord.root | minor: minor?}, suffix: if(extension != "", do: extension)}
  end

  defp convert_quality(chord, _target) do
    suffix = chord.suffix || ""

    cond do
      diminished?(suffix) -> %{chord | root: %{chord.root | minor: false}}
      not chord.root.minor or minor_suffix?(suffix) -> chord
      String.starts_with?(suffix, "ma") -> %{chord | suffix: String.replace_prefix(suffix, "ma", "mMa")}
      true -> %{chord | suffix: "m" <> suffix}
    end
  end

  defp diminished?(suffix), do: String.starts_with?(suffix, ["dim", "°", "ø", "o7"])

  @doc false
  def minor_suffix?(nil), do: false
  def minor_suffix?("madd" <> _), do: true
  def minor_suffix?("ma" <> _), do: false
  def minor_suffix?("m" <> _), do: true
  def minor_suffix?("-5" <> _), do: false
  def minor_suffix?("-" <> _), do: true
  def minor_suffix?(_), do: false

  defp strip_minor("mMaj" <> rest), do: "maj" <> rest
  defp strip_minor("minor" <> rest), do: rest
  defp strip_minor("min" <> rest), do: rest
  defp strip_minor("mi" <> rest), do: rest
  defp strip_minor(<<_, rest::binary>>), do: rest

  @doc "Returns whether the chord is minor. Diminished Roman numerals also use lowercase."
  @spec minor?(t()) :: boolean()
  def minor?(%__MODULE__{root: nil}), do: false
  def minor?(%__MODULE__{root: root, suffix: suffix}), do: Key.minor?(root) and not diminished?(suffix || "")

  @doc "Converts the chord to its string representation."
  @spec to_string(t(), keyword()) :: String.t()
  def to_string(chord, opts \\ []) do
    unicode_accidentals? = Keyword.get(opts, :unicode_accidentals, false)

    chord_string =
      if chord.root do
        suffix = chord.suffix || ""
        show_minor? = not minor_suffix?(suffix)
        root_str = Key.to_string(chord.root, show_minor: show_minor?, unicode_accidentals: unicode_accidentals?)
        # "Do7" is fixed-do C7, not a diminished D.
        if root_str == "D" and suffix == "o7", do: "Ddim7", else: root_str <> suffix
      else
        ""
      end

    chord_string =
      if chord.bass do
        bass_str = Key.to_string(chord.bass, unicode_accidentals: unicode_accidentals?)
        chord_string <> "/" <> bass_str
      else
        chord_string
      end

    if chord.optional do
      "(#{chord_string})"
    else
      chord_string
    end
  end

  @doc "Returns true if two chords are structurally equal."
  @spec equals?(t(), t()) :: boolean()
  def equals?(a, b) do
    a.suffix == b.suffix and
      a.optional == b.optional and
      Key.equals?(a.root, b.root) and
      Key.equals?(a.bass, b.bass)
  end

  # --- Private ---

  defp type?(%{root: nil, bass: nil}, _type), do: false
  defp type?(%{root: nil, bass: bass}, type), do: Key.type?(bass, type)
  defp type?(%{root: root}, type), do: Key.type?(root, type)

  defp transform(chord, func) do
    %{
      chord
      | root: if(chord.root, do: func.(chord.root)),
        bass: if(chord.bass, do: func.(chord.bass))
    }
  end

  defimpl String.Chars do
    def to_string(chord) do
      Sonx.Chord.to_string(chord)
    end
  end
end
