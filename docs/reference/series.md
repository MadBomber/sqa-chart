# SQA::Chart::Series

Pure functions (`module_function`) that turn sqa store rows into chart records. Nothing here reads
the store or keeps state.

## `Series.sma(values, period) → Array<Float, nil>`

Simple moving average aligned with its input: `nil` until a full window is available, then the
mean of the last `period` values, rounded to 4 decimal places.

```ruby
SQA::Chart::Series.sma([1, 2, 3, 4, 5], 3)   # => [nil, nil, 2.0, 3.0, 4.0]
```

Runs in one pass (a running sum), so it is cheap even for decades of data.

## `Series.sma_label(period) → String`

The record field name and legend label for a moving average:

```ruby
SQA::Chart::Series.sma_label(20)   # => "SMA 20"
```

## `Series.records(rows, sma_periods: []) → Array<Hash>`

Converts store rows to chart records with [`record`](#seriesrecordrow-hash) and adds one
`sma_label(period)` field per period, computed over the `close_price` of **all** the rows given.

```ruby
rows = SQA::Store.market.prices("ibm", from: "2026-01-01")
SQA::Chart::Series.records(rows, sma_periods: [20]).last.keys
# => ["date", "open", "high", "low", "close", "volume", "SMA 20"]
```

## `Series.record(row) → Hash`

One store row under chart field names:

| Store column | Record field |
|---|---|
| `timestamp` | `date` |
| `open_price` | `open` |
| `high_price` | `high` |
| `low_price` | `low` |
| `close_price` | `close` |
| `volume` | `volume` |

`adj_close_price` is dropped.

## `Series.since(records, date) → Array<Hash>`

Records whose `date` is on or after `date` (a `Date` or ISO-8601 String). The comparison is on ISO
strings, which sort chronologically.

## `Series.warmup_days(sma_periods) → Integer`

Extra calendar days to fetch before the window so the longest average is fully formed at the left
edge:

```ruby
SQA::Chart::Series.warmup_days([])        # => 0
SQA::Chart::Series.warmup_days([20, 50])  # => 85   (ceil(50 × 1.5) + 10)
```

The 1.5 factor covers weekends and holidays (about 252 trading days per 365 calendar days); the
extra 10 days cover long market closures.
