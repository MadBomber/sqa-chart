# frozen_string_literal: true

require "date"

module Dashboard
  # Everything the dashboard draws, gathered through the sqa gem: daily bars
  # from SQA::Store.market, indicators from sqa-tai (SQAI), fundamentals from
  # the stored company overview. Vega computes the rest (volume profile,
  # regression, density, drawdown, crosses) in the browser.
  module Dataset
    # Calendar days fetched before the window: SMA 200 and the 52-week range
    # both need about a year of history behind the first visible bar.
    WARMUP_DAYS = 420
    TRADING_YEAR = 252

    # TA-Lib candlestick patterns worth marking, with display names.
    PATTERNS = {
      cdl_engulfing: "Engulfing", cdl_hammer: "Hammer", cdl_invertedhammer: "Inverted Hammer",
      cdl_shootingstar: "Shooting Star", cdl_hangingman: "Hanging Man",
      cdl_morningstar: "Morning Star", cdl_eveningstar: "Evening Star",
      cdl_piercing: "Piercing Line", cdl_darkcloudcover: "Dark Cloud Cover",
      cdl_3whitesoldiers: "Three White Soldiers", cdl_3blackcrows: "Three Black Crows",
      cdl_3outside: "Three Outside", cdl_abandonedbaby: "Abandoned Baby", cdl_kicking: "Kicking"
    }.freeze

    module_function

    # @return [Hash] every dataset the spec names, plus header metadata
    def build(ticker, peers:, days: 365, market: SQA::Store.market)
      bars    = history(ticker, days, market)
      first   = bars.index { it[:date] >= (Date.parse(bars.last[:date]) - days).to_s }
      visible = bars[first..]
      {
        prices: visible.map { record(it) },
        patterns: patterns(bars, first),
        peers: peer_rows(ticker, visible, peers, market),
        snapshot: snapshot(visible, bars, market.stock(ticker), market, ticker),
        ratings: ratings(market.stock(ticker)),
        meta: meta(ticker, visible, market.stock(ticker))
      }
    end

    # Store rows plus every indicator, aligned to the rows (oldest first).
    def history(ticker, days, market)
      last = Date.parse(market.last_price_date(ticker) || raise(ArgumentError, "no prices for #{ticker}"))
      rows = market.prices(ticker, from: last - days - WARMUP_DAYS, to: last)
      bars = rows.map { bar(it) }
      add_indicators(bars)
      add_rolling(bars)
      add_heikin_ashi(bars)
      bars
    end

    def bar(row)
      { date: row["timestamp"], o: row["open_price"].to_f, h: row["high_price"].to_f,
        l: row["low_price"].to_f, c: row["close_price"].to_f, v: row["volume"].to_f }
    end

    # sqa-tai drops each indicator's warm-up period; pad the front with nils
    # so index i of every series lines up with bar i.
    def align(values, size) = Array.new(size - values.size) + values

    def indicator_series(h, l, c, v)
      bb = SQAI.bbands(c, period: 20)
      macd = SQAI.macd(c)
      stoch = SQAI.stoch(h, l, c, fastk_period: 14)
      {
        sma20: SQAI.sma(c, period: 20), sma50: SQAI.sma(c, period: 50), sma200: SQAI.sma(c, period: 200),
        ema9: SQAI.ema(c, period: 9), ema21: SQAI.ema(c, period: 21),
        bbU: bb[0], bbM: bb[1], bbL: bb[2], sar: SQAI.sar(h, l),
        rsi: SQAI.rsi(c), macd: macd[0], macdSig: macd[1], macdHist: macd[2],
        stochK: stoch[0], stochD: stoch[1], adx: SQAI.adx(h, l, c),
        pdi: SQAI.plus_di(h, l, c), mdi: SQAI.minus_di(h, l, c),
        atr: SQAI.atr(h, l, c), natr: SQAI.natr(h, l, c), obv: SQAI.obv(c, v),
        mfi: SQAI.mfi(h, l, c, v), cci: SQAI.cci(h, l, c, period: 20), willr: SQAI.willr(h, l, c),
        vma20: SQAI.sma(v, period: 20)
      }
    end

    def add_indicators(bars)
      cols = %i[h l c v].map { |k| bars.map { it[k] } }
      indicator_series(*cols).each do |name, values|
        align(values, bars.size).each_with_index { |value, i| bars[i][name] = value }
      end
    end

    # 52-week range, daily return, relative volume.
    def add_rolling(bars)
      bars.each_with_index do |b, i|
        span = bars[[0, i - TRADING_YEAR + 1].max..i]
        b[:hi52] = span.map { it[:h] }.max
        b[:lo52] = span.map { it[:l] }.min
        b[:pos52] = (b[:c] - b[:lo52]) / (b[:hi52] - b[:lo52]) * 100
        b[:ret] = i.zero? ? nil : (b[:c] / bars[i - 1][:c] - 1) * 100
        b[:rvol] = b[:vma20] ? b[:v] / b[:vma20] : nil
      end
    end

    # Heikin-Ashi bars are recursive (each open uses the previous HA bar), which
    # Vega's window transforms cannot express, so they are built here.
    def add_heikin_ashi(bars)
      bars.each_with_index do |b, i|
        b[:haC] = (b[:o] + b[:h] + b[:l] + b[:c]) / 4
        b[:haO] = i.zero? ? (b[:o] + b[:c]) / 2 : (bars[i - 1][:haO] + bars[i - 1][:haC]) / 2
        b[:haH] = [b[:h], b[:haO], b[:haC]].max
        b[:haL] = [b[:l], b[:haO], b[:haC]].min
      end
    end

    # @return [Hash] one chart row; numbers rounded to keep the page small
    def record(bar)
      row = bar.transform_values { it.is_a?(Float) ? round(it) : it }
      row.merge(t: epoch_ms(bar[:date]))
    end

    def round(value) = value.nan? || value.infinite? ? nil : value.round(value.abs >= 1000 ? 0 : 4)

    # UTC midnight in epoch milliseconds, for Vega's utc time scales.
    def epoch_ms(date)
      d = Date.parse(date)
      Time.utc(d.year, d.month, d.day).to_i * 1000
    end

    def patterns(bars, first)
      cols = %i[o h l c].map { |k| bars.map { it[k] } }
      PATTERNS.flat_map do |method, name|
        hits = align(SQAI.public_send(method, *cols), bars.size)
        (first...bars.size).filter_map do |i|
          signal = hits[i].to_i
          next if signal.zero?

          b = bars[i]
          { t: epoch_ms(b[:date]), date: b[:date], name: name, dir: signal.positive? ? 1 : -1,
            price: signal.positive? ? b[:l] : b[:h] }
        end
      end
    end

    def peer_rows(ticker, visible, peers, market)
      from = visible.first[:date]
      ([ticker] + peers).flat_map do |sym|
        market.prices(sym, from: from, to: visible.last[:date]).map do |row|
          { t: epoch_ms(row["timestamp"]), sym: sym.upcase, c: row["close_price"].to_f.round(4) }
        end
      end
    end

    def meta(ticker, visible, stock)
      last, prev = visible.last, visible[-2]
      { ticker: ticker.upcase, name: stock&.fetch("name", nil) || ticker.upcase,
        exchange: stock&.dig("overview", "exchange") || stock&.fetch("exchange", nil),
        sector: stock&.dig("overview", "sector")&.capitalize, industry: stock&.dig("overview", "industry")&.capitalize,
        last: last[:c].round(2), change: (last[:c] - prev[:c]).round(2), changePct: ((last[:c] / prev[:c] - 1) * 100).round(2),
        asOf: last[:date], fundamentalsAsOf: stock&.dig("overview", "latest_quarter") }
    end
  end
end

require_relative "snapshot"
