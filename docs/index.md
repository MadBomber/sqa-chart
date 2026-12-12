# SQA::Chart

**Vega-Lite price charts of [SQA](https://github.com/MadBomber/sqa) market data, rendered
with [vl-convert](https://github.com/vega/vl-convert) and shown inline in iTerm2.**

`sqa-chart` turns the daily price history that the `sqa` gem keeps in its market store into a
chart you can see without leaving the terminal: candlesticks (or a close-price line), moving
averages, and a volume panel underneath, on a dark, high-contrast theme.

<figure class="chart-frame" markdown>
  ![IBM candlestick chart with 20- and 50-day moving averages over a volume panel](assets/images/ibm-candle.svg)
  <figcaption>sqa-chart IBM -d 120 — candlesticks, SMA 20 and SMA 50, volume colored by the day's direction</figcaption>
</figure>

!!! warning "Educational software"
    SQA and everything built on it — including these charts — is a learning tool, not trading
    software. Nothing it draws is investment advice.

## Two ways to use it

<div class="grid cards" markdown>

-   :material-console:{ .lg .middle } **The `sqa-chart` command**

    ---

    Chart any ticker in sqa's market store straight from the shell, several at a time, or
    write the chart to a PNG, SVG, PDF, HTML page or Vega-Lite JSON file.

    [:octicons-arrow-right-24: CLI Guide](cli/index.md)

-   :material-puzzle:{ .lg .middle } **The `SQA::Chart` library**

    ---

    Add charts to your own Ruby program — a CLI command, an LLM tool, a report job or a web
    page — using the same market data the rest of the `sqa` ecosystem uses.

    [:octicons-arrow-right-24: Integration Guide](integration/index.md)

</div>

## At a glance

```bash
sqa-chart IBM                     # candlesticks, last 180 days, SMA 20 & 50
sqa-chart KO -t line -d 730       # two years as a close-price line
sqa-chart IBM -o ibm.svg          # write a file instead of displaying
```

```ruby
require "sqa/chart"

SQA::Chart.show("ibm", days: 120)                     # straight to iTerm2
spec = SQA::Chart::PriceChart.new("ibm").spec         # a plain Vega-Lite Hash
SQA::Chart::Renderer.new.render(spec, "ibm.svg")      # or .png/.pdf/.html/.json
```

## What it is — and is not

| sqa-chart **does** | sqa-chart **does not** |
|---|---|
| Read prices through `sqa`'s market store (`SQA::Store.market`) | Open `sqa.db` itself, or download prices |
| Build complete Vega-Lite v5 specifications as Ruby Hashes | Ship a JavaScript runtime — `vl-convert` does the rendering |
| Render PNG, SVG, PDF and standalone HTML via `vl-convert` | Compute technical indicators beyond simple moving averages (that is `sqa-tai`'s job) |
| Display images inline in iTerm2 via `imgcat` | Work in terminals without the iTerm2 inline-image protocol (use `--output` there) |

## Where it fits

```
sqa-tai ─┐
sqa-bi  ─┴→  sqa  →  sqa-chart  →  sqa-cli      (sqa chart)
                               →  sqa-advisor  (PriceChart tool)
                               →  your application
```

`sqa-chart` depends on `sqa` and nothing else in the ecosystem, so any program that already
uses `sqa` can add charts with one more gem.

## Next steps

- [Install](getting-started/installation.md) the gem and its two external programs.
- Read [How It Works](getting-started/how-it-works.md) for the pipeline from database row to pixels.
- Jump to the [CLI Guide](cli/index.md) or the [Integration Guide](integration/index.md).
