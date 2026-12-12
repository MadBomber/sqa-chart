# Troubleshooting

Every error `sqa-chart` reports is a single line on stderr starting with `sqa-chart:`, and the exit
status is `1`. Find your message below.

## Data errors

### `no price history for IBM in /path/to/sqa.db`

The market store has no rows for that ticker.

- Check the spelling and what is stored: `sqa-chart --list`.
- Load the ticker into the store — `sqa-chart` never downloads:
  `sqa-advisor --preload IBM`, or `SQA::Stock.new(ticker: "ibm")` in Ruby.
- Make sure the path in the message is the database you expect. It comes from sqa's
  configuration (`SQA_DATA_DIR`, `~/.config/sqa/sqa.yml`, default `~/sqa_data`).

### `no prices for IBM between 2026-11-20 and 2026-11-25`

The ticker has history, but none of it falls inside the window — usually a `--days` value smaller
than the gap between stored rows. Use a larger `-d`.

## Option errors

| Message | Cause | Fix |
|---|---|---|
| `invalid option: -x` | Unknown flag | `sqa-chart --help` |
| `invalid argument: -t pie` | Type is not `candle` or `line` | `-t candle` or `-t line` |
| `invalid argument: -d ten` | `--days` is not an integer | `-d 10` |
| `invalid value for Integer(): "abc"` | A `--sma` period is not an integer | `-s 20,50` or `-s none` |
| `missing argument: -o` | An option that takes a value was last on the line | supply the value |
| `--output takes a single ticker` | Several tickers with `-o` | loop in the shell ([recipe](recipes.md#export-a-whole-watchlist)) |
| `unsupported output type "x.gif" (...)` | Unknown extension | `.png`, `.svg`, `.pdf`, `.html` or `.json` |

## Rendering errors

### `vl-convert not found; install it from https://github.com/vega/vl-convert/releases`

`vl-convert` is not on your `PATH`. Install it as described in
[Installation](../getting-started/installation.md#2-install-vl-convert) and check with
`vl-convert --version`.

### `vl-convert failed: ...`

vl-convert ran but rejected the spec or could not write the file. The rest of the message is
vl-convert's own error. Common causes: the output directory does not exist, or it is not
writable.

## Display errors

### `imgcat failed or not found (it needs iTerm2's shell integration utilities)`

- You are not in iTerm2, or `imgcat` is not on your `PATH`. Install iTerm2's shell-integration
  utilities, or use the copy at
  `/Applications/iTerm.app/Contents/Resources/utilities/imgcat`.
- In another terminal, write a file instead: `sqa-chart IBM -o ibm.png`.

### The chart appears but is too large or too small

Use `-W`: `sqa-chart IBM -W 70%`.

### Nothing appears inside tmux or over SSH

iTerm2's inline images need the escape sequences to reach iTerm2. Inside tmux, enable passthrough
(`set -g allow-passthrough on`), or write a file with `--output`.

## Startup errors

### `cannot load such file -- sqa/chart (LoadError)`

Ruby cannot find the library. Run the installed `sqa-chart`, or `bin/sqa-chart` from a checkout
(it activates the bundle itself). Running `ruby exe/...` or an old copy of the script bypasses
that.

### `Could not find compatible versions ... sqa >= 0.1.0`

You are in prod bundle mode, which needs a released `sqa` ≥ 0.1.0. Inside the SQA workspace,
switch to dev mode with `asgard dev`.

## Still stuck?

Get the full picture by writing the spec and rendering it by hand:

```bash
sqa-chart IBM -o /tmp/ibm.json
vl-convert vl2png -i /tmp/ibm.json -o /tmp/ibm.png
imgcat /tmp/ibm.png
```

Whichever step fails is where the problem is.
