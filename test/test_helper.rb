# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)

require "simplecov"
SimpleCov.start do
  add_filter "/test/"
  add_group "Core", "lib/sqa/chart"
end

require "sqa/chart"
require "minitest/autorun"
require "minitest/reporters"

Minitest::Reporters.use! [Minitest::Reporters::SpecReporter.new]

# Stands in for SQA::Store::Market: same method names and row shape, backed
# by an in-memory price series. Keeps the suite off the real sqa.db.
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
