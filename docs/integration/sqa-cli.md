# Case Study: sqa-cli

[sqa-cli](https://github.com/MadBomber/sqa-cli) is the `sqa` command-line program, built on Thor.
Its `chart` command is a thin wrapper around sqa-chart — a good model for adding charts to any
command-line application.

```bash
sqa chart -t IBM
sqa chart -t KO --type line -d 365
sqa chart -t IBM --sma 10,30 -W 80%
sqa chart -t IBM --sma none -o ibm.svg
```

## What it adds over a bare wrapper

| Concern | How sqa-cli handles it |
|---|---|
| Option parsing and help | Thor (`sqa help chart`), with defaults declared once in the command class |
| The ticker | sqa-cli's global `-t/--ticker` option, so `--type` has no short flag |
| Loading cost | `sqa-chart` is required inside `execute`, so other commands start without it |
| Errors | `SQA::Chart::Error` propagates to sqa-cli's `run_command`, which prints it and exits 1 |
| Testability | the market and the terminal are injectable through the options hash |

## The command class

The whole integration is one small class (`lib/sqa/cli/commands/chart.rb`), abridged:

```ruby
module SQA::CLI::Commands
  class Chart < Base
    TYPES        = %w[candle line].freeze
    DEFAULTS     = { days: 180, type: "candle", sma: %w[20 50], width: nil, output: nil }.freeze
    OPTION_TYPES = { days: :integer, sma: :list }.freeze

    # Takes one options hash, like every command. :market and :terminal are
    # extra keys for tests and embedding.
    def initialize(options = {})
      given     = options.to_h.transform_keys(&:to_sym)
      @market   = given.delete(:market)
      @terminal = given.delete(:terminal)
      super(given)
    end

    def execute
      require "sqa/chart"

      spec   = SQA::Chart::PriceChart.new(@options[:ticker], **chart_options).spec
      output = @options[:output]
      return SQA::Chart.display(spec, terminal: terminal) unless output

      SQA::Chart::Renderer.new.render(spec, output)
      puts "Chart saved to #{output}"
    end

    # "none" means no averages; otherwise every item is an integer period.
    def sma_periods
      periods = @options[:sma]
      periods == ["none"] ? [] : periods.map { Integer(it) }
    end

    private

    def chart_options
      { days: @options[:days], type: @options[:type].to_sym, sma: sma_periods,
        market: @market || SQA::Store.market }
    end

    def terminal = @terminal || SQA::Chart::Terminal.new(width: @options[:width])
  end
end
```

And its registration with Thor in `SQA::CLI::App`:

```ruby
desc "chart", "Draw a price chart inline in iTerm2 (Vega-Lite via sqa-chart)"
long_desc Commands::Chart::DESCRIPTION, wrap: false
opt Commands::Chart, :days,   aliases: "-d", type: :numeric, banner: "DAYS", desc: "Calendar days to chart"
opt Commands::Chart, :type,   type: :string, enum: Commands::Chart::TYPES, banner: "TYPE", desc: "Chart type"
opt Commands::Chart, :sma,    aliases: "-s", type: :array, banner: "20,50",
                              desc: "Moving-average periods, comma or space separated (or none)"
opt Commands::Chart, :width,  aliases: "-W", type: :string, banner: "N|Npx|N%",
                              desc: "imgcat display width: cells, pixels, or percent"
opt Commands::Chart, :output, aliases: "-o", type: :string, banner: "FILE",
                              desc: "Write .png/.svg/.pdf/.html/.json instead of displaying"
def chart = run_command(Commands::Chart)
```

## Lessons for your own CLI

1. **Build the spec once, then branch.** `PriceChart#spec` reads the store; display and file
   output share the same spec.
2. **Use `SQA::Chart.display`, not `show`,** when you already have a spec — it skips a second
   trip to the market.
3. **Let `SQA::Chart::Error` surface.** Its messages are written for end users; print them as-is.
4. **Make the market and terminal injectable.** The command's tests run with a fake market and a
   fake terminal, so they need neither `sqa.db` nor iTerm2 (see [Testing](testing.md)).
5. **Require lazily** if your CLI has many commands — `sqa/chart` loads `sqa`, which is not free.

## Differences from `sqa-chart`

| | `sqa-chart` | `sqa chart` |
|---|---|---|
| Ticker | positional, several allowed | `-t TICKER`, one per run |
| Chart type | `-t/--type` | `--type` only (`-t` is the ticker) |
| SMA list | `-s 10,30` | `-s 10,30` or `-s 10 30` |
| `--list` | yes | no |
| Success message for `-o` | `wrote FILE` | `Chart saved to FILE` |
