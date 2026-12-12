# frozen_string_literal: true

require "optparse"

module SQA
  module Chart
    # Command-line entry point: `sqa-chart TICKER... [options]`.
    class CLI
      DEFAULTS = { days: 180, type: :candle, sma: [20, 50], width: nil, output: nil,
                   list: false, help: false, version: false }.freeze

      DESCRIPTION = <<~TEXT
        Charts daily prices from sqa's market store: candlesticks (or a close
        line) with moving averages over a volume panel, drawn inline in iTerm2.
      TEXT

      EXAMPLES = <<~TEXT
        Examples:
            sqa-chart IBM                      candles, last 180 days, SMA 20 & 50
            sqa-chart IBM KO MCD -d 90         several tickers, one after another
            sqa-chart KO -t line -d 365        close-price line
            sqa-chart IBM -s 10,30 -W 80%      your own averages, 80% of window width
            sqa-chart IBM -s none -o ibm.svg   write a file instead of displaying
            sqa-chart --list                   tickers held in the market store

        Requirements:
            vl-convert on PATH   https://github.com/vega/vl-convert/releases
            iTerm2's imgcat      for display (not needed with --output)
            Prices are read from sqa's market store and never downloaded here;
            load a ticker first (e.g. sqa-advisor --preload SYMBOL).
      TEXT

      # @param argv [Array<String>]
      # @return [Integer] Process exit status
      def self.start(argv = ARGV) = new.run(argv)

      # @param market [#prices, #last_price_date, #stock, #stock_tickers]
      # @param stdout [IO]
      # @param stderr [IO]
      def initialize(market: nil, stdout: $stdout, stderr: $stderr)
        @market = market
        @stdout = stdout
        @stderr = stderr
      end

      # @param argv [Array<String>]
      # @return [Integer] Process exit status
      def run(argv)
        options, tickers = parse(argv)
        return say(VERSION) if options[:version]
        return say(help) if options[:help] || (tickers.empty? && !options[:list])
        return list_tickers if options[:list]
        raise Error, "--output takes a single ticker" if options[:output] && tickers.size > 1

        tickers.each { chart(it, options) }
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
        spec   = PriceChart.new(ticker, market:, **options.slice(:days, :type, :sma)).spec
        output = options[:output]
        return SQA::Chart.display(spec, terminal: Terminal.new(width: options[:width])) unless output

        Renderer.new.render(spec, output)
        @stdout.puts "wrote #{output}"
      end

      def list_tickers
        @stdout.puts market.stock_tickers.map(&:upcase).join(" ")
        0
      end

      def parser(options)
        OptionParser.new do |opts|
          opts.banner = "Usage: sqa-chart TICKER... [options]\n\n#{DESCRIPTION}\nOptions:"

          opts.on("-d", "--days N", Integer, "Calendar days to show (default #{DEFAULTS[:days]})") { options[:days] = it }
          opts.on("-t", "--type TYPE", Spec::TYPES, "candle or line (default candle)") { options[:type] = it }
          opts.on("-s", "--sma LIST", "Moving averages, e.g. 20,50 or none (default 20,50)") do |list|
            options[:sma] = list == "none" ? [] : list.split(",").map { Integer(it) }
          end
          opts.on("-W", "--width N", "imgcat width: cells, Npx, or N%") { options[:width] = it }
          opts.on("-o", "--output FILE", "Write .png/.svg/.pdf/.html/.json instead of displaying") { options[:output] = it }
          opts.on("-l", "--list", "List tickers held in the market store") { options[:list] = true }
          opts.on("-v", "--version", "Show version") { options[:version] = true }
          opts.on("-h", "--help", "Show this help") { options[:help] = true }
          opts.separator "\n#{EXAMPLES}"
        end
      end
    end
  end
end
