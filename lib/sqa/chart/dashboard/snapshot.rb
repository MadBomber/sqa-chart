# frozen_string_literal: true

module SQA
  module Chart
    class Dashboard
      # The snapshot grid: technical and performance figures computed from the
      # bars, fundamentals read from the company overview sqa stores. Any
      # figure the data cannot support (short history, no overview) shows "-".
      module Dataset
        PERF_DAYS = { "Perf Week" => 5, "Perf Month" => 21, "Perf Quarter" => 63,
                      "Perf Half Y" => 126, "Perf Year" => 251 }.freeze

        RATINGS = [["Strong Buy", "strong_buy"], ["Buy", "buy"], ["Hold", "hold"],
                   ["Sell", "sell"], ["Strong Sell", "strong_sell"]].freeze

        # Benchmark for beta.
        BENCHMARK = "spy"

        module_function

        # @param visible [Array<Hash>] the window's bars
        # @param overview [Hash] the stored company overview ({} when none)
        # @param bench [Hash{String => Float}] benchmark closes by date, for beta
        # @param span [String] window label, e.g. "1Y"
        # @return [Array<Hash>] {col, row, k, v, tone} cells, two columns
        def snapshot(visible, overview, bench, span)
          left  = price_rows(visible) + indicator_rows(visible.last) + risk_rows(visible, beta(visible, bench), span)
          right = performance(visible) + fundamentals(overview, visible.last[:c])
          grid_cells(left, 0) + grid_cells(right, 1)
        end

        # @param rows [Array<Array(String, String, Symbol)>] label, value, tone
        # @param col [Integer] grid column
        # @return [Array<Hash>]
        def grid_cells(rows, col)
          rows.each_with_index.map { |(label, value, tone), row| { col: col, row: row, k: label, v: value, tone: tone.to_s } }
        end

        # Price, change, volume, and the 52-week range.
        def price_rows(visible)
          last  = visible.last
          price = last[:c]
          daily = change(price, visible[-2][:c])
          [
            ["Price", money(price), :bright],
            ["Change", pct(daily), tone(daily)],
            ["Volume", human(last[:v]), :bright],
            ["Avg Volume", human(last[:vma20]), :bright],
            ["Rel Volume", num(last[:rvol]), last[:rvol].to_f >= 1.5 ? :warn : :bright],
            ["52W High", "#{money(last[:hi52])}  #{pct(change(price, last[:hi52]))}", :down],
            ["52W Low", "#{money(last[:lo52])}  #{pct(change(price, last[:lo52]))}", :up]
          ]
        end

        # Price against its moving averages, RSI, and ATR on the last bar.
        def indicator_rows(last)
          atr = last[:atr] ? format("%<atr>.2f  (%<natr>.1f%%)", atr: last[:atr], natr: last[:natr]) : "-"
          %i[sma20 sma50 sma200].map { versus(last, it) } +
            [["RSI (14)", num(last[:rsi], "%.1f"), rsi_tone(last[:rsi])], ["ATR (14)", atr, :bright]]
        end

        # Volatility, beta, and maximum drawdown over the window.
        def risk_rows(visible, beta, span)
          [
            ["Volatility", unsigned_pct(volatility(visible.last(20))), :bright],
            ["Beta #{span}", num(beta), :bright],
            ["Max DD #{span}", pct(max_drawdown(visible)), :down]
          ]
        end

        # @return [Array] the "SMA50  +3.20%" row: price relative to a moving average
        def versus(bar, key)
          diff = change(bar[:c], bar[key])
          [key.to_s.upcase, pct(diff), tone(diff)]
        end

        # Performance over the trailing periods the window covers, plus YTD.
        def performance(visible)
          perf = PERF_DAYS.filter_map { |label, n| perf_row(visible, label, n) if n < visible.size }
          perf.insert([perf.size, 4].min, ytd_row(visible))
        end

        # Change over the last n trading days.
        def perf_row(visible, label, n)
          diff = change(visible.last[:c], visible[-1 - n][:c])
          [label, pct(diff), tone(diff)]
        end

        # Change since the first bar of the last bar's year.
        def ytd_row(visible)
          last = visible.last
          ytd  = visible.find { it[:date] >= "#{last[:date][0, 4]}-01-01" }
          diff = change(last[:c], ytd[:c])
          ["Perf YTD", pct(diff), tone(diff)]
        end

        def fundamentals(ov, price)
          target = ov["analyst_target_price"]
          [
            ["Market Cap", ov["market_capitalization"] ? "$#{human(ov["market_capitalization"])}" : "-", :bright],
            ["P/E", num(ov["pe_ratio"]), :bright],
            ["Forward P/E", num(ov["forward_pe"]), :bright],
            ["PEG", num(ov["peg_ratio"]), :bright],
            ["P/S", num(ov["price_to_sales_ratio_ttm"]), :bright],
            ["Profit Margin", ratio_pct(ov["profit_margin"]), :up],
            ["ROE", ratio_pct(ov["return_on_equity_ttm"]), :up],
            ["EPS (ttm)", num(ov["eps"]), :bright],
            ["Target Price", target ? "#{money(target)}  #{pct(change(target, price))}" : "-", target && target > price ? :up : :down]
          ]
        end

        def ratings(ov)
          RATINGS.each_with_index.map do |(label, key), order|
            { rating: label, n: ov["analyst_rating_#{key}"].to_i, order: order }
          end
        end

        # Percent change from base to value, or nil when either is missing.
        def change(value, base) = value && base&.nonzero? ? ((value / base) - 1) * 100 : nil

        # Annualized standard deviation of daily returns, in percent.
        def volatility(bars)
          rets = bars.filter_map { it[:ret] }
          n = rets.size
          return nil if n < 2

          mean = rets.sum / n
          Math.sqrt(rets.sum { (it - mean)**2 } / (n - 1)) * Math.sqrt(TRADING_YEAR)
        end

        def max_drawdown(bars)
          peak = -Float::INFINITY
          bars.map do |bar|
            peak = [peak, bar[:c]].max
            ((bar[:c] / peak) - 1) * 100
          end.min
        end

        # @return [Hash{String => Float}] the benchmark's closes over the window, by date
        def benchmark_closes(visible, market)
          market.prices(BENCHMARK, from: visible.first[:date], to: visible.last[:date])
                .to_h { [it["timestamp"], it["close_price"].to_f] }
        end

        # Covariance of daily returns with the benchmark's over the window, divided
        # by the benchmark's variance (1.0 for the benchmark itself); nil when the
        # store holds too little benchmark history to tell.
        def beta(visible, bench)
          pairs = return_pairs(visible, bench)
          return nil if pairs.size < 10

          variance = covariance(pairs.map { [it[1], it[1]] })
          variance.zero? ? nil : covariance(pairs) / variance
        end

        # @return [Array<Array(Float, Float)>] same-day returns of the bars and the benchmark
        def return_pairs(visible, bench)
          visible.each_cons(2).filter_map do |a, b|
            next unless bench[a[:date]] && bench[b[:date]]

            [(b[:c] / a[:c]) - 1, (bench[b[:date]] / bench[a[:date]]) - 1]
          end
        end

        def covariance(pairs)
          n = pairs.size.to_f
          xs, ys = pairs.transpose
          mx = xs.sum / n
          my = ys.sum / n
          xs.zip(ys).sum { |xi, yi| (xi - mx) * (yi - my) } / (n - 1)
        end

        def tone(value)
          return :bright unless value

          value.positive? ? :up : :down
        end

        def rsi_tone(rsi)
          return :bright unless rsi
          return :down if rsi >= 70
          return :up if rsi <= 30

          :bright
        end

        def money(value) = num(value)
        def num(value, fmt = "%.2f") = value ? format(fmt, value) : "-"

        def pct(value) = value ? format("%+.2f%%", value) : "-"
        def unsigned_pct(value) = value ? format("%.2f%%", value) : "-"
        def ratio_pct(value) = value ? unsigned_pct(value * 100) : "-"

        def human(value)
          return "-" unless value

          units = [[1e12, "T"], [1e9, "B"], [1e6, "M"], [1e3, "K"]]
          scale, suffix = units.find { |s, _| value.abs >= s }
          scale ? format("%<n>.2f%<unit>s", n: value / scale, unit: suffix) : value.round.to_s
        end
      end
    end
  end
end
