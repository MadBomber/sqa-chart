# frozen_string_literal: true

require "fileutils"
require "json"

module SQA
  module Chart
    # An interactive, single-page technical dashboard for one ticker, drawn
    # by Vega in a web browser.
    #
    # The page shows candles (or Heikin-Ashi, OHLC, line, area) with moving
    # averages, Bollinger bands, Parabolic SAR, a volume profile, a regression
    # channel, Fibonacci levels, MA crosses and candle patterns; volume, RSI,
    # MACD, a selectable oscillator, performance against peers and drawdown
    # panels; an overview brush, a daily-return heatmap, a Finviz-style
    # snapshot, analyst ratings, gauges and return/volume densities. Wheel
    # zoom, drag pan, the brush and the range buttons all move one shared
    # time window, and every panel recomputes from it in the browser.
    #
    # Like {PriceChart}, the window is the last `days` calendar days held in
    # sqa's market store, anchored to the ticker's latest stored bar. Prices,
    # fundamentals and analyst ratings are read only through
    # {SQA::Store.market}; indicators come from sqa-tai. Nothing is downloaded
    # unless you call {.refresh} first.
    #
    # @example Write a one-year dashboard and open it
    #   path = SQA::Chart::Dashboard.new("nvda").write("nvda.html")
    #   system("open", path)
    #
    # @example Ninety days, compared with SPY and QQQ
    #   SQA::Chart::Dashboard.new("aapl", days: 90, peers: %w[spy qqq]).html
    #
    class Dashboard
      DEFAULT_DAYS  = 365
      DEFAULT_PEERS = %w[spy].freeze
      MIN_DAYS      = 30

      attr_reader :ticker, :days, :peers

      # Updates the store's daily bars for each ticker through SQA::Stock.
      # A provider refusal (rate limit, unknown symbol) is reported and the
      # stored history is kept.
      #
      # @param tickers [Array<String>]
      # @param stock_class [Class] SQA::Stock or a stand-in taking ticker:
      # @param stderr [IO] where skipped refreshes are reported
      # @return [Array<String>] the tickers that refreshed
      def self.refresh(tickers, stock_class: SQA::Stock, stderr: $stderr)
        tickers.filter_map do |ticker|
          stock_class.new(ticker: ticker)
          ticker
        rescue StandardError => e
          stderr.puts "sqa-chart: refresh of #{ticker.upcase} skipped (#{e.class}); using stored prices"
          nil
        end
      end

      # @param ticker [String]
      # @param days [Integer] calendar days to show, counted back from the latest stored bar
      # @param peers [Array<String>] tickers to compare against in the relative-performance panel
      # @param market [#prices, #last_price_date, #stock] sqa's market store
      # @raise [SQA::Chart::Error] when days is under {MIN_DAYS}
      def initialize(ticker, days: DEFAULT_DAYS, peers: DEFAULT_PEERS, market: nil)
        @ticker = ticker.to_s.downcase
        @days   = Integer(days)
        @peers  = Array(peers).map { it.to_s.downcase } - [@ticker]
        @market = market
        raise Error, "days must be at least #{MIN_DAYS} (got #{@days})" if @days < MIN_DAYS
      end

      # @return [Hash] every dataset the page draws, plus header metadata (:meta)
      # @raise [SQA::Chart::Error] when the store holds no prices for the ticker
      def data = @data ||= Dataset.build(ticker, peers:, days:, market:)

      # @return [Hash] the full Vega (not Vega-Lite) specification
      def spec = Spec.build(data)

      # @param generated_at [Time] timestamp printed in the footer
      # @return [String] a complete, self-contained HTML page
      def html(generated_at: Time.now) = Page.render(spec, data[:meta], generated_at:)

      # Writes the page, or the bare Vega spec when the path ends in .json.
      #
      # @param path [String]
      # @return [String] the path written
      def write(path)
        FileUtils.mkdir_p(File.dirname(path))
        content = File.extname(path).casecmp?(".json") ? JSON.pretty_generate(spec) : html
        File.write(path, content)
        path
      end

      # @return [String] default file name, e.g. "nvda_dashboard.html"
      def default_filename = "#{ticker}_dashboard.html"

      private

      def market = @market ||= SQA::Store.market
    end
  end
end

require_relative "dashboard/dataset"
require_relative "dashboard/snapshot"
require_relative "dashboard/spec"
require_relative "dashboard/panels"
require_relative "dashboard/side"
require_relative "dashboard/page"
