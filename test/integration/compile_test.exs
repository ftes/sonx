defmodule Sonx.Integration.CompileTest do
  @moduledoc "Compile formatter output to PDF with the real tools (`mix test.integration`)."
  use ExUnit.Case, async: true

  alias Sonx.Fixtures

  @moduletag :integration
  @moduletag :tmp_dir

  for {source, fixture} <- Fixtures.all(),
      target <- [:typst, :latex_songs, :chord_pro],
      opts <- [[], [chord_diagrams: true], [normalize_chords: true], [unicode_accidentals: true]] do
    @tag target
    test "#{target} compiles #{source}/#{Path.basename(fixture)} #{inspect(opts)}", %{
      tmp_dir: dir
    } do
      song = Sonx.parse!(unquote(source), File.read!(unquote(fixture)))
      compile!(unquote(target), song, unquote(opts), dir)
    end
  end

  defp compile!(:typst, song, opts, dir) do
    run!(dir, "test.typ", Sonx.format(:typst, song, opts), "typst", ["compile", "test.typ"])
  end

  defp compile!(:latex_songs, song, opts, dir) do
    document = """
    \\documentclass{article}
    \\usepackage[utf8]{inputenc}
    \\usepackage{songs}
    \\begin{document}
    \\begin{songs}{}
    #{Sonx.format(:latex_songs, song, opts)}
    \\end{songs}
    \\end{document}
    """

    run!(dir, "test.tex", document, "pdflatex", [
      "-interaction=nonstopmode",
      "-halt-on-error",
      "test.tex"
    ])
  end

  defp compile!(:chord_pro, song, opts, dir) do
    # ChordPro draws diagrams in the CLI, not in the source file.
    {diagrams?, opts} = Keyword.pop(opts, :chord_diagrams, false)
    args = if diagrams?, do: ["--diagrams=all"], else: []

    run!(
      dir,
      "test.cho",
      Sonx.format(:chord_pro, song, opts),
      "chordpro",
      args ++ ["test.cho", "--output=test.pdf"]
    )
  end

  defp run!(dir, filename, source, tool, args) do
    File.write!(Path.join(dir, filename), source)
    {output, status} = System.cmd(tool, args, cd: dir, stderr_to_stdout: true)
    assert status == 0, "#{tool} failed (exit #{status}):\n#{output}\n\nSource:\n#{source}"
    assert File.exists?(Path.join(dir, "test.pdf")), "#{tool} produced no PDF:\n#{output}"
  end
end
