# frozen_string_literal: true

require "test_helper"

class SeriesTest < Minitest::Test
  Series = SQA::Chart::Series

  def test_sma_is_nil_until_window_fills
    assert_equal [nil, nil, 2.0, 3.0, 4.0], Series.sma([1, 2, 3, 4, 5], 3)
  end

  def test_sma_period_one_is_identity
    assert_equal [1.0, 2.0], Series.sma([1, 2], 1)
  end

  def test_records_rename_columns_and_add_sma_fields
    rows = [
      { "timestamp" => "2026-01-02", "open_price" => 1, "high_price" => 2, "low_price" => 0.5,
        "close_price" => 1.5, "adj_close_price" => 1.5, "volume" => 10 },
      { "timestamp" => "2026-01-05", "open_price" => 2, "high_price" => 3, "low_price" => 1.5,
        "close_price" => 2.5, "adj_close_price" => 2.5, "volume" => 20 }
    ]

    records = Series.records(rows, sma_periods: [2])

    assert_equal({ "date" => "2026-01-02", "open" => 1, "high" => 2, "low" => 0.5,
                   "close" => 1.5, "volume" => 10, "SMA 2" => nil }, records.first)
    assert_in_delta 2.0, records.last["SMA 2"]
  end

  def test_since_keeps_inclusive_lower_bound
    records = [{ "date" => "2026-01-01" }, { "date" => "2026-01-02" }, { "date" => "2026-01-03" }]

    assert_equal(%w[2026-01-02 2026-01-03], Series.since(records, Date.new(2026, 1, 2)).map { it["date"] })
  end

  def test_warmup_days
    assert_equal 0, Series.warmup_days([])
    assert_equal 85, Series.warmup_days([20, 50])
  end
end
