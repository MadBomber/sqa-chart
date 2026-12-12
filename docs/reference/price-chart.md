# SQA::Chart::PriceChart

A price chart for one ticker over the most recent *N* calendar days held in sqa's market store.

## `PriceChart.new(ticker, days: 180, type: :candle, sma: [20, 50], market: SQA::Store.market)`

| Keyword | Default | Description |
|---|---|---|
| `ticker` | — | Ticker symbol; stored lower-cased |
| `days:` | `180` | Calendar days to show; coerced with `Integer()` |
| `type:` | `:candle` | `:candle` or `:line`; coerced with `to_sym`, validated by `Spec.build` |
| `sma:` | `[20, 50]` | Moving-average periods; coerced with `Array()` and `Integer()` |
| `market:` | `SQA::Store.market` | Any object answering `last_price_date`, `prices`, `stock` ([Market Data](../integration/market-data.md#the-duck-type)) |

The constructor does no I/O. Invalid numbers (`days: "ten"`, `sma: ["x"]`) raise `ArgumentError`
immediately.

## Attributes

| Reader | Value |
|---|---|
| `ticker` | the lower-cased ticker |
| `days` | Integer |
| `type` | Symbol |
| `sma_periods` | `Array<Integer>` |

## Instance methods

### `#spec(width: 1100) → Hash`

The complete Vega-Lite spec, built by [`Spec.build`](spec.md) from `records` and `title`. Reads
the market on every call.

### `#records → Array<Hash>`

The chart rows inside the window, oldest first, each with `date`, `open`, `high`, `low`, `close`,
`volume` and one `"SMA n"` field per period. Moving averages are computed over the warm-up rows too,
so they are filled from the first visible row when the store holds enough history.

Raises `Error` (`no prices for … between … and …`) when the window is empty.

### `#title → Hash`

```ruby
{ "text" => "IBM",
  "subtitle" => "International Business Machines Corporation  ·  2026-07-28 to 2026-11-25" }
```

The company name is left out when `market.stock` returns `nil`.

### `#last_date → Date`

The ticker's latest stored date (memoized). Raises `Error` (`no price history for …`) when the
market has none.

### `#start_date → Date`

`last_date - days`: the first visible date.

## How the fetch window is computed

```text
from = start_date - Series.warmup_days(sma_periods)
to   = last_date
```

`prices(ticker, from:, to:)` is called once per `records` call, and the rows before `start_date`
are dropped after the averages are computed.
