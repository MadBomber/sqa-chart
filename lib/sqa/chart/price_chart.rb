# frozen_string_literal: true

require "date"

module SQA
  module Chart
    # A price chart for one ticker over the most recent N calendar days held
    # in sqa's market store.
    #
    # The window is anchored to the ticker's latest stored date rather than
    # today, so a store that hasn't been refreshed still charts N days.
    class PriceChart
      attr_reader :ticker, :days, :type, :sma_periods

      # @param ticker [String]
      # @param days [Integer] Calendar days to show
      # @param type [Symbol] :candle or :line
      # @param sma [Array<Integer>] Moving-average periods to overlay
      # @param market [#prices, #last_price_date, #stock] sqa's market store
      def initialize(ticker, days: 180, type: :candle, sma: [20, 50], market: SQA::Store.market)
        @ticker      = ticker.to_s.downcase
        @days        = Integer(days)
        @type        = type.to_sym
        @sma_periods = Array(sma).map { Integer(it) }
        @market      = market
      end

      # @param width [Integer]
      # @return [Hash] Vega-Lite spec
      # @raise [SQA::Chart::Error] when the store holds no prices for the window
      def spec(width: 1100)
        Spec.build(records, title: title, type: type, sma_periods: sma_periods, width: width)
      end

      # @return [Array<Hash>] Chart records for the visible window
      def records
        all = Series.records(rows, sma_periods: sma_periods)
        Series.since(all, start_date).tap do |visible|
          raise Error, "no prices for #{ticker.upcase} between #{start_date} and #{last_date}" if visible.empty?
        end
      end

      # @return [Hash] Vega-Lite title with the company name and date range
      def title
        name = @market.stock(ticker)&.fetch("name", nil)
        range = "#{start_date} to #{last_date}"
        { "text" => ticker.upcase, "subtitle" => [name, range].compact.join("  ·  ") }
      end

      # @return [Date] Most recent date in the store for this ticker
      def last_date
        @last_date ||= begin
          latest = @market.last_price_date(ticker)
          raise Error, "no price history for #{ticker.upcase} in #{SQA::Store.market_path}" unless latest

          Date.parse(latest)
        end
      end

      # @return [Date] First visible date
      def start_date = last_date - days

      private

      def rows
        @market.prices(ticker, from: start_date - Series.warmup_days(sma_periods), to: last_date)
      end
    end
  end
end
