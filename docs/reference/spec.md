# SQA::Chart::Spec

Pure functions that build Vega-Lite v5 specifications from chart records (see
[`Series.records`](series.md)). The layout is a price panel stacked over a volume panel, sharing
one time axis.

## Constants

| Constant | Value |
|---|---|
| `SCHEMA` | `"https://vega.github.io/schema/vega-lite/v5.json"` |
| `TYPES` | `[:candle, :line]` |
| `X_AXIS` | `{"labelAngle" => 0}` — the visible time axis |
| `HIDDEN_X_AXIS` | `{"labels" => false, "ticks" => false, "domain" => false}` — the price panel's |

## `Spec.build(records, title:, type: :candle, sma_periods: [], width: 1100) → Hash`

The complete spec. See [Building Specs](../integration/building-specs.md#anatomy-of-the-spec) for
its structure. Raises `Error` for a `type` not in `TYPES` (it must be a Symbol).

## Panel builders

| Function | Returns |
|---|---|
| `price_panel(type, sma_periods, count, width)` | upper panel: 420 px high, price layers plus an SMA layer when periods are given, x axis hidden |
| `volume_panel(count, width, axis = X_AXIS)` | lower panel: 120 px high, volume bars colored by direction, labelled `~s` (5M, 10M) |

## Layer builders

| Function | Returns |
|---|---|
| `candle_layers(count, width)` | a `rule` layer `low`→`high` (stroke 1.5) and a `bar` layer `open`→`close` |
| `line_layers` | one `line` on `close`, `Theme::FOREGROUND`, stroke 2.5 |
| `sma_layer(sma_periods)` | one `line` layer that folds the `SMA n` fields into `average`/`value`, colored from `Theme::SERIES` |

## Encoding helpers

| Function | Returns |
|---|---|
| `price_y(field, title)` | a quantitative y encoding whose scale does not start at zero |
| `x_encoding(axis = X_AXIS)` | the temporal `date` x encoding |
| `date_axis(records)` | `X_AXIS` plus `"format" => "%b %d"`, or `"%b %Y"` when the records span more than 400 days |
| `direction_color` | `Theme::UP` when `datum.close >= datum.open`, else `Theme::DOWN` |
| `bar_size(count, width)` | 70% of the pixels per day, clamped to 1–14 and rounded to 0.1 |

```ruby
SQA::Chart::Spec.bar_size(120, 1100)   # => 6.4
SQA::Chart::Spec.bar_size(2500, 1100)  # => 1.0
```

Each function is public so you can assemble your own layouts from the same parts:

```ruby
spec = SQA::Chart::Spec.build(records, title: "IBM")
spec["vconcat"].insert(1, my_rsi_panel)   # a third panel between price and volume
```
