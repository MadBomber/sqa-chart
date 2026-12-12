# SQA::Chart

```ruby
require "sqa/chart"
```

The top-level module: the one-call helpers, the error class and the version.

## `SQA::Chart.show(ticker, terminal: Terminal.new, renderer: Renderer.new, **options) → true`

Builds a [`PriceChart`](price-chart.md), renders it to a temporary PNG and shows it in iTerm2.

| Parameter | Description |
|---|---|
| `ticker` | Ticker symbol, any case |
| `terminal:` | A [`Terminal`](terminal.md), or any object with `show(path)` |
| `renderer:` | A [`Renderer`](renderer.md), or any object with `render(spec, path)` |
| `**options` | Passed to `PriceChart.new`: `days:`, `type:`, `sma:`, `market:` |

Raises `SQA::Chart::Error` when the ticker has no prices in the window, or when vl-convert or
imgcat fails.

```ruby
SQA::Chart.show("ibm")
SQA::Chart.show("ko", days: 730, type: :line, sma: [50, 200])
SQA::Chart.show("ibm", terminal: SQA::Chart::Terminal.new(width: "70%"))
```

## `SQA::Chart.display(spec, terminal: Terminal.new, renderer: Renderer.new) → true`

Renders **any** Vega-Lite spec Hash to a temporary PNG, shows it, and deletes the PNG. Use it for
specs you built or modified yourself.

```ruby
spec = SQA::Chart::PriceChart.new("ibm").spec
spec["vconcat"].pop                      # drop the volume panel
SQA::Chart.display(spec)
```

## `SQA::Chart::Error < StandardError`

Raised for every failure sqa-chart anticipates. Messages are complete sentences for end users:

| Raised by | Message |
|---|---|
| `PriceChart#last_date` | `no price history for IBM in /path/to/sqa.db` |
| `PriceChart#records` | `no prices for IBM between 2026-11-20 and 2026-11-25` |
| `Spec.build` | `unknown chart type :pie (candle, line)` |
| `Renderer#command` | `unsupported output type "x.gif" (.png, .svg, .pdf, .html, .json)` |
| `Renderer#render` | `vl-convert failed: …` / `vl-convert not found; install it from https://github.com/vega/vl-convert/releases` |
| `Terminal#show` | `imgcat failed or not found (it needs iTerm2's shell integration utilities)` |
| `CLI#run` | `--output takes a single ticker` (reported, not raised) |

## `SQA::Chart::VERSION`

The gem version as a String.
