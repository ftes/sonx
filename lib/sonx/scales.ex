defmodule Sonx.Scales do
  @moduledoc """
  Diatonic spelling and chromatic pitch classes. A step counts letters from C
  (or degrees from the tonic); a grade counts semitones. Both start at zero.
  """

  @type chord_type() :: :symbol | :solfege | :numeric | :numeral
  @type mode() :: :major | :minor
  @type accidental_key() :: :double_flat | :flat | :natural | :sharp | :double_sharp

  @names %{
    symbol: ~w(C D E F G A B),
    solfege: ~w(Do Re Mi Fa Sol La Si),
    numeric: ~w(1 2 3 4 5 6 7),
    numeral: ~w(I II III IV V VI VII)
  }
  @intervals %{major: {0, 2, 4, 5, 7, 9, 11}, minor: {0, 2, 3, 5, 7, 8, 10}}
  @marks [double_flat: "bb", flat: "b", natural: "", sharp: "#", double_sharp: "##"]
  @offsets Map.new(Enum.with_index(Keyword.keys(@marks), -2))

  @doc "Returns the list of Roman numerals I through VII."
  def roman_numerals, do: @names.numeral

  @doc false
  def name(type, step), do: Enum.at(@names[type], step)

  @doc false
  def step(type, name), do: Enum.find_index(@names[type], &(&1 == name))

  @doc false
  def mark(accidental), do: @marks[accidental || :natural]

  @doc false
  def accidental(mark), do: Enum.find_value(@marks, fn {acc, text} -> if text == mark and text != "", do: acc end)

  @doc false
  def grade(step, accidental, mode) do
    Integer.mod(elem(@intervals[mode], step) + @offsets[accidental || :natural], 12)
  end

  @doc false
  def spelling(grade, step, mode) do
    # Prefer the requested letter, even for E# or Cb. Beyond double
    # accidentals use a simpler enharmonic spelling of the same pitch.
    case Integer.mod(grade - elem(@intervals[mode], step) + 6, 12) - 6 do
      -2 -> {step, :double_flat}
      -1 -> {step, :flat}
      0 -> {step, nil}
      1 -> {step, :sharp}
      2 -> {step, :double_sharp}
      _ -> enharmonic(grade, mode, [nil, :sharp])
    end
  end

  @doc false
  def enharmonic(grade, mode, preferences) do
    Enum.find_value(preferences, fn acc ->
      if step = index(grade, mode, acc), do: {step, acc}
    end)
  end

  @doc false
  def index(grade, mode, accidental) do
    Enum.find(0..6, &(grade(&1, accidental, mode) == grade))
  end

  # Keep the public lookup tables derived from the same seven intervals.
  {tables, reverse} =
    for {type, names} <- @names,
        {mode, intervals} <- @intervals,
        {acc, mark} <- @marks,
        {name, step} <- Enum.with_index(names),
        reduce: {%{}, %{}} do
      {tables, reverse} ->
        absolute? = type in [:symbol, :solfege]
        scale = if absolute?, do: @intervals.major, else: intervals
        grade = Integer.mod(elem(scale, step) + @offsets[acc], 12)
        text = if absolute?, do: name <> mark, else: mark <> name
        path = Enum.map([type, mode, acc], &Access.key(&1, %{}))
        {put_in(tables, path ++ [name], grade), put_in(reverse, path ++ [grade], text)}
    end

  @tables tables
  @reverse reverse

  @doc "Returns the key-to-grade lookup map."
  def key_to_grade, do: @tables

  @doc "Returns the grade-to-key lookup map."
  def grade_to_key, do: @reverse

  @doc "Looks up the pitch class of a note."
  def to_grade(type, mode, accidental, note), do: @tables[type][mode][accidental][note]

  @doc "Looks up the spelling of a pitch class."
  def to_note(type, mode, accidental, grade), do: @reverse[type][mode][accidental][grade]

  @doc "Tries the explicit accidental, natural, preferred accidental and finally sharp."
  def grade_to_note(type, grade, accidental, preferred_accidental, minor?) do
    mode = if minor?, do: :minor, else: :major
    Enum.find_value([accidental, :natural, preferred_accidental, :sharp], &to_note(type, mode, &1, grade))
  end
end
