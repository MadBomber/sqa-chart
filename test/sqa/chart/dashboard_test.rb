# frozen_string_literal: true

require "test_helper"
require "stringio"
require "tmpdir"

class DashboardTest < Minitest::Test
  Dashboard = SQA::Chart::Dashboard
  Spec      = SQA::Chart::Dashboard::Spec
  Dataset   = SQA::Chart::Dashboard::Dataset

  # Two years of NVDA and SPY: enough warm-up for SMA 200 and the 52-week range.
  def market
    @market ||= begin
      nvda = FakeMarket.rising("nvda", from: "2024-06-01", to: "2026-06-30")
      spy  = FakeMarket.rising("spy", from: "2024-06-01", to: "2026-06-30", start: 400.0)
      FakeMarket.new({ "nvda" => nvda.prices("nvda"), "spy" => spy.prices("spy") }, { "nvda" => "NVIDIA Corp" })
    end
  end

  def board(**) = Dashboard.new("NVDA", market: market, **)

  # ---- Dashboard ------------------------------------------------------------

  def test_defaults
    board = board()

    assert_equal "nvda", board.ticker
    assert_equal 365, board.days
    assert_equal %w[spy], board.peers
  end

  def test_peers_exclude_the_ticker_itself
    assert_equal %w[amd], board(peers: %w[NVDA AMD]).peers
  end

  def test_rejects_a_window_under_the_minimum
    error = assert_raises(SQA::Chart::Error) { board(days: 10) }
    assert_match(/at least 30/, error.message)
  end

  def test_unknown_ticker_raises
    error = assert_raises(SQA::Chart::Error) { Dashboard.new("zzz", market: market).data }
    assert_match(/no price history for ZZZ/, error.message)
  end

  def test_data_covers_the_window_anchored_to_the_last_bar
    data = board(days: 90).data

    assert_operator data[:prices].first[:date], :>=, "2026-04-01"
    assert_equal "2026-06-30", data[:prices].last[:date]
    assert_equal "2026-06-30", data[:meta][:asOf]
    assert_equal "3M", data[:meta][:span]
  end

  def test_indicators_are_warm_at_the_window_edge
    first = board.data[:prices].first

    refute_nil first[:sma200]
    refute_nil first[:rsi]
  end

  def test_aroon_regression_donchian_and_kama_are_in_the_data
    last = board.data[:prices].last

    %i[aroonU aroonD lrslope linreg kama donU donM donL].each { refute_nil last[it], "#{it} missing" }
  end

  def test_new_oscillators_and_overlay_toggles_are_offered
    signals = board.spec[:signals]
    osc     = signals.find { it[:name] == "osc" }

    assert_includes osc.dig(:bind, :options), "Aroon"
    assert_includes osc.dig(:bind, :options), "LinReg slope"
    assert(%w[showDon showKAMA showLR].all? { |name| signals.any? { it[:name] == name } })
  end

  def test_peer_missing_from_the_store_contributes_no_rows
    syms = board(peers: %w[spy qqq]).data[:peers].map { it[:sym] }.uniq

    assert_equal %w[NVDA SPY], syms
  end

  def test_spec_is_a_vega_spec_for_the_ticker
    spec = board.spec

    assert_equal "https://vega.github.io/schema/vega/v6.json", spec[:$schema]
    assert_equal "NVDA", spec[:signals].find { it[:name] == "ticker" }[:value]
  end

  def test_html_embeds_the_spec_and_metadata
    html = board.html(generated_at: Time.utc(2026, 7, 1, 9, 30))

    assert_match(/<title>NVDA · NVIDIA Corp · Vega dashboard/, html)
    assert_includes html, "Generated 2026-07-01 09:30"
    assert_includes html, "1Y through 2026-06-30"
    refute_includes html, "{{"
  end

  def test_write_html_and_json
    Dir.mktmpdir do |dir|
      html = board.write(File.join(dir, "sub", "nvda.html"))
      json = board.write(File.join(dir, "nvda.json"))

      assert_match(/\A<!DOCTYPE html>/, File.read(html))
      assert_equal "NVDA", JSON.parse(File.read(json))["signals"].find { it["name"] == "ticker" }["value"]
    end
  end

  def test_default_filename
    assert_equal "nvda_dashboard.html", board.default_filename
  end

  def test_short_history_shows_dashes_instead_of_failing
    young = FakeMarket.rising("new", from: "2026-04-01", to: "2026-06-30")
    data  = Dashboard.new("new", market: young).data
    cells = data[:snapshot].to_h { [it[:k], it[:v]] }

    assert_equal "-", cells["SMA200"]
    assert_equal "-", cells["Beta 1Y"]
    assert(data[:prices].none? { it[:sma200] })
  end

  def test_refresh_reports_and_skips_failures
    stock = Class.new do
      def initialize(ticker:) = (raise IOError, "rate limited" if ticker == "bad")
    end
    err = StringIO.new

    assert_equal %w[ok], Dashboard.refresh(%w[ok bad], stock_class: stock, stderr: err)
    assert_match(/refresh of BAD skipped \(IOError\)/, err.string)
  end

  # ---- Dataset --------------------------------------------------------------

  def test_span_label
    assert_equal "1Y", Dataset.span_label(365)
    assert_equal "2Y", Dataset.span_label(730)
    assert_equal "3M", Dataset.span_label(90)
    assert_equal "400D", Dataset.span_label(400)
    assert_equal "45D", Dataset.span_label(45)
  end

  def test_align_pads_the_front
    assert_equal [nil, nil, 1, 2], Dataset.align([1, 2], 4)
    assert_equal [1, 2], Dataset.align([1, 2], 1)
  end

  def test_change_and_formatters_tolerate_nil
    assert_nil Dataset.change(10.0, nil)
    assert_in_delta 10.0, Dataset.change(11.0, 10.0)
    assert_equal "-", Dataset.pct(nil)
    assert_equal "+1.50%", Dataset.pct(1.5)
    assert_equal "1.23B", Dataset.human(1_234_000_000)
    assert_equal :bright, Dataset.tone(nil)
  end

  def test_max_drawdown
    bars = [100, 120, 90, 130].map { { c: it.to_f } }

    assert_in_delta(-25.0, Dataset.max_drawdown(bars))
  end

  # ---- Spec -----------------------------------------------------------------

  def test_preset_options_fit_the_window
    assert_equal %w[1M 3M 6M YTD 1Y], Spec.preset_options(365, "1Y", 120)
    assert_equal %w[1M 3M 6M 1Y], Spec.preset_options(365, "1Y", 3)
    assert_equal %w[1M 3M], Spec.preset_options(90, "3M", 200)
    assert_equal %w[1M 3M 6M YTD 1Y 400D], Spec.preset_options(400, "400D", 200)
  end

  def test_preset_expr_maps_each_button_to_a_start
    expr = Spec.preset_expr(%w[1M YTD 1Y])

    assert_includes expr, "preset === '1M' ? tExtent[1] - 30 * 864e5"
    assert_includes expr, "preset === 'YTD' ? utc(utcyear(tExtent[1]), 0, 1)"
    assert_match(/\A\[max\(tExtent\[0\], .* : tExtent\[0\]\), tExtent\[1\]\]\z/, expr)
  end

  def test_cell_size_shrinks_for_long_windows
    day = 8.64e7
    year = [{ t: 0 }, { t: 365 * day }]
    five = [{ t: 0 }, { t: 5 * 365 * day }]

    assert_equal Spec::CELL, Spec.cell_size(year)
    assert_operator Spec.cell_size(five), :<, Spec::CELL
    assert_operator Spec.cell_size(five), :>=, Spec::CELL_MIN
  end

  def test_month_label_switches_to_years_for_small_cells
    assert_includes Spec.month_label(22), "'%b %Y'"
    refute_includes Spec.month_label(8), "'%b'"
  end

  def test_relative_panel_highlights_the_ticker_signal
    assert_includes JSON.generate(board.spec), "datum.sym === ticker"
  end
end
