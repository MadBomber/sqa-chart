# frozen_string_literal: true

require "test_helper"

class IndicatorsTest < Minitest::Test
  Indicators = SQA::Chart::Indicators

  def market = @market ||= FakeMarket.rising("ibm", from: "2025-06-01", to: "2026-06-30")

  def rows = market.prices("ibm")

  def test_parse_takes_a_list_or_a_comma_string_with_periods
    requests = Indicators.parse("rsi, macd,rsi_21,bbands:10")

    assert_equal %w[rsi macd rsi bbands], requests.map(&:name)
    assert_equal [14, nil, 21, 10], requests.map(&:period)
    assert_equal requests, Indicators.parse(%w[rsi macd rsi_21 bbands_10])
  end

  def test_parse_drops_repeats_and_blanks
    assert_equal 1, Indicators.parse("rsi,,rsi").size
  end

  def test_unknown_names_and_bad_periods_raise
    assert_raises(SQA::Chart::Error) { Indicators.parse("foo") }
    assert_raises(SQA::Chart::Error) { Indicators.parse("rsi_x") }
  end

  def test_fields_name_each_output_without_repeating_the_title
    fields = ->(name) { Indicators.request(name).fields }

    assert_equal ["RSI 14"], fields.call("rsi")
    assert_equal ["ADX 14", "ADX 14 +DI", "ADX 14 -DI"], fields.call("adx")
    assert_equal ["MACD line", "MACD signal", "MACD histogram"], fields.call("macd")
    assert_equal ["BB 20 upper", "BB 20 middle", "BB 20 lower"], fields.call("bbands")
  end

  def test_series_are_aligned_with_the_rows
    series = Indicators.series(Indicators.parse("rsi,macd,stoch"), rows)

    assert(series.values.all? { it.size == rows.size })
    assert_nil series["RSI 14"].first
    refute_nil series["RSI 14"].last
    refute_nil series["MACD histogram"].last
  end

  def test_every_catalog_entry_computes
    series = Indicators.series(Indicators.parse(Indicators::CATALOG.keys), rows)

    series.each { |field, values| refute_nil values.last, "#{field} has no latest value" }
  end

  def test_too_short_a_history_leaves_the_series_empty
    series = Indicators.series(Indicators.parse("rsi"), rows.first(5))

    assert_equal [nil] * 5, series["RSI 14"]
  end

  def test_names_with_underscores_take_a_trailing_period
    assert_equal([%w[linearreg_slope 20], %w[linearreg_slope 10], %w[linearreg 50]],
                 Indicators.parse("linearreg_slope,linearreg_slope_10,linearreg:50").map { [it.name, it.period.to_s] })
  end

  def test_donchian_uses_the_previous_bars_so_a_breakout_can_cross_it
    px = Indicators::Columns.new(open: [], high: [5, 7, 6, 9], low: [1, 3, 2, 4], close: [], volume: [])
    upper, middle, lower = Indicators.donchian(px, 2)

    assert_equal [nil, nil, 7, 7], upper
    assert_equal [nil, nil, 1, 2], lower
    assert_equal [nil, nil, 4.0, 4.5], middle
  end

  def test_linear_regression_is_an_overlay_and_its_slope_a_panel
    assert_equal :overlay, Indicators.request("linearreg").place
    assert_equal ["LinReg slope 20"], Indicators.request("linearreg_slope").fields
    assert_equal :panel, Indicators.request("linearreg_slope").place
  end

  def test_warmup_covers_the_period
    assert_equal 28, Indicators.request("rsi").warmup
    assert_equal 35, Indicators.request("macd").warmup
    assert_equal 4, Indicators.request("obv").warmup
  end
end
