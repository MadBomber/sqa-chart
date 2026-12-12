# How It Works

A chart goes through five stages, each handled by one small class or module. Knowing them tells
you where to hook in when integrating, and where to look when something goes wrong.

<figure class="diagram" markdown>
  ![The sqa-chart pipeline from sqa.db to an inline image](../assets/diagrams/pipeline.svg)
  <figcaption>Blue: the sqa gem · orange: data shaping · purple: the Vega-Lite spec · green: external programs · teal: output</figcaption>
</figure>

## 1. Read prices — `SQA::Store.market`

All price data comes from the `sqa` gem's market store, `SQA::Store::Market`, backed by
`sqa.db`. sqa-chart calls three of its methods:

| Method | Used for |
|---|---|
| `last_price_date(ticker)` | anchoring the chart window to the newest stored day |
| `prices(ticker, from:, to:)` | the daily rows, oldest first |
| `stock(ticker)` | the company name for the subtitle |

Any object with those methods works — see [Market Data](../integration/market-data.md).

## 2. Choose the window — `PriceChart`

[`PriceChart`](../reference/price-chart.md) decides which rows to fetch:

- **Anchored to the data, not the clock.** The window ends on the ticker's latest *stored* date
  and starts `days` calendar days earlier. A store that has not been refreshed for a week still
  shows a full window.
- **Warm-up rows.** Moving averages need history *before* the first visible day, or the lines
  would start late and wobbly. PriceChart fetches `Series.warmup_days(sma_periods)` extra calendar
  days — `ceil(longest_period × 1.5) + 10`, because there are only about 252 trading days per 365
  calendar days — then trims them off after the averages are computed.

## 3. Shape the rows — `Series`

[`Series`](../reference/series.md) is a set of pure functions. `Series.records` renames sqa's
storage columns to short chart fields and appends one field per moving average:

| sqa store column | chart field |
|---|---|
| `timestamp` | `date` |
| `open_price` / `high_price` / `low_price` / `close_price` | `open` / `high` / `low` / `close` |
| `volume` | `volume` |
| *(computed)* | `SMA 20`, `SMA 50`, … |

## 4. Describe the chart — `Spec` and `Theme`

[`Spec.build`](../reference/spec.md) returns a complete
[Vega-Lite v5](https://vega.github.io/vega-lite/) specification as a plain Ruby Hash: the data,
a price panel stacked over a volume panel (`vconcat`) sharing one time axis, and the
[`Theme`](../reference/theme.md) config.

- **Candlesticks** are two layers: a `rule` from low to high (the wick) and a `bar` from open to
  close (the body), green when the close is at or above the open, red otherwise.
- **Moving averages** are folded into long form so every average shares one legend.
- **The time axis** reads "Sep 03" for windows up to about 400 days and "Jul 2025" beyond that.

Because the spec is just data, you can change it before rendering — see
[Building Specs](../integration/building-specs.md).

## 5. Render and display — `Renderer` and `Terminal`

[`Renderer`](../reference/renderer.md) writes the spec to a temporary JSON file and runs
`vl-convert` with the sub-command that matches the output file's extension
(`vl2png`, `vl2svg`, `vl2pdf`, `vl2html`). A `.json` output skips vl-convert and writes the spec
itself. PNGs are rendered at scale 2 for Retina sharpness.

[`Terminal`](../reference/terminal.md) runs `imgcat` on the PNG. `SQA::Chart.display` ties the two
together with a temporary file that is deleted after display, so showing a chart leaves nothing
behind.

## Design choices

- **sqa owns the data.** sqa-chart never opens `sqa.db`, so it always charts whatever store sqa is
  configured to use, and shares sqa's freshness and source policies.
- **Specs are data.** Building a Hash instead of drawing pixels means the same spec can be shown in
  a terminal, written to a file, or embedded in a web page with `vega-embed`.
- **External renderer.** `vl-convert` keeps JavaScript out of the Ruby process; sqa-chart only
  shells out with an argument array (no shell string), so tickers and paths are never interpreted
  by a shell.
