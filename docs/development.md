# Development

## Setup

```bash
git clone https://github.com/MadBomber/sqa-chart.git
cd sqa-chart
bundle install
```

The test suite needs neither `vl-convert`, `imgcat` nor a populated `sqa.db`: it uses an
in-memory `FakeMarket` and checks command vectors instead of running the binaries. You do need
`vl-convert` (and iTerm2) to look at real charts.

Inside the `sqa_project` workspace, dev bundle mode (`asgard dev`) uses `Gemfile.local`, which takes
`sqa`, `sqa-tai` and `sqa-bi` from their sibling checkouts.

## Tasks

The repository uses [asgard](https://github.com/MadBomber/asgard) task files (`.loki`) instead of a
Rakefile:

| Command | Does |
|---|---|
| `asgard test` | runs the Minitest suite with SimpleCov coverage |
| `asgard quality` | every gate: tests + coverage, RuboCop, Reek, Flog, Flay, typos, bundler-audit, … |
| `asgard reek_baseline` | regenerates `.quality/reek_baseline.txt` after a genuine improvement |
| `asgard build` / `asgard install` | builds the gem into `pkg/` / installs it locally |
| `asgard help` | lists every task |

A single test file:

```bash
ruby -Ilib:test test/sqa/chart/spec_test.rb
```

## Layout

```text
bin/sqa-chart                  executable (the only file shipped as one)
lib/sqa/chart.rb               SQA::Chart, show/display, Error
lib/sqa/chart/
  price_chart.rb               window, records, title, spec for one ticker
  series.rb                    store rows → chart records, SMAs
  spec.rb                      chart records → Vega-Lite
  theme.rb                     colors and config
  renderer.rb                  vl-convert
  terminal.rb                  imgcat
  cli.rb                       the command
  launch_bundle.rb             bundle activation for bin/
  version.rb
test/                          Minitest; test_helper.rb defines FakeMarket
docs/                          this site (MkDocs Material)
```

## Guidelines

- **Never open `sqa.db`.** All data goes through `SQA::Store.market` or an injected market.
- **Keep methods testable in isolation.** `Series` and `Spec` are pure; I/O lives only in
  `PriceChart` (market), `Renderer` (vl-convert) and `Terminal` (imgcat), each injectable.
- **Raise `SQA::Chart::Error` with a user-ready message** for anything a user can cause or fix.
- **Shell out with argument arrays**, never interpolated strings.
- **Executables print usage** with no arguments, `-h` and `--help`, and run from a checkout.
- **Keep the theme readable**: large fonts and high-contrast colors on a transparent background.

## Documentation

```bash
pip install -r docs/requirements.txt
mkdocs serve                     # http://127.0.0.1:8000
mkdocs build --strict            # fails on broken links
```

Sample charts in `docs/assets/images/` are real sqa-chart output:

```bash
bin/sqa-chart IBM -d 120 -o docs/assets/images/ibm-candle.svg
bin/sqa-chart KO -t line -d 730 -s 50,200 -o docs/assets/images/ko-line.svg
bin/sqa-chart MCD -d 90 -s none -o docs/assets/images/mcd-plain.svg
```

Diagrams in `docs/assets/diagrams/` are hand-written SVG: dark theme, transparent background,
colors by role.

## Releasing

1. Update `lib/sqa/chart/version.rb` and `CHANGELOG.md`.
2. `asgard quality`.
3. `asgard build`, then publish with `gem push pkg/sqa-chart-<version>.gem`.

`sqa-chart` depends on `sqa >= 0.1.0`, so a release resolves only once that `sqa` is published.
