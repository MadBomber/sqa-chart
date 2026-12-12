# Case Study: sqa-advisor

[sqa-advisor](https://github.com/MadBomber/sqa-advisor) is an agentic investment-analysis REPL:
Claude, via [RubyLLM](https://rubyllm.com), calls domain tools and writes a Markdown report. Its
`PriceChart` tool lets the model put charts in that report — and the REPL draws them inline.

This integration solves a problem every LLM integration has: **the model cannot see the image.**

## The design

<div class="grid" markdown>

**1. The tool renders a PNG** and returns, as JSON, the file path, a ready-made Markdown image
line, and the chart's key numbers.

**2. The model writes the Markdown line** into its report, on a line by itself, and describes the
chart only from the returned numbers.

**3. The REPL's Markdown renderer** spots a lone `![alt](file.png)` line and, on an iTerm2
terminal, draws the image there with `imgcat`.

</div>

```text
⚙ PriceChart · symbol: HL, range: 1y … ✓

## Technical Analysis
[chart drawn inline here]
HL closed at 12.84, up 41.2% over the year and 6.3% above its 50-day average…
```

## The tool

`SQA::Advisor::Tools::PriceChart` (`lib/sqa/advisor/tools/price_chart.rb`), abridged:

```ruby
class PriceChart < RubyLLM::Tool
  include PriceHistory     # refresh_prices, market_store, range helpers

  description "Draw a price chart for one stock from SQA's stored daily bars ... To show it, " \
              "put the returned `markdown` value in your report on a line by itself ... You " \
              "cannot see the image: the result's summary gives its key numbers."

  param :symbol, desc: "The stock ticker symbol (e.g. AAPL, HL)"
  param :range,  desc: "Chart window: 1mo, 3mo, 6mo, 1y, 2y, 5y, 10y, max (default: 6mo)", required: false
  param :type,   desc: "candle or line (default: candle; line reads better for 2y and longer)", required: false
  param :sma,    desc: "Moving-average periods, comma separated (default: 20,50; 'none' for none)", required: false

  def execute(symbol:, range: "6mo", type: "candle", sma: "20,50")
    symbol  = symbol.upcase.strip
    periods = self.class.sma_periods(sma)
    chart   = build_chart(symbol, range, type, periods)
    path    = renderer.render(chart.spec, chart_path(symbol, range))

    JSON.generate({ symbol: symbol, range: range, chart: path,
                    markdown: "![#{symbol} #{range} price chart](#{path})",
                    **self.class.summary(chart.records, periods) })
  rescue StandardError => e
    "Error charting #{symbol}: #{e.message}"
  end

  def build_chart(symbol, range, type, periods)
    refresh_prices(symbol)                       # bring the store up to date via SQA::Stock
    SQA::Chart::PriceChart.new(symbol, days: chart_days(symbol, range),
                               type: self.class.chart_type(type), sma: periods, market: market_store)
  end
end
```

### What the model receives

```json
{
  "symbol": "IBM", "range": "3mo",
  "chart": "/var/folders/.../sqa-advisor-charts/ibm-3mo-20261211-214319.png",
  "markdown": "![IBM 3mo price chart](/var/folders/.../ibm-3mo-20261211-214319.png)",
  "from": "2026-08-26", "to": "2026-11-25", "bars": 65,
  "first_close": 228.29, "last_close": 243.47, "change_pct": 6.65,
  "period_high": 258.09, "period_low": 216.3,
  "moving_averages": {
    "SMA 20": { "value": 242.22, "close_vs_pct": 0.51 },
    "SMA 50": { "value": 235.65, "close_vs_pct": 3.32 }
  }
}
```

The summary comes straight from `PriceChart#records` — the same rows the chart draws — so what the
model says and what the reader sees cannot disagree.

### Decisions worth copying

| Decision | Why |
|---|---|
| Refresh through sqa before charting | sqa-chart is read-only; the app decides freshness and price source |
| Map the LLM's `range` (`6mo`, `1y`, `max`) to `days:` | models handle named ranges better than day counts; `max` uses the store's full coverage |
| Save to `SQA_ADVISOR_CHART_DIR`, else a temp dir | report images must outlive the tool call; timestamped names never collide |
| Return errors as text, not exceptions | a missing `vl-convert` costs one chart, not the whole report |
| Give the tool its own failure source | its failures never block the Yahoo or market-store tools |
| Tell the model it cannot see the image | stops it inventing visual details |

## Inline images in the REPL

`SQA::Advisor::Terminal::MarkdownStream` renders the streamed answer line by line. One pattern
gets special treatment:

```ruby
IMAGE = /\A\s*!\[([^\]]*)\]\(([^)\s]+\.png)\)\s*\z/i

def show_image(line)
  path = @images && line[IMAGE, 2]
  return false unless path && File.file?(path)

  @out.flush if @out.respond_to?(:flush)
  @images.call(path) ? true : false
rescue StandardError
  false
end
```

`@images` is set only on an iTerm2 TTY, by `Terminal::InlineImage.for(out)`, which wraps an
`SQA::Chart::Terminal`:

```ruby
def supported?(out, env = ENV)
  out.respond_to?(:tty?) && out.tty? &&
    (env["TERM_PROGRAM"] == "iTerm.app" || env["LC_TERMINAL"] == "iTerm2")
end

def for(out, env = ENV)
  return nil unless supported?(out, env)

  terminal = SQA::Chart::Terminal.new(width: "90%")
  ->(path) { terminal.show(path) }
end
```

Anywhere else — piped output, another terminal, a missing file, a failed `imgcat` — the line is
printed as ordinary Markdown text, so the report still reads correctly and still links the image.

## Lessons for your own LLM tools

1. **Return numbers with the picture.** The model reasons over the summary; the human looks at the
   chart.
2. **Hand the model a ready-made reference** (here a Markdown image line) instead of asking it to
   construct paths.
3. **Keep display out of the tool.** The tool only writes a file; the UI decides whether and how
   to show it. The same tool works in a web UI, a Slack bot or a saved report.
4. **Degrade to text.** Every display path falls back to printing the Markdown.
