# Building Specs

A chart in sqa-chart is a [Vega-Lite v5](https://vega.github.io/vega-lite/) specification held as
a plain Ruby Hash. You can take it as-is, change it, or build one from your own records.

## From a ticker: `PriceChart#spec`

```ruby
chart = SQA::Chart::PriceChart.new("ibm", days: 120, type: :candle, sma: [20, 50])
spec  = chart.spec               # default plot width 1100 px
spec  = chart.spec(width: 800)   # narrower
```

Each call re-reads the market, so call `spec` once and reuse the result.

## Anatomy of the spec

```ruby
spec.keys
# => ["$schema", "title", "background", "data", "vconcat", "resolve", "config"]
```

| Key | Contents |
|---|---|
| `$schema` | `https://vega.github.io/schema/vega-lite/v5.json` |
| `title` | `{"text" => "IBM", "subtitle" => "<company name>  ·  <start> to <end>"}` |
| `background` | `"transparent"` |
| `data` | `{"values" => records}` — the chart rows, inlined |
| `vconcat[0]` | the **price panel**: 420 px high, a `layer` array, x axis hidden |
| `vconcat[1]` | the **volume panel**: 120 px high, bars colored by direction, the visible time axis |
| `resolve` | `{"scale" => {"x" => "shared"}}` — both panels share one time scale |
| `config` | `SQA::Chart::Theme.config` — colors, fonts, legend placement |

The price panel's `layer` array holds, in order:

1. **candles** (`type: :candle`): a `rule` layer (wicks, `low`→`high`) and a `bar` layer (bodies,
   `open`→`close`); or **line** (`type: :line`): one `line` layer on `close`;
2. **moving averages**, when any were requested: one `line` layer with a `fold` transform that
   turns the `SMA n` fields into `average`/`value` pairs sharing one legend.

## Post-processing a spec

Because the spec is data, adding to it is ordinary Hash work. Whatever you append to the price
panel's `layer` array is drawn on top of the candles.

### Add a horizontal price level

```ruby
spec = SQA::Chart::PriceChart.new("ibm", days: 120).spec

spec["vconcat"][0]["layer"] << {
  "data"     => { "values" => [{ "level" => 240 }] },
  "mark"     => { "type" => "rule", "color" => "#ffffff", "strokeDash" => [6, 4], "strokeWidth" => 2 },
  "encoding" => { "x" => nil, "y" => { "field" => "level", "type" => "quantitative" } }
}

SQA::Chart::Renderer.new.render(spec, "ibm-level.svg")
```

<figure class="chart-frame" markdown>
  ![IBM candlesticks with a dashed horizontal line at 240](../assets/images/ibm-level.svg)
  <figcaption>A dashed resistance line at $240 added to the price panel</figcaption>
</figure>

!!! warning "Layers inherit the panel's encoding"
    The price panel encodes `x` as the date for every layer. A level line must give its own
    one-row `data` **and** set `"x" => nil`; otherwise Vega-Lite draws one short rule per trading
    day instead of a single line across the chart.

### Mark specific days

Layers that use the chart's own rows can keep the inherited `x`. This one circles every day whose
volume was more than twice the window's average:

```ruby
records = chart.records
average = records.sum { it["volume"] } / records.size.to_f

spec["vconcat"][0]["layer"] << {
  "transform" => [{ "filter" => "datum.volume > #{(2 * average).round}" }],
  "mark"      => { "type" => "point", "shape" => "circle", "size" => 160,
                   "color" => "#ffc94d", "strokeWidth" => 2 },
  "encoding"  => { "y" => { "field" => "high", "type" => "quantitative" } }
}
```

### Resize the panels

```ruby
spec["vconcat"][0]["height"] = 300   # price panel
spec["vconcat"][1]["height"] = 80    # volume panel
```

Width is easier to set at build time with `chart.spec(width: 900)`, because it also drives the
candle and volume bar widths (`Spec.bar_size`).

### Drop the volume panel

The volume panel carries the only visible time axis, so turn the price panel's axis back on when
you remove it:

```ruby
spec["vconcat"].pop
spec["vconcat"][0]["encoding"]["x"]["axis"] =
  SQA::Chart::Spec.date_axis(spec.dig("data", "values"))
```

## Restyling

Colors and fonts live in `spec["config"]`, built by [`Theme.config`](../reference/theme.md).
Override any part of it:

```ruby
spec["config"]["axis"]["labelFontSize"] = 18
spec["config"]["title"]["fontSize"]     = 28
```

For a light page, every text color must change — axes, title **and** legend — or some labels
vanish against the white background:

```ruby
ink = "#111111"
spec["background"] = "#ffffff"
spec["config"]["axis"].merge!("labelColor" => ink, "titleColor" => ink, "gridColor" => "#dddddd")
spec["config"]["title"].merge!("color" => ink, "subtitleColor" => "#444444")
spec["config"]["legend"].merge!("labelColor" => ink, "titleColor" => ink)
```

The candle and volume colors are fixed in the encoding (`Theme::UP` / `Theme::DOWN`) and the SMA
colors come from `Theme::SERIES`; change them by editing the corresponding layer's `color`
encoding.

## From your own records: `Spec.build`

To chart rows that did not come from a `PriceChart`, shape them with
[`Series`](../reference/series.md) and build the spec directly:

```ruby
rows    = SQA::Store.market.prices("ko", from: "2026-01-01")
records = SQA::Chart::Series.records(rows, sma_periods: [30])
spec    = SQA::Chart::Spec.build(records, title: "KO in 2026", type: :line, sma_periods: [30])
```

`Spec.build` takes:

| Argument | Default | Meaning |
|---|---|---|
| `records` | — | Chart rows: `date`, `open`, `high`, `low`, `close`, `volume`, plus `SMA n` fields |
| `title:` | — | A String, or a Hash with `"text"` and `"subtitle"` |
| `type:` | `:candle` | `:candle` or `:line`; anything else raises `SQA::Chart::Error` |
| `sma_periods:` | `[]` | Which `SMA n` fields to draw — they must exist in the records |
| `width:` | `1100` | Plot width in pixels before render scaling |

Note that `Series.records` computes averages over every row you pass, so the first `n - 1` rows
have `nil` averages. Fetch extra history first and trim with `Series.since` if you want lines from
the first visible day — that is what `PriceChart` does for you.

## Building something else entirely

Nothing stops you from writing your own Vega-Lite Hash and using sqa-chart only to render and
display it:

```ruby
spec = {
  "$schema"  => SQA::Chart::Spec::SCHEMA,
  "data"     => { "values" => SQA::Chart::Series.records(SQA::Store.market.prices("ibm", from: "2026-06-01")) },
  "width"    => 900,
  "height"   => 250,
  "mark"     => "area",
  "encoding" => { "x" => { "field" => "date", "type" => "temporal" },
                  "y" => { "field" => "volume", "type" => "quantitative" } },
  "config"   => SQA::Chart::Theme.config
}

SQA::Chart.display(spec)
```

The [Vega-Lite examples gallery](https://vega.github.io/vega-lite/examples/) is the best source of
ideas; any example translates directly into a Ruby Hash.
