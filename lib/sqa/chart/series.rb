# frozen_string_literal: true

module SQA
  module Chart
    # Pure functions that turn sqa store rows into chart records.
    #
    # Store rows use sqa's column names (timestamp, open_price, ...); chart
    # records use short names (date, open, ...) so the Vega-Lite specs and
    # their tooltips stay readable. Rows are oldest-first, as the store
    # returns them.
    module Series
      module_function

      # Simple moving average, aligned with its input.
      #
      # @param values [Array<Numeric>]
      # @param period [Integer]
      # @return [Array<Float, nil>] nil until a full window is available
      def sma(values, period)
        sum = 0.0
        values.each_with_index.map do |value, index|
          sum += value
          sum -= values[index - period] if index >= period
          index >= period - 1 ? (sum / period).round(4) : nil
        end
      end

      # @param period [Integer]
      # @return [String] Field name (and legend label) for an SMA series
      def sma_label(period) = "SMA #{period}"

      # Converts store rows to chart records, adding one field per SMA period
      # and per indicator series (see {Indicators}).
      #
      # @param rows [Array<Hash>] Rows from SQA::Store::Market#prices
      # @param sma_periods [Array<Integer>]
      # @param indicators [Array<Indicators::Request>]
      # @return [Array<Hash>]
      def records(rows, sma_periods: [], indicators: [])
        averages = sma_periods.to_h { [sma_label(it), sma(rows.map { |row| row["close_price"] }, it)] }
        averages.merge!(Indicators.series(indicators, rows)) unless indicators.empty?

        rows.each_with_index.map do |row, index|
          record(row).merge(averages.transform_values { it[index] })
        end
      end

      # @param row [Hash] One SQA::Store::Market#prices row
      # @return [Hash] The row under chart field names
      def record(row)
        {
          "date"   => row["timestamp"],
          "open"   => row["open_price"],
          "high"   => row["high_price"],
          "low"    => row["low_price"],
          "close"  => row["close_price"],
          "volume" => row["volume"]
        }
      end

      # @param records [Array<Hash>]
      # @param date [Date, String] Inclusive lower bound
      # @return [Array<Hash>] Records on or after the date
      def since(records, date)
        cutoff = date.to_s
        records.select { it["date"] >= cutoff }
      end

      # Extra calendar days to fetch before the visible window so the
      # longest moving average (or indicator) is fully formed at the chart's
      # left edge. Trading days run ~252 per 365 calendar days, hence the
      # 1.5 factor.
      #
      # @param sma_periods [Array<Integer>]
      # @param indicators [Array<Indicators::Request>]
      # @return [Integer]
      def warmup_days(sma_periods, indicators = [])
        bars = (sma_periods + indicators.map(&:warmup)).max
        return 0 unless bars

        (bars * 1.5).ceil + 10
      end
    end
  end
end
