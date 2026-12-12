# The sqa-chart Command

`sqa-chart` charts daily prices from sqa's market store and draws them inline in iTerm2 — or
writes them to a file when you want to keep, share or embed the chart.

```bash
sqa-chart TICKER... [options]
```

<figure class="chart-frame" markdown>
  ![KO two-year close-price line with SMA 50 and SMA 200](../assets/images/ko-line.svg)
  <figcaption>sqa-chart KO -t line -d 730 -s 50,200</figcaption>
</figure>

## First chart in thirty seconds

```bash
sqa-chart --list          # what tickers does the store hold?
sqa-chart IBM             # candlesticks for the last 180 days, SMA 20 & 50, volume
```

That is the whole workflow. Everything else is an option on the same command:

| You want… | Run |
|---|---|
| a different window | `sqa-chart IBM -d 90` |
| a line instead of candles | `sqa-chart IBM -t line` |
| other moving averages | `sqa-chart IBM -s 10,50,200` |
| no moving averages | `sqa-chart IBM -s none` |
| a smaller image in the terminal | `sqa-chart IBM -W 60%` |
| several tickers at once | `sqa-chart IBM KO MCD` |
| a file instead of a display | `sqa-chart IBM -o ibm.svg` |
| help | `sqa-chart`, `sqa-chart -h`, `sqa-chart --help` |

## Behaviour worth knowing

- **Read-only.** `sqa-chart` never downloads prices or writes to `sqa.db`. Tickers must already be
  stored — see [Price data](../getting-started/installation.md#price-data).
- **Case-insensitive tickers.** `ibm`, `IBM` and `Ibm` are the same.
- **The window ends on the latest stored day**, not today, so `-d 90` always shows 90 days of data
  that exists.
- **Help is the default.** With no ticker, `sqa-chart` prints its usage statement and exits 0.
- **Exit status** is `0` on success and `1` on any error, with a one-line message on stderr
  prefixed `sqa-chart:` — handy in scripts.

## In this guide

- [Command Reference](usage.md) — every option, default and rule.
- [Recipes](recipes.md) — watchlists, scripted exports, comparing windows.
- [Output Formats](output-formats.md) — PNG, SVG, PDF, HTML and JSON compared.
- [Troubleshooting](troubleshooting.md) — every error message and its fix.

!!! tip "Also available as `sqa chart`"
    If you use [sqa-cli](https://github.com/MadBomber/sqa-cli), the same chart is available as
    `sqa chart -t TICKER`. See the [sqa-cli case study](../integration/sqa-cli.md) for the
    option differences.
