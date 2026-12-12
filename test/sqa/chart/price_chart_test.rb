# frozen_string_literal: true

require "test_helper"

class PriceChartTest < Minitest::Test
  def market = @market ||= FakeMarket.rising("ibm", from: "2026-01-01", to: "2026-06-30")

  def chart(**) = SQA::Chart::PriceChart.new("IBM", market: market, **)

  def test_window_is_anchored_to_latest_stored_date
    chart = chart(days: 30)

    assert_equal Date.new(2026, 6, 30), chart.last_date
    assert_equal Date.new(2026, 5, 31), chart.start_date
  end

  def test_records_start_at_window_with_warm_sma
    records = chart(days: 30, sma: [5]).records

    assert_operator records.first["date"], :>=, "2026-05-31"
    refute_nil records.first["SMA 5"]
  end

  def test_fetches_warmup_before_window
    chart(days: 30, sma: [20]).records

    request = market.requests.last
    assert_equal "ibm", request[:ticker]
    assert_equal Date.new(2026, 5, 31) - 40, request[:from]
  end

  def test_title_has_name_and_range
    title = chart(days: 30).title

    assert_equal "IBM", title["text"]
    assert_equal "IBM Corp  ·  2026-05-31 to 2026-06-30", title["subtitle"]
  end

  def test_unknown_ticker_raises
    error = assert_raises(SQA::Chart::Error) { SQA::Chart::PriceChart.new("zzz", market: market).spec }
    assert_match(/no price history for ZZZ/, error.message)
  end

  def test_spec_is_a_vega_lite_spec
    assert_equal SQA::Chart::Spec::SCHEMA, chart(days: 30).spec["$schema"]
  end
end
