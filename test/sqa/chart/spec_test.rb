# frozen_string_literal: true

require "test_helper"

class SpecTest < Minitest::Test
  Spec = SQA::Chart::Spec

  def records = [{ "date" => "2026-01-02", "open" => 1, "high" => 2, "low" => 0.5, "close" => 1.5, "volume" => 10 }]

  def test_build_stacks_price_over_volume_with_shared_x
    spec = Spec.build(records, title: "IBM")

    assert_equal Spec::SCHEMA, spec["$schema"]
    assert_equal "transparent", spec["background"]
    assert_equal 2, spec["vconcat"].size
    assert_equal "shared", spec.dig("resolve", "scale", "x")
    assert_equal records, spec.dig("data", "values")
  end

  def test_candle_panel_has_wick_and_body_layers
    layers = Spec.build(records, title: "x", type: :candle, sma_periods: [])["vconcat"][0]["layer"]

    assert_equal(%w[rule bar], layers.map { it.dig("mark", "type") })
    assert_equal "high", layers[0].dig("encoding", "y2", "field")
    assert_equal "close", layers[1].dig("encoding", "y2", "field")
  end

  def test_line_panel_plots_close
    layers = Spec.build(records, title: "x", type: :line, sma_periods: [])["vconcat"][0]["layer"]

    assert_equal(["line"], layers.map { it.dig("mark", "type") })
    assert_equal "close", layers[0].dig("encoding", "y", "field")
  end

  def test_sma_layer_folds_each_average_into_one_legend
    layer = Spec.sma_layer([20, 50])

    assert_equal ["SMA 20", "SMA 50"], layer["transform"][0]["fold"]
    assert_equal ["SMA 20", "SMA 50"], layer.dig("encoding", "color", "scale", "domain")
  end

  def test_unknown_type_raises
    assert_raises(SQA::Chart::Error) { Spec.build(records, title: "x", type: :pie) }
  end

  def test_date_axis_uses_month_day_then_month_year
    short = [{ "date" => "2026-01-02" }, { "date" => "2026-06-30" }]
    long  = [{ "date" => "2024-01-02" }, { "date" => "2026-06-30" }]

    assert_equal "%b %d", Spec.date_axis(short)["format"]
    assert_equal "%b %Y", Spec.date_axis(long)["format"]
  end

  def test_volume_axis_carries_date_format
    axis = Spec.build(records, title: "x")["vconcat"][1].dig("encoding", "x", "axis")

    assert_equal "%b %d", axis["format"]
  end

  def test_bar_size_is_clamped
    assert_in_delta 14.0, Spec.bar_size(1, 1000)
    assert_in_delta 1.0, Spec.bar_size(10_000, 1000)
    assert_in_delta 7.0, Spec.bar_size(100, 1000)
  end

  def test_direction_color_tests_close_against_open
    assert_equal "datum.close >= datum.open", Spec.direction_color.dig("condition", "test")
  end
end
