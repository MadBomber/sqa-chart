# sqa-chart

Vega-Lite charts of [SQA](https://github.com/MadBomber/sqa) market data, rendered
with [vl-convert](https://github.com/vega/vl-convert) and shown inline in iTerm2
with `imgcat`.

> SQA is an educational tool, not production trading software. Nothing it
> charts is investment advice.

Price history comes from sqa's market store (`SQA::Store.market`); sqa-chart
never opens `sqa.db` itself, so it charts whatever sqa is configured to use.

## Requirements

- The `sqa` gem, with price history already loaded into its market store
- `vl-convert` on your `PATH`: download the binary for your platform from
  the [vl-convert releases](https://github.com/vega/vl-convert/releases)
- iTerm2 with its `imgcat` utility, for terminal display (not needed for `--output`)

## Command line

```bash
sqa-chart IBM                      # candlesticks, last 180 days, SMA 20 & 50, volume
sqa-chart IBM KO MCD -d 90         # several tickers, one after another
sqa-chart KO -t line -d 365        # close-price line
sqa-chart IBM -s 10,30,100         # choose moving averages (or: -s none)
sqa-chart IBM -W 80%               # imgcat width: cells, Npx, or N%
sqa-chart IBM -o ibm.svg           # write .png/.svg/.pdf/.html/.json instead
sqa-chart --list                   # tickers held in the market store
```

## Library

```ruby
require "sqa/chart"

SQA::Chart.show("ibm", days: 120, sma: [20, 50])         # straight to the terminal

spec = SQA::Chart::PriceChart.new("ibm", type: :line).spec # plain Vega-Lite Hash
SQA::Chart::Renderer.new.render(spec, "ibm.svg")           # or .png/.pdf/.html/.json
SQA::Chart.display(spec)                                   # any spec, in the terminal
```

`PriceChart` accepts any `market:` object that responds to `prices`,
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
| `CLI` | `sqa-chart` executable |

## Development

```bash
asgard test                 # the suite (bundle exec minitest)
asgard quality              # every quality gate: tests + coverage, RuboCop, Flog, Flay, Reek, ...
asgard build                # build the gem behind the quality gate
asgard help                 # everything else
```
