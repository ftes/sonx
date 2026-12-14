defmodule Sonx.Key do
  @moduledoc """
  A spelled note (symbol or fixed-do solfège), or a relative scale degree
  (Nashville number or Roman numeral). A degree's quality never changes its
  pitch. Only the reference key determines the scale used to resolve it.
  """

  use TypedStruct

  alias Sonx.Scales

  @type chord_type() :: Scales.chord_type()
  @type accidental() :: Scales.accidental_key()
  @type key_ref() :: t() | String.t() | nil
  @relative [:numeric, :numeral]

  typedstruct do
    field(:grade, non_neg_integer() | nil, default: nil)
    field(:number, non_neg_integer() | nil, default: nil)
    field(:type, chord_type(), enforce: true)
    field(:accidental, accidental() | nil, default: nil)
    field(:minor, boolean(), default: false)
    field(:reference_key_grade, non_neg_integer() | nil, default: nil)
    field(:reference_key_mode, :major | :minor | nil, default: nil)
    field(:original_key_string, String.t() | nil, default: nil)
    field(:preferred_accidental, accidental() | nil, default: nil)
    field(:explicit_accidental, boolean(), default: false)
  end

  @notes ~r/^(Do|Re|Mi|Fa|Sol|La|Si|do|re|mi|fa|sol|la|si|[A-Ga-g])(bb|##|b|#)?(m?)$/
  @degrees ~r/^(bb|##|b|#)?([1-7]|I{1,3}|IV|VI{0,2}|i{1,3}|iv|vi{0,2})(m?)$/

  @doc "Parses a note or degree, returning nil for invalid input."
  @spec parse(String.t() | nil) :: t() | nil
  def parse(nil), do: nil

  def parse(input) do
    text = input |> String.trim() |> String.replace("♯", "#") |> String.replace("♭", "b")

    case Regex.run(@notes, text) do
      [_, name, mark, quality] ->
        type = if byte_size(name) == 1, do: :symbol, else: :solfege
        step = Scales.step(type, String.capitalize(name))
        build(type, step, Scales.accidental(mark), quality == "m", :major, name)

      nil ->
        parse_degree(Regex.run(@degrees, text))
    end
  end

  defp parse_degree([_, mark, <<digit>> = name, quality]) when digit in ?1..?7 do
    build(:numeric, digit - ?1, Scales.accidental(mark), quality == "m", :major, name)
  end

  defp parse_degree([_, mark, name, ""]) do
    step = Scales.step(:numeral, String.upcase(name))
    build(:numeral, step, Scales.accidental(mark), name == String.downcase(name), :major, name)
  end

  defp parse_degree(_), do: nil

  defp build(type, step, acc, minor?, mode, original \\ nil) do
    key = %__MODULE__{
      type: type,
      minor: minor?,
      accidental: acc,
      preferred_accidental: acc,
      original_key_string: original || Scales.name(type, step)
    }

    if type in @relative do
      %{key | number: step + 1, reference_key_mode: mode}
    else
      %{key | grade: 0, reference_key_grade: Scales.grade(step, acc, :major)}
    end
  end

  @spec parse!(String.t()) :: t()
  def parse!(text), do: parse(text) || raise("Failed to parse key: #{inspect(text)}")

  @spec wrap(key_ref()) :: t() | nil
  def wrap(%__MODULE__{} = key), do: key
  def wrap(text), do: parse(text)

  @spec wrap!(t() | String.t()) :: t()
  def wrap!(%__MODULE__{} = key), do: key
  def wrap!(text), do: parse!(text)

  @spec type?(t(), chord_type()) :: boolean()
  def type?(key, type), do: key.type == type

  @spec minor?(t()) :: boolean()
  def minor?(key), do: key.minor

  @spec relative?(t()) :: boolean()
  def relative?(key), do: key.type in @relative

  @spec shift_grade(integer()) :: non_neg_integer()
  def shift_grade(grade), do: Integer.mod(grade, 12)

  @doc "Semitones above C for notes, or above the tonic for degrees."
  @spec effective_grade(t()) :: non_neg_integer()
  def effective_grade(%{number: n} = key) when n != nil, do: Scales.grade(n - 1, key.accidental, scale(key))
  def effective_grade(key), do: shift_grade(key.grade + (key.reference_key_grade || 0))

  defp scale(key), do: key.reference_key_mode || :major
  defp step(%{number: n}) when n != nil, do: n - 1
  defp step(key), do: Scales.index(effective_grade(key), scale(key), key.accidental)

  @spec distance(t() | String.t(), t() | String.t()) :: integer()
  def distance(from, to), do: shift_grade(effective_grade(wrap!(to)) - effective_grade(wrap!(from)))

  @doc "An interval counts both letters and semitones, distinguishing e.g. C–C# from C–Db."
  @spec interval(t(), t()) :: {integer(), integer()}
  def interval(from, to), do: {step(to) - step(from), distance(from, to)}

  @doc "Transposes a note. Relative degrees already move with their tonic."
  @spec transpose(t(), integer() | {integer(), integer()}) :: t()
  def transpose(%{type: type} = key, _) when type in @relative, do: key
  def transpose(key, {0, 0}), do: key

  def transpose(key, {letters, semitones}) do
    spell(key.type, step(key) + letters, effective_grade(key) + semitones, key.minor, :major)
  end

  def transpose(key, delta) when rem(delta, 12) == 0, do: key
  def transpose(key, delta), do: change_grade(key, delta)

  @doc "Transposes a tonic using the key signature with fewer accidentals unless a preference is given."
  @spec transpose_tonic(t(), integer(), accidental() | nil) :: t()
  def transpose_tonic(key, delta, nil) when rem(delta, 12) == 0, do: key

  def transpose_tonic(key, delta, accidental) do
    grade = shift_grade(effective_grade(key) + delta)
    flats = if key.minor, do: [3, 10], else: [1, 3, 8, 10]
    respell(key, grade, accidental || if(grade in flats, do: :flat, else: :sharp))
  end

  @spec transpose_up(t()) :: t()
  def transpose_up(key), do: transpose(key, 1)

  @spec transpose_down(t()) :: t()
  def transpose_down(key), do: transpose(key, -1)

  @spec change_grade(t(), integer()) :: t()
  def change_grade(key, delta) do
    preference = key.preferred_accidental || if(delta < 0, do: :flat, else: :sharp)
    grade = shift_grade(effective_grade(key) + delta)
    respell(key, grade, preference)
  end

  @spec use_accidental(t(), accidental() | nil) :: t()
  def use_accidental(key, :natural), do: use_accidental(key, nil)

  def use_accidental(key, acc) do
    {index, actual} = Scales.enharmonic(effective_grade(key), scale(key), [acc, nil, :sharp])
    result = build(key.type, index, actual, key.minor, scale(key))
    %{result | explicit_accidental: acc != nil, preferred_accidental: acc}
  end

  @doc "Uses a natural note where possible, otherwise the preferred accidental."
  @spec normalize(t()) :: t()
  def normalize(key), do: respell(key, effective_grade(key), key.preferred_accidental)

  defp respell(key, grade, preference) do
    mode = scale(key)
    preference = if preference in [:flat, :double_flat], do: :flat, else: :sharp
    {index, acc} = Scales.enharmonic(grade, mode, [nil, preference])
    %{build(key.type, index, acc, key.minor, mode) | preferred_accidental: preference}
  end

  @spec can_be_sharp?(t()) :: boolean()
  def can_be_sharp?(key), do: Scales.index(effective_grade(key), scale(key), :sharp) != nil

  @spec can_be_flat?(t()) :: boolean()
  def can_be_flat?(key), do: Scales.index(effective_grade(key), scale(key), :flat) != nil

  @spec relative_major(t()) :: t()
  def relative_major(key), do: %{transpose(key, {2, 3}) | minor: false}

  @spec relative_minor(t()) :: t()
  def relative_minor(key), do: %{transpose(key, {-2, -3}) | minor: true}

  @spec to_chord_symbol(t(), key_ref()) :: t()
  def to_chord_symbol(key, ref), do: convert(key, :symbol, ref)

  @spec to_chord_solfege(t(), key_ref()) :: t()
  def to_chord_solfege(key, ref), do: convert(key, :solfege, ref)

  @spec to_numeric(t(), key_ref()) :: t()
  def to_numeric(key, ref), do: convert(key, :numeric, ref)

  @spec to_numeral(t(), key_ref()) :: t()
  def to_numeral(key, ref), do: convert(key, :numeral, ref)

  @doc false
  def convert(%{type: type} = key, type, _ref), do: key

  def convert(%{type: source} = key, target, _ref) when source not in @relative and target not in @relative do
    %{key | type: target}
  end

  def convert(%{type: source} = key, target, ref) when source in @relative and target in @relative do
    case wrap(ref) do
      %__MODULE__{minor: true} = tonic -> key |> convert(:symbol, tonic) |> convert(target, tonic)
      _ -> %{key | type: target, reference_key_mode: :major}
    end
  end

  def convert(%{type: source} = key, target, ref) when source in @relative do
    {tonic, mode} = reference(source, ref)
    pitch = effective_grade(tonic) + Scales.grade(step(key), key.accidental, mode)
    spell(target, step(tonic) + step(key), pitch, key.minor, :major)
  end

  def convert(key, target, ref) do
    {tonic, mode} = reference(target, ref)
    spell(target, step(key) - step(tonic), distance(tonic, key), key.minor, mode)
  end

  defp reference(type, ref) do
    tonic = wrap!(ref || "C")

    cond do
      relative?(tonic) -> raise ArgumentError, "expected an absolute reference key"
      not tonic.minor -> {tonic, :major}
      type == :numeric -> {relative_major(tonic), :major}
      true -> {tonic, :minor}
    end
  end

  defp spell(type, step, grade, minor?, mode) do
    {index, acc} = Scales.spelling(shift_grade(grade), Integer.mod(step, 7), mode)
    build(type, index, acc, minor?, mode)
  end

  @spec to_string(t(), keyword()) :: String.t()
  def to_string(key, opts \\ []) do
    note = note_string(key)

    note =
      if Keyword.get(opts, :unicode_accidentals, false) do
        note |> String.replace("#", "♯") |> String.replace("b", "♭")
      else
        note
      end

    if key.minor and key.type != :numeral and Keyword.get(opts, :show_minor, true), do: note <> "m", else: note
  end

  @spec note_string(t()) :: String.t()
  def note_string(key) do
    name = Scales.name(key.type, step(key))
    name = if key.type == :numeral and key.minor, do: String.downcase(name), else: name
    mark = Scales.mark(key.accidental)
    if relative?(key), do: mark <> name, else: name <> mark
  end

  @spec equals?(t() | nil, t() | nil) :: boolean()
  def equals?(nil, b), do: b == nil
  def equals?(_, nil), do: false
  def equals?(a, b), do: a.type == b.type and a.minor == b.minor and note_string(a) == note_string(b)

  defimpl String.Chars do
    def to_string(key), do: Sonx.Key.to_string(key)
  end
end
