# Contributing

Install the Erlang and Elixir versions in `.tool-versions` (`mise install`), then run:

```sh
mix setup
mix test
mix check
```

`mix check` runs `mix lint` and the test suite with warnings as errors. Lint checks formatting,
dependencies, compilation, strict Credo, docs and Dialyzer. It also unpacks the Hex package
and compiles it in `prod` to catch missing files, such as the chord suffix table.

GitHub Actions runs `mix check` on the current toolchain and `mix test --warnings-as-errors`
on Elixir 1.19 / OTP 27 (`.tool-versions.oldest`). Both use `mix.lock`.

## Tests

Run one file with `mix test test/parser/chord_line_test.exs`. Add `--seed <seed>` to replay
a property failure. `Sonx.Fixtures` pairs each sample song with its five input formats for
round trips and PDF compilation.

`mix test.integration` needs `typst`, `pdflatex` with the `songs` package, and `chordpro`
(`App::Music::ChordPro` on CPAN). Run one tool with `mix test --only typst`,
`mix test --only latex_songs` or `mix test --only chord_pro`.

The ChordSheetJS submodule is a porting reference. Only contributors comparing against
upstream need `git submodule update --init`. When updating the pin, compare its
`src/normalize_mappings/suffix-mapping.txt` with `lib/sonx/parser/suffix-mapping.txt`.

## Releasing

One-time setup: restrict the GitHub `release` environment to `v*` tags. On Hex, configure
staged publishing and a GitHub [workload identity](https://hex.pm/docs/workload-identity)
for `ftes/sonx`, workflow `ci.yml`, environment `release`.

Keep changes under `## [Unreleased]` in `CHANGELOG.md`. From a checkout of
[ftes/ci](https://github.com/ftes/ci) with `gh`, `jj` and `elixir` on `PATH`:

```sh
release/release.exs sonx --dry-run <version>
release/release.exs sonx <version>
```

The script prepares two commits in a fresh clone, pushes `main` and tags the release
commit. After the tagged commit passes both toolchains and the integration suite, CI
stages the package on Hex. Approve it on hex.pm. CI then creates the GitHub release
from the matching changelog section.
