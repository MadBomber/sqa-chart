# frozen_string_literal: true

require "test_helper"

class IndicatorSpecTest < Minitest::Test
  Indicators    = SQA::Chart::Indicators
  IndicatorSpec = SQA::Chart::IndicatorSpec

  def market = @market ||= FakeMarket.rising("ibm", from: "2025-06-01", to: "2026-06-30")

  def chart(names) = SQA::Chart::PriceChart.new("ibm", days: 90, indicators: names, market: market)

  def test_panels_stack_between_price_and_volume
    vconcat = chart("rsi,macd,bbands").spec["vconcat"]

    assert_equal 4, vconcat.size
    assert_equal "RSI 14", vconcat[1]["layer"].first.dig("encoding", "y", "title")
    assert_equal "volume", vconcat.last.dig("encoding", "y", "field")
  end

  def test_overlays_join_the_moving_averages_and_points_are_dots
    layers = chart("bbands,sar").spec["vconcat"][0]["layer"]
    folded = layers.find { it["transform"] }["transform"][0]["fold"]

    assert_equal ["SMA 20", "SMA 50", "BB 20 upper", "BB 20 middle", "BB 20 lower"], folded
    assert_equal "point", layers.last.dig("mark", "type")
  end

  def test_overlays_draw_without_moving_averages
    spec = SQA::Chart::PriceChart.new("ibm", days: 90, sma: [], indicators: "ema", market: market).spec

    assert(spec["vconcat"][0]["layer"].any? { it["transform"]&.first&.dig("fold") == ["EMA 21"] })
  end

  def test_macd_panel_has_a_histogram_lines_and_a_zero_rule
    layers = IndicatorSpec.panel(Indicators.request("macd"), 60, 1000)["layer"]

    assert_equal(%w[bar line rule], layers.map { it.dig("mark", "type") })
    assert_equal ["MACD line", "MACD signal"], layers[1]["transform"][0]["fold"]
    assert_equal [{ "level" => 0 }], layers[2]["data"]["values"]
  end

  def test_bounded_oscillators_get_a_fixed_axis
    assert_equal({ "domain" => [0, 100] }, IndicatorSpec.y_axis(Indicators.request("rsi"))["scale"])
    assert_equal({ "zero" => false }, IndicatorSpec.y_axis(Indicators.request("atr"))["scale"])
  end

  def test_records_carry_every_indicator_field
    record = chart("rsi,adx").records.last

    assert(["RSI 14", "ADX 14", "ADX 14 +DI", "ADX 14 -DI"].all? { record.key?(it) })
  end

  def test_indicators_widen_the_warmup
    SQA::Chart::PriceChart.new("ibm", days: 90, sma: [5], indicators: "macd", market: market).records

    assert_equal Date.new(2026, 6, 30) - 90 - 63, market.requests.last[:from]
  end
end
