# frozen_string_literal: true

module Dashboard
  # The snapshot grid: technical and performance figures computed from the
  # bars, fundamentals read from the company overview sqa stores.
  module Dataset
    PERF_DAYS = { "Perf Week" => 5, "Perf Month" => 21, "Perf Quarter" => 63,
                  "Perf Half Y" => 126, "Perf Year" => 251 }.freeze

    RATINGS = [["Strong Buy", "strong_buy"], ["Buy", "buy"], ["Hold", "hold"],
               ["Sell", "sell"], ["Strong Sell", "strong_sell"]].freeze

    module_function

    # @return [Array<Hash>] {col, row, k, v, tone} cells, two columns
    def snapshot(visible, bars, stock, market, ticker)
      left  = technicals(visible, market, ticker)
      right = performance(visible) + fundamentals(stock, visible.last[:c])
      [left, right].each_with_index.flat_map do |cells, col|
        cells.each_with_index.map { |(k, v, tone), row| { col: col, row: row, k: k, v: v, tone: tone.to_s } }
      end
    end

    def technicals(visible, market, ticker)
      last = visible.last
      [
        ["Price", money(last[:c]), :bright],
        ["Change", pct((last[:c] / visible[-2][:c] - 1) * 100), tone((last[:c] / visible[-2][:c]) - 1)],
        ["Volume", human(last[:v]), :bright],
        ["Avg Volume", human(last[:vma20]), :bright],
        ["Rel Volume", format("%.2f", last[:rvol]), last[:rvol] >= 1.5 ? :warn : :bright],
        ["52W High", "#{money(last[:hi52])}  #{pct((last[:c] / last[:hi52] - 1) * 100)}", :down],
        ["52W Low", "#{money(last[:lo52])}  #{pct((last[:c] / last[:lo52] - 1) * 100)}", :up],
        ["SMA20", pct((last[:c] / last[:sma20] - 1) * 100), tone(last[:c] - last[:sma20])],
        ["SMA50", pct((last[:c] / last[:sma50] - 1) * 100), tone(last[:c] - last[:sma50])],
        ["SMA200", pct((last[:c] / last[:sma200] - 1) * 100), tone(last[:c] - last[:sma200])],
        ["RSI (14)", format("%.1f", last[:rsi]), rsi_tone(last[:rsi])],
        ["ATR (14)", format("%.2f  (%.1f%%)", last[:atr], last[:natr]), :bright],
        ["Volatility", pct(volatility(visible.last(20)), sign: false), :bright],
        ["Beta 1Y", format("%.2f", beta(visible, market, ticker)), :bright],
        ["Max DD 1Y", pct(max_drawdown(visible)), :down]
      ]
    end

    def performance(visible)
      ytd = visible.find { it[:date] >= "#{visible.last[:date][0, 4]}-01-01" }
      perf = PERF_DAYS.map do |label, n|
        base = visible[[visible.size - 1 - n, 0].max][:c]
        change = (visible.last[:c] / base - 1) * 100
        [label, pct(change), tone(change)]
      end
      ytd_change = (visible.last[:c] / ytd[:c] - 1) * 100
      perf.insert(4, ["Perf YTD", pct(ytd_change), tone(ytd_change)])
    end

    def fundamentals(stock, price)
      ov = stock&.fetch("overview", nil) || {}
      target = ov["analyst_target_price"]
      [
        ["Market Cap", ov["market_capitalization"] ? "$#{human(ov["market_capitalization"])}" : "-", :bright],
        ["P/E", num(ov["pe_ratio"]), :bright],
        ["Forward P/E", num(ov["forward_pe"]), :bright],
        ["PEG", num(ov["peg_ratio"]), :bright],
        ["P/S", num(ov["price_to_sales_ratio_ttm"]), :bright],
        ["Profit Margin", ov["profit_margin"] ? pct(ov["profit_margin"] * 100, sign: false) : "-", :up],
        ["ROE", ov["return_on_equity_ttm"] ? pct(ov["return_on_equity_ttm"] * 100, sign: false) : "-", :up],
        ["EPS (ttm)", num(ov["eps"]), :bright],
        ["Target Price", target ? "#{money(target)}  #{pct((target / price - 1) * 100)}" : "-", target && target > price ? :up : :down]
      ]
    end

    def ratings(stock)
      ov = stock&.fetch("overview", nil) || {}
      RATINGS.each_with_index.map do |(label, key), order|
        { rating: label, n: ov["analyst_rating_#{key}"].to_i, order: order }
      end
    end

    # Annualized standard deviation of daily returns, in percent.
    def volatility(bars)
      rets = bars.filter_map { it[:ret] }
      mean = rets.sum / rets.size
      Math.sqrt(rets.sum { (it - mean)**2 } / (rets.size - 1)) * Math.sqrt(TRADING_YEAR)
    end

    def max_drawdown(bars)
      peak = -Float::INFINITY
      bars.map { peak = [peak, it[:c]].max; (it[:c] / peak - 1) * 100 }.min
    end

    # Covariance of daily returns with SPY over the window, divided by SPY's variance.
    def beta(visible, market, ticker)
      return 1.0 if ticker.casecmp?("spy")

      spy = market.prices("spy", from: visible.first[:date], to: visible.last[:date]).to_h { [it["timestamp"], it["close_price"]] }
      pairs = visible.each_cons(2).filter_map do |a, b|
        next unless spy[a[:date]] && spy[b[:date]]

        [b[:c] / a[:c] - 1, spy[b[:date]] / spy[a[:date]] - 1]
      end
      covariance(pairs) / covariance(pairs.map { [it[1], it[1]] })
    end

    def covariance(pairs)
      mx = pairs.sum { it[0] } / pairs.size
      my = pairs.sum { it[1] } / pairs.size
      pairs.sum { (it[0] - mx) * (it[1] - my) } / (pairs.size - 1)
    end

    def tone(value) = value.positive? ? :up : :down
    def rsi_tone(rsi) = if rsi >= 70 then :down elsif rsi <= 30 then :up else :bright end
    def money(value) = format("%.2f", value)
    def num(value) = value ? format("%.2f", value) : "-"
    def pct(value, sign: true) = format(sign ? "%+.2f%%" : "%.2f%%", value)

    def human(value)
      return "-" unless value

      units = [[1e12, "T"], [1e9, "B"], [1e6, "M"], [1e3, "K"]]
      scale, suffix = units.find { |s, _| value.abs >= s }
      scale ? format("%.2f%s", value / scale, suffix) : value.round.to_s
    end
  end
end
