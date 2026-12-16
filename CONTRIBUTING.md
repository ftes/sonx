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
on Elixir 1.19 / OTP 27 (`.tool-versions.oldest`). The oldest lane uses `mix.lock.oldest`
to test the lowest non-retired runtime versions. Development tools can differ between locks.

Renovate updates `mix.lock` using the shared `elixir-lib` preset. When changing a dependency
floor, use a temporary checkout with the oldest toolchain and lock copied over the defaults.
Pin runtime dependencies to their minimums, run `mix deps.update --all`, restore the ranges
in `mix.exs`, then run `mix deps.get --check-locked` and `mix test --warnings-as-errors`.
Commit the resulting lock as `mix.lock.oldest`.

Run `mix usage_rules.sync --yes` after dependency changes. `mix check` verifies the generated
skill under `.agents/skills`; CI syncs it for Renovate PRs. Edit `usage-rules.md` directly
for guidance shipped to Sonx users.

Automated reviews of same-repository PRs require the OpenCode GitHub App and the
`CLAUDE_CODE_OAUTH_TOKEN` Actions secret. The default-branch workflow reads the diff as
text and publishes the review in a separate job.

## Tests

Run one file with `mix test test/parser/chord_line_test.exs`. Add `--seed <seed>` to replay
a property failure. `Sonx.Fixtures` pairs each sample song with its five input formats for
round trips and PDF compilation.

`mix test` checks the curated fuzz seeds with plain ExUnit. Active fuzzing uses a separate
Mix target so only fuzz runs compile ExFuzz and its native engine (macOS or Linux, x86-64
or ARM64). After parser or music theory changes, run the affected targets, for example:

```sh
mix fuzz.all chord_pro --max-time 60000
mix fuzz.all chord harmony --max-time 60000
```

The budget is milliseconds per target. Use any input format, `chord` for raw strings
seeded with the suffix mapping, or `harmony` for transposition and notation conversions.
Replay failures saved under `test/fixtures/fuzz/` with `MIX_TARGET=fuzz mix test test/parser/fuzz_test.exs`.
Reduce failures to ordinary regression tests or shared seeds so CI covers them.

`mix test.integration` needs `typst`, `pdflatex` with the `songs` package, and `chordpro`
(`App::Music::ChordPro` on CPAN). Run one tool with `mix test --only typst`,
`mix test --only latex_songs` or `mix test --only chord_pro`.

The ChordSheetJS submodule is a porting reference. Only contributors comparing against
upstream need `git submodule update --init`. When updating the pin, compare its
`src/normalize_mappings/suffix-mapping.txt` with `lib/sonx/parser/suffix-mapping.txt`.

## Releasing

Before a release, run `mix fuzz.all` locally (five minutes per target, about 35 minutes total).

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
