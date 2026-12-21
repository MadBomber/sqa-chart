# frozen_string_literal: true

require "optparse"

module SQA
  module Chart
    # Command-line entry point: `sqa-chart TICKER... [options]`.
    class CLI
      # days is nil until given: price charts default to 180, dashboards to 365.
      DEFAULTS = { days: nil, type: :candle, sma: [20, 50], indicators: [], width: nil, output: nil,
                   list: false, help: false, version: false,
                   dashboard: false, peers: Dashboard::DEFAULT_PEERS, refresh: false, open: true }.freeze

      CHART_DAYS = 180

      DESCRIPTION = <<~TEXT
        Charts daily prices from sqa's market store: candlesticks (or a close
        line) with moving averages over a volume panel, drawn inline in iTerm2.
        --indicators adds Bollinger Bands, Donchian channels, EMA, KAMA, linear
        regression or Parabolic SAR over the price, and RSI, MACD, Stochastic,
        ADX, ATR, OBV, CCI, Williams %R, MFI, Aroon or the regression slope as
        panels below it.

        With --dashboard, writes an interactive one-page technical dashboard
        (Vega, in a web browser) instead: chart types, indicators, oscillators,
        peer performance, drawdown, a return heatmap and a snapshot grid.
      TEXT

      EXAMPLES = <<~TEXT
        Examples:
            sqa-chart IBM                      candles, last 180 days, SMA 20 & 50
            sqa-chart IBM KO MCD -d 90         several tickers, one after another
            sqa-chart KO -t line -d 365        close-price line
            sqa-chart IBM -s 10,30 -W 80%      your own averages, 80% of window width
            sqa-chart IBM -s none -o ibm.svg   write a file instead of displaying
            sqa-chart T -i bbands,rsi,macd     indicators over the price and below it
            sqa-chart T -i rsi_21,stoch,sar    an indicator with its own period
            sqa-chart --list                   tickers held in the market store

            sqa-chart NVDA -D                  dashboard of the last year, opened in a browser
            sqa-chart AAPL -D -d 90 -p qqq     90 days, compared with QQQ
            sqa-chart KO -D --no-open          write ko_dashboard.html, do not open it

        Requirements:
            vl-convert on PATH   https://github.com/vega/vl-convert/releases
            iTerm2's imgcat      for display (not needed with --output)
            A web browser with network access for --dashboard (Vega loads from a CDN)
            Prices are read from sqa's market store and not downloaded here
            unless --refresh is given; load a ticker first (e.g. sqa-advisor
            --preload SYMBOL).
      TEXT

      # @param argv [Array<String>]
      # @return [Integer] Process exit status
      def self.start(argv = ARGV) = new.run(argv)

      # @param market [#prices, #last_price_date, #stock, #stock_tickers]
      # @param stdout [IO]
      # @param stderr [IO]
      # @param opener [#call] opens a written dashboard (given its path) in a browser
      # @param refresher [#call] updates the store for a list of tickers
      def initialize(market: nil, stdout: $stdout, stderr: $stderr,
                     opener: ->(path) { system("open", path) },
                     refresher: ->(tickers) { Dashboard.refresh(tickers, stderr: stderr) })
        @market    = market
        @stdout    = stdout
        @stderr    = stderr
        @opener    = opener
        @refresher = refresher
      end

      # @param argv [Array<String>]
      # @return [Integer] Process exit status
      def run(argv)
        options, tickers = parse(argv)
        return say(VERSION) if options[:version]
        return say(help) if options[:help] || (tickers.empty? && !options[:list])
        return list_tickers if options[:list]
        raise Error, "--output takes a single ticker" if options[:output] && tickers.size > 1

        @refresher.call(tickers + (options[:dashboard] ? options[:peers] : [])) if options[:refresh]
        tickers.each { options[:dashboard] ? dashboard(it, options) : chart(it, options) }
        0
      rescue Error, OptionParser::ParseError, ArgumentError => e
        @stderr.puts "sqa-chart: #{e.message}"
        1
      end

      # @param argv [Array<String>]
      # @return [Array(Hash, Array<String>)] Options and the remaining tickers
      def parse(argv)
        options = DEFAULTS.dup
        tickers = parser(options).parse(argv)
        [options, tickers]
      end

      # @return [String] The full usage statement
      def help = parser({}).help

      private

      def market = @market ||= SQA::Store.market

      def say(text)
        @stdout.puts text
        0
      end

      def chart(ticker, options)
        days   = options[:days] || CHART_DAYS
        spec   = PriceChart.new(ticker, market:, days:, **options.slice(:type, :sma, :indicators)).spec
        output = options[:output]
        return SQA::Chart.display(spec, terminal: Terminal.new(width: options[:width])) unless output

        Renderer.new.render(spec, output)
        @stdout.puts "wrote #{output}"
      end

      # Writes a dashboard page (or its Vega spec, for a .json --output) and
      # opens a page in the browser unless --no-open was given.
      def dashboard(ticker, options)
        board = Dashboard.new(ticker, market:, days: options[:days] || Dashboard::DEFAULT_DAYS, peers: options[:peers])
        path  = board.write(options[:output] || board.default_filename)
        @stdout.puts "wrote #{path}"
        @opener.call(path) if options[:open] && File.extname(path).casecmp?(".html")
      end

      def list_tickers
        @stdout.puts market.stock_tickers.map(&:upcase).join(" ")
        0
      end

      def dashboard_options(opts, options)
        opts.separator ""
        opts.separator "Dashboard options:"
        opts.on("-D", "--dashboard", "Write an interactive HTML dashboard instead of a chart") { options[:dashboard] = true }
        opts.on("-p", "--peers LIST", "Dashboard comparison tickers (default #{DEFAULTS[:peers].join(",")})") do |list|
          options[:peers] = list.split(",").map { it.strip.downcase }
        end
        opts.on("--[no-]open", "Open the written dashboard in a browser (default on)") { options[:open] = it }
        opts.on("--refresh", "Update the store's prices through SQA::Stock first") { options[:refresh] = true }
        opts.separator ""
      end

      def parser(options)
        OptionParser.new do |opts|
          opts.banner = "Usage: sqa-chart TICKER... [options]\n\n#{DESCRIPTION}\nOptions:"

          opts.on("-d", "--days N", Integer,
                  "Calendar days to show (default #{CHART_DAYS}; #{Dashboard::DEFAULT_DAYS} with --dashboard)") { options[:days] = it }
          opts.on("-t", "--type TYPE", Spec::TYPES, "candle or line (default candle)") { options[:type] = it }
          opts.on("-s", "--sma LIST", "Moving averages, e.g. 20,50 or none (default 20,50)") do |list|
            options[:sma] = list == "none" ? [] : list.split(",").map { Integer(it) }
          end
          opts.on("-i", "--indicators LIST",
                  "Indicators, e.g. bbands,rsi,macd or rsi_21 (#{Indicators::CATALOG.keys.join(",")})") do |list|
            options[:indicators] = Indicators.parse(list).map { [it.name, it.period].compact.join("_") }
          end
          opts.on("-W", "--width N", "imgcat width: cells, Npx, or N%") { options[:width] = it }
          opts.on("-o", "--output FILE", "Write .png/.svg/.pdf/.html/.json instead of displaying") { options[:output] = it }
          opts.on("-l", "--list", "List tickers held in the market store") { options[:list] = true }
          dashboard_options(opts, options)
          opts.on("-v", "--version", "Show version") { options[:version] = true }
          opts.on("-h", "--help", "Show this help") { options[:help] = true }
          opts.separator "\n#{EXAMPLES}"
        end
      end
    end
  end
end
