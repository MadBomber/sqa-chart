# sqa-chart

Vega-Lite charts of [SQA](https://github.com/MadBomber/sqa) market data, rendered
with [vl-convert](https://github.com/vega/vl-convert) and shown inline in iTerm2
with `imgcat`, plus an interactive one-page technical dashboard (Vega, in a web
browser) for any ticker over any window.

> SQA is an educational tool, not production trading software. Nothing it
> charts is investment advice.

Price history comes from sqa's market store (`SQA::Store.market`); sqa-chart
never opens `sqa.db` itself, so it charts whatever sqa is configured to use.
It downloads nothing unless you ask for a dashboard with `--refresh`.

## Requirements

- The `sqa` gem, with price history already loaded into its market store
- `vl-convert` on your `PATH`: download the binary for your platform from
  the [vl-convert releases](https://github.com/vega/vl-convert/releases)
- iTerm2 with its `imgcat` utility, for terminal display (not needed for `--output`)
- For dashboards: a web browser with network access (Vega loads from a CDN); `vl-convert` and `imgcat` are not used

## Command line

```bash
sqa-chart IBM                      # candlesticks, last 180 days, SMA 20 & 50, volume
sqa-chart IBM KO MCD -d 90         # several tickers, one after another
sqa-chart KO -t line -d 365        # close-price line
sqa-chart IBM -s 10,30,100         # choose moving averages (or: -s none)
sqa-chart IBM -W 80%               # imgcat width: cells, Npx, or N%
sqa-chart IBM -o ibm.svg           # write .png/.svg/.pdf/.html/.json instead
sqa-chart --list                   # tickers held in the market store

sqa-chart NVDA -D                  # dashboard of the last year: writes nvda_dashboard.html and opens it
sqa-chart AAPL -D -d 90 -p spy,qqq # last 90 days, compared with SPY and QQQ
sqa-chart KO -D -d 1095 --no-open  # three years, just write the file
sqa-chart NVDA -D --refresh        # update NVDA and the peers' prices through SQA::Stock first
```

## Library

```ruby
require "sqa/chart"

SQA::Chart.show("ibm", days: 120, sma: [20, 50])         # straight to the terminal

spec = SQA::Chart::PriceChart.new("ibm", type: :line).spec # plain Vega-Lite Hash
SQA::Chart::Renderer.new.render(spec, "ibm.svg")           # or .png/.pdf/.html/.json
SQA::Chart.display(spec)                                   # any spec, in the terminal
```

### Dashboard

`SQA::Chart::Dashboard` builds the interactive page for any ticker over the
last `days` calendar days (default 365), anchored to the latest stored bar:

```ruby
board = SQA::Chart::Dashboard.new("nvda")                       # last year, compared with SPY
board = SQA::Chart::Dashboard.new("aapl", days: 90, peers: %w[spy qqq])

board.write("aapl.html")      # the page; a .json path writes the bare Vega spec
board.html                    # the page as a String
board.spec                    # the Vega (not Vega-Lite) spec as a Hash
board.data                    # the datasets it draws, plus :meta

SQA::Chart::Dashboard.refresh(%w[aapl spy qqq])  # opt-in: update the store via SQA::Stock
```

The page shows candles (Heikin-Ashi, OHLC, line, area) with SMA/EMA,
Bollinger bands, Donchian channels, KAMA, a rolling regression line,
Parabolic SAR, a volume profile, a regression channel, Fibonacci levels, MA
crosses and candle patterns; volume, RSI, MACD, a selectable oscillator (ADX,
Stochastic, MFI, CCI, Williams %R, ATR %, OBV, Aroon, regression slope), relative performance against the peers and drawdown
panels; an overview brush, a daily-return heatmap, a snapshot grid, analyst
ratings, gauges and return densities. Wheel zoom, drag pan, the brush and the
range buttons move one shared window and every panel recomputes in the
browser. The range buttons adapt to the window (1M … 5Y, YTD, and one for the
whole window). Indicators come from sqa-tai; a history too short for an
indicator shows "-" instead of failing.

`PriceChart` and `Dashboard` accept any `market:` object that responds to `prices`,
`last_price_date`, and `stock` the way `SQA::Store::Market` does.

## Design

| Piece | Role |
|---|---|
| `Series` | Store rows → chart records (`date/open/high/low/close/volume`) plus SMA fields; pure functions |
| `Theme` | Dark, high-contrast config, transparent background, large type |
| `Spec` | Vega-Lite builder: price panel (candles or line + SMAs) stacked over volume, shared time axis |
| `PriceChart` | One ticker's window, anchored to its latest stored date, with SMA warm-up rows |
| `Renderer` | Runs `vl-convert`; the output extension picks the format |
| `Terminal` | Runs `imgcat` |
| `Dashboard` | Interactive Vega page for one ticker: `Dataset` (bars, sqa-tai indicators, snapshot), `Spec` (marks, signals, scales), `Page` (HTML) |
| `CLI` | `sqa-chart` executable |

## Development

```bash
asgard test                 # the suite (bundle exec minitest)
asgard quality              # every quality gate: tests + coverage, RuboCop, Flog, Flay, Reek, ...
asgard build                # build the gem behind the quality gate
asgard help                 # everything else
```
