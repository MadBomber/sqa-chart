# Command Reference

```text
Usage: sqa-chart TICKER... [options]
```

`TICKER...` is one or more ticker symbols held in sqa's market store. Options may appear before,
between or after the tickers.

## Options

| Option | Argument | Default | Description |
|---|---|---|---|
| `-d`, `--days` | `N` (integer) | `180` | Calendar days to show, counted back from the ticker's latest stored date. |
| `-t`, `--type` | `candle` \| `line` | `candle` | Candlesticks, or a single close-price line. |
| `-s`, `--sma` | `LIST` \| `none` | `20,50` | Comma-separated moving-average periods, or `none`. |
| `-W`, `--width` | `N`, `Npx`, `N%` | imgcat's choice | Display width passed to `imgcat -W`: character cells, pixels or percent of the window. |
| `-o`, `--output` | `FILE` | — | Write the chart to `FILE` instead of displaying it. The extension picks the format. |
| `-l`, `--list` | — | — | Print the tickers held in the market store and exit. |
| `-v`, `--version` | — | — | Print the version and exit. |
| `-h`, `--help` | — | — | Print the usage statement and exit. |

## Option details

### `--days N`

The window covers `N` **calendar** days ending on the ticker's newest stored date. Trading days
are fewer: 180 calendar days is roughly 125 trading days.

```bash
sqa-chart IBM -d 30       # about a month
sqa-chart IBM -d 365      # a year
sqa-chart IBM -d 3650     # ten years (consider -t line)
```

The time axis labels switch from month/day (`Sep 03`) to month/year (`Jul 2025`) once the window
is longer than about 400 days.

### `--type candle|line`

- **`candle`** draws each day as a wick (low → high) and a body (open → close): green when the
  close is at or above the open, red when below. Best for up to about a year.
- **`line`** draws the closing price as one continuous line. Clearer for multi-year windows, where
  individual candles shrink to a pixel.

An unknown type is rejected: `sqa-chart: invalid argument: -t pie`.

### `--sma LIST`

Each period adds a simple moving average of the close, drawn in its own color with a shared
legend:

```bash
sqa-chart IBM -s 20            # one average
sqa-chart IBM -s 10,50,200     # three
sqa-chart IBM -s none          # none
```

Averages are fully formed from the first visible day: sqa-chart fetches extra history before the
window to warm them up. Up to four averages get distinct colors from the theme.

Values must be integers; `-s 20,abc` fails with `invalid value for Integer(): "abc"`.

### `--width N|Npx|N%`

Passed straight to `imgcat -W`. It changes only how large the image is drawn in the terminal,
not the image itself:

```bash
sqa-chart IBM -W 80%       # 80% of the window width
sqa-chart IBM -W 120       # 120 character cells
sqa-chart IBM -W 1000px    # 1000 pixels
```

Ignored with `--output`.

### `--output FILE`

Writes the chart instead of displaying it, and prints `wrote FILE`. The extension decides the
format — `.png`, `.svg`, `.pdf`, `.html`, or `.json` for the Vega-Lite spec itself. See
[Output Formats](output-formats.md).

`--output` accepts a single ticker; with several it fails with `--output takes a single ticker`.
To export many, loop in the shell — see [Recipes](recipes.md#export-a-whole-watchlist).

### `--list`

Prints every ticker that has a record in the market store, upper-cased and space-separated, on one
line:

```text
$ sqa-chart --list
A AAPL ABBV ABT ACN ADBE ...
```

## Multiple tickers

Without `--output`, each ticker is charted in turn:

```bash
sqa-chart IBM KO MCD -d 90
```

Processing stops at the first error (for example a ticker with no stored prices) and the exit
status is `1`.

## Exit status

| Status | Meaning |
|---|---|
| `0` | Charts shown or written; or help, version or list printed. |
| `1` | Any error: unknown option or value, ticker without prices, vl-convert or imgcat failure. The message goes to stderr as `sqa-chart: MESSAGE`. |

## Environment

`sqa-chart` reads no environment variables of its own. The `sqa` gem's configuration decides
which database is used — `SQA_DATA_DIR`, `~/.config/sqa/sqa.yml`, or `~/sqa_data`. When run from
a checkout, `BUNDLE_GEMFILE` (`Gemfile` or `Gemfile.local`) selects the bundle; a relative name
is resolved against the checkout, not the current directory.
