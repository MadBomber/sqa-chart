# Integration Guide

This guide is for Ruby developers adding charts to their own programs with the `SQA::Chart`
library. If you only want charts in your terminal, the [CLI Guide](../cli/index.md) is enough.

<figure class="diagram" markdown>
  ![How sqa-cli, sqa-advisor and your own application use sqa-chart's entry points](../assets/diagrams/integration.svg)
  <figcaption>Orange: applications · purple: sqa-chart entry points · teal: results</figcaption>
</figure>

## Pick your level

sqa-chart is layered. Use the highest level that does what you need and drop down only when you
need control:

| Level | Call | You get | Use it when |
|---|---|---|---|
| One call | `SQA::Chart.show(ticker, **options)` | a chart inline in iTerm2, nothing left on disk | a CLI command or script just needs to *show* a chart |
| Spec | `SQA::Chart::PriceChart.new(ticker, **options).spec` | a Vega-Lite Hash | web pages, custom rendering, post-processing the chart |
| Records | `PriceChart#records` | the visible rows with SMA fields | feeding numbers to an LLM, a table, or your own spec |
| Render | `SQA::Chart::Renderer.new.render(spec, path)` | a PNG/SVG/PDF/HTML/JSON file | reports, attachments, caching |
| Display | `SQA::Chart.display(spec)` / `Terminal#show(path)` | inline display of any spec or image | showing a spec you built or modified yourself |
| Building blocks | `Series`, `Spec`, `Theme` | pure functions and data | charts sqa-chart does not draw out of the box |

## The contract with sqa

sqa-chart reads prices **only** through sqa's market store, `SQA::Store.market`, and never opens
`sqa.db` itself. Two consequences for your application:

1. **Your app owns freshness.** sqa-chart never downloads. Load or refresh a ticker through sqa
   (`SQA::Stock.new(ticker:)`) before charting it — see [Market Data](market-data.md).
2. **Your app owns configuration.** Whatever `SQA_DATA_DIR` / `SQA.config` your app uses, the
   charts follow. Tests can point sqa at a temporary directory or hand `PriceChart` a fake market.

## Requirements in your application

```ruby
# Gemfile
gem "sqa-chart"   # pulls in sqa
```

```ruby
require "sqa/chart"   # also requires "sqa"
```

At run time you also need `vl-convert` on the `PATH` for any rendering, and iTerm2's `imgcat` for
inline display. Handle their absence gracefully — both raise `SQA::Chart::Error` with an
actionable message (see [Rendering and Display](rendering-and-display.md#errors)).

## In this guide

- [Quick Start](quick-start.md) — a working chart in five lines.
- [Market Data](market-data.md) — loading prices, injecting a market, the duck-typed interface.
- [Building Specs](building-specs.md) — options, records, post-processing, restyling.
- [Rendering and Display](rendering-and-display.md) — files, the terminal, web pages, errors.
- [Case Study: sqa-cli](sqa-cli.md) — a Thor command built on sqa-chart.
- [Case Study: sqa-advisor](sqa-advisor.md) — an LLM tool whose charts appear in its reports.
- [Testing Integrations](testing.md) — fakes for the market, the renderer and the terminal.
