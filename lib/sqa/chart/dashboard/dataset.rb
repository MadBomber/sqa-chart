# frozen_string_literal: true

require "date"

module SQA
  module Chart
    class Dashboard
      # Everything the dashboard draws, gathered through the sqa gem: daily bars
      # from SQA::Store.market, indicators from sqa-tai (SQAI), fundamentals from
      # the stored company overview. Vega computes the rest (volume profile,
      # regression, density, drawdown, crosses) in the browser.
      #
      # Every series is oldest-first, as TA-Lib requires.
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

        # Price history as columns (oldest first), the shape sqa-tai takes.
        Columns = Data.define(:open, :high, :low, :close, :volume)

        # Single-series indicators: field name => sqa-tai call over the columns.
        SERIES = {
          sma20: ->(px) { SQAI.sma(px.close, period: 20) }, sma50: ->(px) { SQAI.sma(px.close, period: 50) },
          sma200: ->(px) { SQAI.sma(px.close, period: 200) },
          ema9: ->(px) { SQAI.ema(px.close, period: 9) }, ema21: ->(px) { SQAI.ema(px.close, period: 21) },
          sar: ->(px) { SQAI.sar(px.high, px.low) }, rsi: ->(px) { SQAI.rsi(px.close) },
          adx: ->(px) { SQAI.adx(px.high, px.low, px.close) }, pdi: ->(px) { SQAI.plus_di(px.high, px.low, px.close) },
          mdi: ->(px) { SQAI.minus_di(px.high, px.low, px.close) }, atr: ->(px) { SQAI.atr(px.high, px.low, px.close) },
          natr: ->(px) { SQAI.natr(px.high, px.low, px.close) }, cci: ->(px) { SQAI.cci(px.high, px.low, px.close, period: 20) },
          willr: ->(px) { SQAI.willr(px.high, px.low, px.close) },
          obv: ->(px) { SQAI.obv(px.close, px.volume) }, mfi: ->(px) { SQAI.mfi(px.high, px.low, px.close, px.volume) },
          vma20: ->(px) { SQAI.sma(px.volume, period: 20) },
          kama: ->(px) { SQAI.kama(px.close, period: 30) }, linreg: ->(px) { SQAI.linearreg(px.close, period: 20) },
          lrslope: ->(px) { SQAI.linearreg_slope(px.close, period: 20) }
        }.freeze

        # Multi-series indicators: the field names of the series each call returns, in order.
        MULTI_SERIES = {
          %i[bbU bbM bbL] => ->(px) { SQAI.bbands(px.close, period: 20) },
          %i[macd macdSig macdHist] => ->(px) { SQAI.macd(px.close) },
          %i[stochK stochD] => ->(px) { SQAI.stoch(px.high, px.low, px.close, fastk_period: 14) },
          %i[aroonD aroonU] => ->(px) { SQAI.aroon(px.high, px.low, period: 14) },
          %i[donU donM donL] => ->(px) { Indicators.donchian(px, 20) }
        }.freeze

        module_function

        # @param ticker [String] lowercase symbol
        # @param peers [Array<String>] lowercase comparison symbols
        # @param days [Integer] calendar days in the visible window
        # @param market [#prices, #last_price_date, #stock] sqa's market store
        # @return [Hash] every dataset the spec names, plus header metadata
        # @raise [SQA::Chart::Error] when the window holds too few bars
        def build(ticker, peers:, days:, market:)
          bars    = history(ticker, days, market)
          first   = first_visible(bars, days)
          visible = bars[first..]
          stock   = market.stock(ticker)
          ov      = overview(stock)
          {
            prices: visible.map { record(it) },
            patterns: patterns(bars, first),
            peers: peer_rows(ticker, visible, peers, market),
            snapshot: snapshot(visible, ov, benchmark_closes(visible, market), span_label(days)),
            ratings: ratings(ov),
            meta: meta(ticker, visible, stock, days)
          }
        end

        # @param stock [Hash, nil] the store's company record
        # @return [Hash] its company overview, or {} when there is none
        def overview(stock)
          stock.to_h["overview"] || {}
        end

        # Index of the first bar inside the window.
        #
        # @param bars [Array<Hash>]
        # @param days [Integer]
        # @return [Integer]
        # @raise [SQA::Chart::Error] when fewer than two bars are visible
        def first_visible(bars, days)
          cutoff = (Date.parse(bars.last[:date]) - days).to_s
          first  = bars.index { it[:date] >= cutoff }
          raise Error, "need at least two trading days in the last #{days} days" if bars.size - first < 2

          first
        end

        # Store rows plus every indicator, aligned to the rows (oldest first).
        def history(ticker, days, market)
          last = last_date(ticker, market)
          enrich(market.prices(ticker, from: last - days - WARMUP_DAYS, to: last).map { bar(it) })
        end

        # @return [Date] the ticker's latest stored bar
        # @raise [SQA::Chart::Error] when the store holds none
        def last_date(ticker, market)
          latest = market.last_price_date(ticker)
          raise Error, "no price history for #{ticker.upcase} in the sqa market store" unless latest

          Date.parse(latest)
        end

        # Adds indicators, rolling figures and Heikin-Ashi values to each bar.
        #
        # @param bars [Array<Hash>] oldest first
        # @return [Array<Hash>] the same bars
        def enrich(bars)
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
        def align(values, size) = Array.new([size - values.size, 0].max) + values

        # Runs one sqa-tai call. A history shorter than the indicator's period
        # makes TA-Lib refuse; the series is then left empty (all nil once aligned).
        #
        # @param width [Integer] number of series the call returns (1 for a plain Array)
        # @return [Array]
        def indicator(width = 1)
          yield
        rescue SQA::TAI::Error, ArgumentError
          width == 1 ? [] : Array.new(width) { [] }
        end

        # @param px [Columns]
        # @return [Hash{Symbol => Array}] every indicator series, each still missing its warm-up
        def indicator_series(px)
          single = SERIES.transform_values { |call| indicator { call.call(px) } }
          multi  = MULTI_SERIES.flat_map { |names, call| names.zip(indicator(names.size) { call.call(px) }) }
          single.merge(multi.to_h)
        end

        # @param bars [Array<Hash>]
        # @return [Columns]
        def columns(bars)
          Columns.new(open: column(bars, :o), high: column(bars, :h), low: column(bars, :l),
                      close: column(bars, :c), volume: column(bars, :v))
        end

        def column(bars, key) = bars.map { it[key] }

        def add_indicators(bars)
          size = bars.size
          indicator_series(columns(bars)).each { |name, values| set_field(bars, name, align(values, size)) }
        end

        # Stores values[i] as bars[i][name].
        def set_field(bars, name, values) = bars.each_with_index { |bar, i| bar[name] = values[i] }

        # 52-week range, daily return, relative volume.
        def add_rolling(bars)
          bars.each_with_index do |bar, i|
            range52!(bar, bars[[0, i - TRADING_YEAR + 1].max..i])
            daily!(bar, i.zero? ? nil : bars[i - 1])
          end
        end

        # Adds the 52-week high and low and the bar's position between them.
        #
        # @param span [Array<Hash>] the trailing trading year, ending with bar
        def range52!(bar, span)
          high = span.map { it[:h] }.max
          low  = span.map { it[:l] }.min
          bar.merge!(hi52: high, lo52: low, pos52: range_position(bar[:c], low, high))
        end

        # Adds the daily return (percent) and volume relative to its 20-day average.
        def daily!(bar, prev)
          average = bar[:vma20]
          bar.merge!(ret: prev && (((bar[:c] / prev[:c]) - 1) * 100),
                     rvol: average&.positive? ? bar[:v] / average : nil)
        end

        # @return [Float] where value sits between low (0) and high (100); 50 for a flat range
        def range_position(value, low, high) = high > low ? (value - low) / (high - low) * 100 : 50.0

        # Heikin-Ashi bars are recursive (each open uses the previous HA bar), which
        # Vega's window transforms cannot express, so they are built here.
        def add_heikin_ashi(bars)
          bars.reduce(nil) { |prev, bar| heikin_ashi!(bar, prev) }
        end

        # Adds :haO, :haH, :haL, :haC to one bar from the bar and the previous one.
        #
        # @param bar [Hash] a bar with :o, :h, :l, :c
        # @param prev [Hash, nil] the previous bar, already given its Heikin-Ashi values
        # @return [Hash] the bar
        def heikin_ashi!(bar, prev)
          close = (bar[:o] + bar[:h] + bar[:l] + bar[:c]) / 4
          open  = prev ? (prev[:haO] + prev[:haC]) / 2 : (bar[:o] + bar[:c]) / 2
          bar.merge!(haO: open, haC: close, haH: [bar[:h], open, close].max, haL: [bar[:l], open, close].min)
        end

        # @return [Hash] one chart row; numbers rounded to keep the page small
        def record(bar)
          row = bar.transform_values { it.is_a?(Float) ? round(it) : it }
          row.merge(t: epoch_ms(bar[:date]))
        end

        def round(value)
          if value.nan? || value.infinite?
            nil
          else
            value.round(value.abs >= 1000 ? 0 : 4)
          end
        end

        # UTC midnight in epoch milliseconds, for Vega's utc time scales.
        def epoch_ms(date)
          d = Date.parse(date)
          Time.utc(d.year, d.month, d.day).to_i * 1000
        end

        def patterns(bars, first)
          px = columns(bars)
          PATTERNS.flat_map do |method, name|
            hits = indicator { SQAI.public_send(method, px.open, px.high, px.low, px.close) }
            pattern_hits(bars, first, align(hits, bars.size), name)
          end
        end

        # @return [Array<Hash>] markers for the visible bars where TA-Lib signaled
        def pattern_hits(bars, first, hits, name)
          (first...bars.size).filter_map { |i| pattern_hit(bars[i], hits[i], name) }
        end

        # @return [Hash, nil] a pattern marker, or nil when TA-Lib saw no pattern
        def pattern_hit(bar, signal, name)
          signal = signal.to_i
          return if signal.zero?

          { t: epoch_ms(bar[:date]), date: bar[:date], name: name, dir: signal.positive? ? 1 : -1,
            price: signal.positive? ? bar[:l] : bar[:h] }
        end

        # Closing prices of the ticker and each peer over the window. A peer the
        # store does not hold simply contributes no rows.
        def peer_rows(ticker, visible, peers, market)
          from = visible.first[:date]
          to   = visible.last[:date]
          ([ticker] + peers).uniq.flat_map { |sym| peer_closes(market.prices(sym, from: from, to: to), sym.upcase) }
        end

        # @return [Array<Hash>] {t, sym, c} rows for one symbol
        def peer_closes(rows, sym)
          rows.map { |row| { t: epoch_ms(row["timestamp"]), sym: sym, c: row["close_price"].to_f.round(4) } }
        end

        def meta(ticker, visible, stock, days)
          last  = visible.last
          price = last[:c]
          prev  = visible[-2][:c]
          ov    = overview(stock)
          { ticker: ticker.upcase, name: stock&.fetch("name", nil) || ticker.upcase,
            exchange: ov["exchange"] || stock&.fetch("exchange", nil),
            sector: ov["sector"]&.capitalize, industry: ov["industry"]&.capitalize,
            last: price.round(2), change: (price - prev).round(2), changePct: (((price / prev) - 1) * 100).round(2),
            asOf: last[:date], fundamentalsAsOf: ov["latest_quarter"], days: days, span: span_label(days) }
        end

        # @param days [Integer]
        # @return [String] "1Y", "2Y", "6M", or "90D"
        def span_label(days)
          return "#{days / 365}Y" if (days % 365).zero?
          return "#{days / 30}M" if (days % 30).zero? && days < 365

          "#{days}D"
        end
      end
    end
  end
end
