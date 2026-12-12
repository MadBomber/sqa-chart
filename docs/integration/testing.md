# Testing Integrations

Charting touches three things your test suite should not depend on: the real `sqa.db`, the
`vl-convert` binary, and an iTerm2 terminal. sqa-chart lets you replace each one.

| Dependency | Replace with | Through |
|---|---|---|
| `SQA::Store.market` | a fake market object, or sqa pointed at a temp directory | `market:` keyword |
| `vl-convert` | a fake renderer that writes the spec as JSON | `renderer:` keyword / your own seam |
| `imgcat` | a fake terminal that records what it was asked to show | `terminal:` keyword |

## A fake market

Any object with `last_price_date`, `prices` and `stock` will do (add `stock_tickers` if you test
the CLI's `--list`). sqa-chart's own suite uses this one:

```ruby
class FakeMarket
  attr_reader :requests

  def initialize(rows_by_ticker = {}, names = {})
    @rows     = rows_by_ticker
    @names    = names
    @requests = []
  end

  # Weekday rows with a steadily rising close, oldest-first.
  def self.rising(ticker, from:, to:, start: 100.0)
    days = (Date.parse(from)..Date.parse(to)).reject { it.saturday? || it.sunday? }
    rows = days.each_with_index.map do |day, index|
      close = start + index
      { "timestamp" => day.to_s, "open_price" => close - 0.5, "high_price" => close + 1,
        "low_price" => close - 1, "close_price" => close, "adj_close_price" => close, "volume" => 1_000 + index }
    end
    new({ ticker => rows }, { ticker => "#{ticker.upcase} Corp" })
  end

  def prices(ticker, from: nil, to: nil)
    @requests << { ticker:, from:, to: }
    (@rows[ticker] || []).select { (from.nil? || it["timestamp"] >= from.to_s) && (to.nil? || it["timestamp"] <= to.to_s) }
  end

  def last_price_date(ticker) = @rows[ticker]&.last&.fetch("timestamp")
  def stock(ticker) = @names.key?(ticker) ? { "ticker" => ticker, "name" => @names[ticker] } : nil
  def stock_tickers = @rows.keys.sort
end
```

Recording `requests` lets a test assert on the warm-up window:

```ruby
def test_fetches_warmup_before_window
  market = FakeMarket.rising("ibm", from: "2026-01-01", to: "2026-06-30")
  SQA::Chart::PriceChart.new("IBM", days: 30, sma: [20], market: market).records

  assert_equal Date.new(2026, 5, 31) - 40, market.requests.last[:from]
end
```

### Or: a real store in a temp directory

sqa-advisor points sqa at a throwaway directory for the whole suite and writes real rows into a
real `SQA::Store::Market`:

```ruby
# test_helper.rb
SQA_TEST_DATA_DIR = Dir.mktmpdir("myapp-test-data")
SQA.config.data_dir    = SQA_TEST_DATA_DIR
SQA.config.lazy_update = true          # no upstream refreshes
SQA::Store.reset!

Minitest.after_run do
  SQA::Store.reset!
  FileUtils.remove_entry(SQA_TEST_DATA_DIR)
end
```

```ruby
store = SQA::Store.market
store.save_stock(ticker: "chrt", source: :yahoo_finance, name: "Chart Test Corp")
store.save_prices("chrt", rows)
```

This exercises the real store's SQL as well as your code.

## A fake renderer

Write the spec instead of running `vl-convert`, then assert on its structure:

```ruby
class FakeRenderer
  attr_reader :spec

  def render(spec, path)
    @spec = spec
    File.write(path, JSON.generate(spec))
    path
  end
end
```

```ruby
renderer = FakeRenderer.new
SQA::Chart.display(spec, renderer: renderer, terminal: FakeTerminal.new)

layers = renderer.spec["vconcat"][0]["layer"]
assert_equal %w[rule bar line], layers.map { it.dig("mark", "type") }
```

Alternatively render to `.json` with the real `Renderer` — it skips `vl-convert` for that extension:

```ruby
SQA::Chart::Renderer.with_tempfile(".json") do |path|
  SQA::Chart::Renderer.new.render(spec, path)
  assert_equal "IBM", JSON.parse(File.read(path)).dig("title", "text")
end
```

## A fake terminal

```ruby
class FakeTerminal
  attr_reader :shown

  def show(path)
    @shown = File.size(path)     # the temp file is deleted after show returns
    true
  end
end
```

Record what you need *inside* `show`: `SQA::Chart.display` deletes the temporary PNG as soon as
`show` returns.

## Tests that need vl-convert

Keep one end-to-end test that really renders, and skip it where the binary is missing:

```ruby
def test_display_renders_png_for_terminal
  skip "vl-convert not installed" unless system("which vl-convert > /dev/null 2>&1")

  terminal = FakeTerminal.new
  SQA::Chart.show("ibm", days: 30, market: market, terminal: terminal)

  assert_operator terminal.shown, :>, 0
end
```

## Testing command lines without a process

`SQA::Chart::CLI` takes the market and its output streams in its constructor and returns an exit
status instead of calling `exit`, so a CLI test is a method call:

```ruby
stdout = StringIO.new
stderr = StringIO.new
cli    = SQA::Chart::CLI.new(market: market, stdout: stdout, stderr: stderr)

assert_equal 0, cli.run(%w[--list])
assert_equal "IBM\n", stdout.string

assert_equal 1, cli.run(%w[ibm -t pie])
assert_match(/invalid argument/, stderr.string)
```

Use the same shape — injected collaborators, returned status — in your own commands.
