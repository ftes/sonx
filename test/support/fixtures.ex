defmodule Sonx.Fixtures do
  @moduledoc "The same four songs in each input format, for round trips and real compilers."

  @extensions [
    chord_pro: "cho",
    chords_over_words: "txt",
    ultimate_guitar: "txt",
    typst: "typ",
    latex_songs: "tex"
  ]

  def formats, do: Keyword.keys(@extensions)

  def all do
    for {format, extension} <- @extensions, name <- ~w(simple edge_cases complex kingdom) do
      {format, "test/support/fixtures/#{format}/#{name}.#{extension}"}
    end
  end
end
