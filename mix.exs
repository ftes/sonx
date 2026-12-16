defmodule Sonx.MixProject do
  use Mix.Project

  @version "0.2.1"
  @source_url "https://github.com/ftes/sonx"

  def project do
    [
      app: :sonx,
      name: "Sonx",
      version: @version,
      elixir: "~> 1.19",
      elixirc_paths: elixirc_paths(Mix.env()),
      deps: deps(),
      aliases: aliases(),
      usage_rules: usage_rules(),
      description: description(),
      package: package(),
      docs: docs(),
      source_url: @source_url,
      dialyzer: [
        plt_local_path: "priv/plts/project.plt",
        plt_core_path: "priv/plts/core.plt",
        plt_add_apps: [:mix, :ex_unit]
      ]
    ]
  end

  def cli do
    [
      preferred_envs: [
        setup: :test,
        format: :test,
        lint: :test,
        check: :test,
        precommit: :test,
        "test.integration": :test
      ]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp description do
    "Parse, transpose and format chord sheets in ChordPro, plain text, Ultimate Guitar, HTML, Typst and LaTeX."
  end

  defp package do
    [
      licenses: ["GPL-3.0-or-later"],
      links: %{
        "GitHub" => @source_url,
        "Changelog" => "https://hexdocs.pm/sonx/#{@version}/changelog.html"
      },
      files: ~w(lib mix.exs README.md LICENSE.md CHANGELOG.md usage-rules.md)
    ]
  end

  defp docs do
    [
      main: "readme",
      extras: ["README.md", "notebooks/demo.livemd", "CHANGELOG.md"],
      source_ref: "v#{@version}",
      groups_for_modules: [
        "Public API": [Sonx, Sonx.Chord, Sonx.Key],
        "Chord Sheet IR": [~r/Sonx\.ChordSheet/],
        Internals: [~r/Sonx\./]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp usage_rules do
    [
      skills: [
        location: ".agents/skills",
        build: [
          "usage-rules": [
            description:
              "Use when looking up docs for Elixir, OTP or a dependency: `mix usage_rules.docs` and `mix usage_rules.search_docs`.",
            usage_rules: [{:usage_rules, sub_rules: []}]
          ]
        ]
      ]
    ]
  end

  defp aliases do
    [
      setup: ["deps.get"],
      lint: [
        "format --check-formatted",
        "deps.unlock --check-unused",
        "compile --warnings-as-errors",
        "credo --strict",
        "usage_rules.sync --check",
        "docs --warnings-as-errors",
        # Compile only what Hex ships, with the locked dependencies from setup.
        "cmd rm -rf tmp/hex-package",
        "cmd mix hex.build --unpack --output tmp/hex-package",
        "cmd cp mix.lock tmp/hex-package/",
        "cmd --cd tmp/hex-package ln -s ../../deps deps",
        "cmd --cd tmp/hex-package env MIX_ENV=prod mix compile --warnings-as-errors",
        "dialyzer --format github --format dialyxir"
      ],
      check: ["lint", "test --warnings-as-errors"],
      precommit: ["check"],
      "fuzz.all": &fuzz_all/1,
      "test.integration": ["test --only integration --warnings-as-errors"]
    ]
  end

  defp fuzz_all(args) do
    {opts, targets} = OptionParser.parse!(args, strict: [max_time: :integer])
    budget = Integer.to_string(Keyword.get(opts, :max_time, 300_000))

    targets =
      if targets == [],
        do: ~w(chord harmony chord_pro typst latex_songs chords_over_words ultimate_guitar),
        else: targets

    mix = ["env", "MIX_TARGET=fuzz", "MIX_ENV=test", "mix"]
    Mix.Task.run("cmd", mix ++ ["compile"])

    Enum.each(targets, fn target ->
      Mix.Task.rerun("cmd", mix ++ ["fuzz", "test/parser/fuzz_test.exs:fuzz #{target}", "--max-time", budget])
    end)
  end

  defp deps do
    [
      {:nimble_parsec, "~> 1.4"},
      {:nimble_options, "~> 1.1"},
      {:jason, "~> 1.4"},
      {:typedstruct, "~> 0.5 or ~> 0.6"},
      {:stream_data, "~> 1.4", only: :test},
      {:ex_fuzz, "~> 0.2.2", only: :test, targets: :fuzz},
      {:usage_rules, "~> 1.3", only: [:dev, :test], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:quokka, "~> 2.12", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.35 or ~> 0.40", only: [:dev, :test], runtime: false}
    ]
  end
end
