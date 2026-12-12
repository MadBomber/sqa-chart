# Market Data

sqa-chart charts what sqa's market store holds — nothing more. This page covers getting data into
the store, which store is used, and how to supply data from somewhere else.

## Where prices come from

By default `PriceChart` uses `SQA::Store.market`, sqa's `SQA::Store::Market` backed by `sqa.db`
in sqa's data directory:

```ruby
SQA::Store.market_path   # => #<Pathname:/Users/you/sqa_data/sqa.db>
```

The directory follows sqa's configuration, lowest to highest priority: the bundled defaults
(`~/sqa_data`), `~/.config/sqa/sqa.yml`, `./config/sqa.yml`, `SQA_*` environment variables
(`SQA_DATA_DIR`), and programmatic overrides (`SQA.config.data_dir = ...`). No `SQA.init` call is
needed just to chart.

## Loading and refreshing prices

sqa-chart is read-only. Bring a ticker up to date through sqa first; `SQA::Stock` fetches full
history for a new ticker and appends newer bars for a known one:

```ruby
require "sqa/chart"

SQA::Stock.new(ticker: "nvda")           # fetch/refresh and store
SQA::Chart.show("nvda", days: 90)
```

sqa-advisor's tools do exactly this before charting (see the
[sqa-advisor case study](sqa-advisor.md)): they refresh through `SQA::Stock` with the ticker's
recorded source, then hand the same store to `PriceChart`.

!!! note "Refreshing costs a network call"
    Charting from the store is instant and works offline. Refresh only when you need today's bar,
    and expect upstream rate limits — sqa falls back to stored rows when a source refuses.

## The window

`PriceChart` asks the market for its latest date and works backwards:

```ruby
chart = SQA::Chart::PriceChart.new("ibm", days: 120)
chart.last_date    # newest stored date for IBM
chart.start_date   # last_date - 120
```

It then requests rows from `start_date - Series.warmup_days(sma_periods)` to `last_date`, computes
the moving averages over the whole fetch, and keeps only the rows on or after `start_date`. So
`records.first` always has fully formed averages, provided the store holds enough history.

## Injecting a market

Pass `market:` to chart from a different store or from data that never touches SQLite:

```ruby
other = SQA::Store::Market.new("/backups/sqa-2025.db")
SQA::Chart::PriceChart.new("ibm", market: other).spec
```

### The duck type

`PriceChart` needs only three methods; the CLI's `--list` adds a fourth:

| Method | Returns | Used by |
|---|---|---|
| `last_price_date(ticker)` | ISO-8601 `String` or `nil` | `PriceChart` — window anchor; `nil` means "no history" |
| `prices(ticker, from:, to:)` | `Array<Hash>`, oldest first | `PriceChart` — the rows |
| `stock(ticker)` | `Hash` with `"name"`, or `nil` | `PriceChart#title` — subtitle |
| `stock_tickers` | `Array<String>` | `CLI` — `--list` only |

Tickers arrive lower-cased. `from:` and `to:` are `Date`s. Each row is a Hash with sqa's column
names:

```ruby
{ "timestamp" => "2026-11-25", "open_price" => 233.51, "high_price" => 246.24,
  "low_price" => 232.17, "close_price" => 243.47, "adj_close_price" => 243.47,
  "volume" => 5_230_100 }
```

`adj_close_price` is not used by the chart.

### Example: chart in-memory data

```ruby
class ArrayMarket
  def initialize(rows) = @rows = rows

  def prices(_ticker, from: nil, to: nil)
    @rows.select { (from.nil? || it["timestamp"] >= from.to_s) && (to.nil? || it["timestamp"] <= to.to_s) }
  end

  def last_price_date(_ticker) = @rows.last&.fetch("timestamp")
  def stock(_ticker) = { "name" => "Demo Corp" }
end

chart = SQA::Chart::PriceChart.new("demo", market: ArrayMarket.new(rows), days: 90, sma: [10])
SQA::Chart::Renderer.new.render(chart.spec(width: 800), "demo.png")
```

This is also how the test suites fake the market — see [Testing Integrations](testing.md).

## Errors

| Condition | Error message |
|---|---|
| `last_price_date` returns `nil` | `no price history for IBM in <SQA::Store.market_path>` |
| no rows inside the window | `no prices for IBM between <start> and <end>` |

Both are `SQA::Chart::Error`. The first message always names `SQA::Store.market_path`, even when
you injected a different market — keep that in mind when reporting it to users.
