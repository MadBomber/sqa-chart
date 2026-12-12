# Quick Start

Five lines from nothing to a chart. These examples assume IBM is in your market store
(`sqa-chart --list`) and `vl-convert` is on your `PATH`.

## Show a chart in iTerm2

```ruby
require "sqa/chart"

SQA::Chart.show("ibm", days: 120, sma: [20, 50])
```

`show` builds the chart, renders it to a temporary PNG, displays it with `imgcat` and deletes the
file. It returns `true`, or raises `SQA::Chart::Error`.

## Save a chart to a file

```ruby
require "sqa/chart"

chart = SQA::Chart::PriceChart.new("ibm", days: 120, type: :candle, sma: [20, 50])
SQA::Chart::Renderer.new.render(chart.spec, "ibm.svg")    # or .png .pdf .html .json
```

## Get the numbers behind the chart

```ruby
chart.records.last
# => {"date" => "2026-11-25", "open" => 233.509995, "high" => 246.240005, "low" => 232.169998,
#     "close" => 243.470001, "volume" => 5230100, "SMA 20" => 242.223, "SMA 50" => 235.6537}

chart.start_date   # => #<Date: 2026-07-28>
chart.last_date    # => #<Date: 2026-11-25>
chart.title
# => {"text"=>"IBM", "subtitle"=>"International Business Machines Corporation  ·  2026-07-28 to 2026-11-25"}
```

## Handle failures

```ruby
begin
  SQA::Chart.show(ticker)
rescue SQA::Chart::Error => e
  warn "No chart: #{e.message}"
end
```

Every failure sqa-chart anticipates — a ticker with no stored prices, a missing `vl-convert` or
`imgcat`, an unsupported output type, an unknown chart type — is an `SQA::Chart::Error` with a
message you can show to users unchanged.

## The options

`PriceChart.new` (and therefore `SQA::Chart.show`) accepts:

| Keyword | Default | Meaning |
|---|---|---|
| `days:` | `180` | Calendar days to show, ending on the ticker's latest stored date |
| `type:` | `:candle` | `:candle` or `:line` (strings work too) |
| `sma:` | `[20, 50]` | Moving-average periods; `[]` for none |
| `market:` | `SQA::Store.market` | Where prices come from — see [Market Data](market-data.md) |

`SQA::Chart.show` additionally accepts `terminal:` and `renderer:` to replace the defaults — see
[Rendering and Display](rendering-and-display.md).

Next: [Market Data](market-data.md) explains where the prices come from and how to control it.
