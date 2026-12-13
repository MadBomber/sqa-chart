# SQA::Chart::Dashboard

An interactive, single-page technical dashboard for one ticker, drawn by
[Vega](https://vega.github.io/vega/) in a web browser. Where
[`PriceChart`](price-chart.md) produces a static Vega-Lite image for the
terminal, `Dashboard` produces a full Vega spec and an HTML page you can zoom,
pan, and reconfigure.

The window is the last `days` calendar days held in sqa's market store,
anchored to the ticker's latest stored bar, exactly as `PriceChart` anchors its
window. Prices, fundamentals, and analyst ratings are read only through
`SQA::Store.market`; indicators come from sqa-tai (`SQAI`). Nothing is
downloaded unless you call `Dashboard.refresh` first (see below).

!!! warning "Educational use only"
    The page carries a footer saying so. Nothing it shows is investment advice.

## `Dashboard.new(ticker, days: 365, peers: ["spy"], market: nil)`

| Keyword | Default | Description |
|---|---|---|
| `ticker` | — | Ticker symbol; stored lower-cased |
| `days:` | `365` | Calendar days to show, counted back from the latest stored bar; at least `30` |
| `peers:` | `["spy"]` | Tickers drawn in the relative-performance panel; the ticker itself is removed |
| `market:` | `SQA::Store.market` | Any object answering `last_price_date`, `prices`, `stock` ([Market Data](../integration/market-data.md#the-duck-type)) |

The constructor does no I/O. `days` under 30 raises `SQA::Chart::Error`.

## Attributes

| Reader | Value |
|---|---|
| `ticker` | the lower-cased ticker |
| `days` | Integer |
| `peers` | `Array<String>`, lower-cased |

## Instance methods

### `#data → Hash`

Every dataset the page draws, built once and memoized:

| Key | Contents |
|---|---|
| `:prices` | one row per visible bar: OHLCV, every indicator, Heikin-Ashi values, 52-week range, daily return, relative volume, and `t` (UTC epoch ms) |
| `:patterns` | TA-Lib candlestick patterns found in the window |
| `:peers` | closing prices of the ticker and each peer (a peer the store lacks contributes no rows) |
| `:snapshot` | the two-column snapshot grid |
| `:ratings` | analyst rating counts from the stored company overview |
| `:meta` | ticker, name, sector, last price and change, `asOf`, `days`, `span` ("1Y", "3M", "400D") |

Raises `Error` when the store holds no prices for the ticker.

Indicators are computed over about 420 extra calendar days before the window
so SMA 200 and the 52-week range are filled at its left edge. When the store's
history is too short for an indicator, that series is left empty and the
snapshot shows `-` for it.

### `#spec → Hash`

The full Vega (not Vega-Lite) specification, built by `Dashboard::Spec.build`.

### `#html(generated_at: Time.now) → String`

A complete HTML page embedding the spec. Vega, Vega-Lite and vega-embed load
from a CDN, so the page needs network access to draw.

### `#write(path) → String`

Writes the page, or the bare Vega spec when `path` ends in `.json`. Creates
missing directories and returns `path`.

### `#default_filename → String`

`"<ticker>_dashboard.html"`, used by `sqa-chart --dashboard` when no `--output` is given.

## `Dashboard.refresh(tickers, stock_class: SQA::Stock, stderr: $stderr) → Array<String>`

Updates the store's daily bars for each ticker by constructing `SQA::Stock`.
A provider refusal (rate limit, unknown symbol) is reported on `stderr` and the
stored history is kept. Returns the tickers that refreshed. This is the only
place sqa-chart downloads anything, and only when asked.

## Window-dependent pieces

| Piece | How it follows `days` |
|---|---|
| Range buttons | each of 1M, 3M, 6M, 1Y, 2Y, 3Y, 5Y shorter than the window, YTD when the window reaches back past January 1, and one button for the whole window |
| Calendar heatmap | cells shrink (22 px down to 5 px) so a week per column fits the page; small cells label only the years |
| Snapshot | "Beta" and "Max DD" are labeled with the window span; "Perf" rows longer than the window are dropped |
| Axes | dates switch from `%b %d` to `%b %Y` past about 200 days |

## Example

```ruby
require "sqa/chart"

board = SQA::Chart::Dashboard.new("nvda", days: 730, peers: %w[spy amd avgo])
system("open", board.write("nvda.html"))
```
