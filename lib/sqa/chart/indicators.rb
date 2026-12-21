# frozen_string_literal: true

module SQA
  module Chart
    # Technical indicators a {PriceChart} can draw, computed with sqa-tai
    # (SQAI) over the stored bars. An overlay is drawn over the price
    # (Bollinger Bands, Donchian channels, moving averages); :points is drawn as dots over the
    # price (Parabolic SAR); a panel gets its own strip below the price, with
    # reference levels where the indicator has customary ones.
    #
    # Each requested indicator is a name, optionally with a period:
    # "rsi" uses the default period, "rsi_21" (or "rsi:21") another one.
    module Indicators
      # Price history as columns (oldest first), the shape sqa-tai takes.
      Columns = Data.define(:open, :high, :low, :close, :volume)

      # One catalog entry. `outputs` names the series the call returns (one
      # for a plain Array); `call` takes the Columns and the period.
      Kind = Data.define(:title, :period, :place, :outputs, :levels, :range, :histogram, :call) do
        def initialize(title:, call:, period: nil, place: :panel, outputs: [nil], levels: [], range: nil,
                       histogram: nil)
          super
        end
      end

      CATALOG = {
        "bbands" => Kind.new(title: "BB", period: 20, place: :overlay, outputs: %w[upper middle lower],
                             call: ->(px, n) { SQAI.bbands(px.close, period: n) }),
        "ema"    => Kind.new(title: "EMA", period: 21, place: :overlay, call: ->(px, n) { SQAI.ema(px.close, period: n) }),
        "kama"   => Kind.new(title: "KAMA", period: 30, place: :overlay,
                             call: ->(px, n) { SQAI.kama(px.close, period: n) }),
        "donchian" => Kind.new(title: "Donchian", period: 20, place: :overlay, outputs: %w[upper middle lower],
                               call: ->(px, n) { Indicators.donchian(px, n) }),
        "linearreg" => Kind.new(title: "LinReg", period: 20, place: :overlay,
                                call: ->(px, n) { SQAI.linearreg(px.close, period: n) }),
        "sar"    => Kind.new(title: "SAR", place: :points, call: ->(px, _) { SQAI.sar(px.high, px.low) }),
        "linearreg_slope" => Kind.new(title: "LinReg slope", period: 20, levels: [0],
                                      call: ->(px, n) { SQAI.linearreg_slope(px.close, period: n) }),
        "rsi"    => Kind.new(title: "RSI", period: 14, levels: [30, 70], range: [0, 100],
                             call: ->(px, n) { SQAI.rsi(px.close, period: n) }),
        "macd"   => Kind.new(title: "MACD", outputs: %w[line signal histogram], levels: [0], histogram: "histogram",
                             call: ->(px, _) { SQAI.macd(px.close) }),
        "stoch"  => Kind.new(title: "Stoch", period: 14, outputs: %w[%K %D], levels: [20, 80], range: [0, 100],
                             call: ->(px, n) { SQAI.stoch(px.high, px.low, px.close, fastk_period: n) }),
        "adx"    => Kind.new(title: "ADX", period: 14, outputs: %w[ADX +DI -DI], levels: [25],
                             call: ->(px, n) { Indicators.directional(px, n) }),
        "atr"    => Kind.new(title: "ATR", period: 14, call: ->(px, n) { SQAI.atr(px.high, px.low, px.close, period: n) }),
        "obv"    => Kind.new(title: "OBV", call: ->(px, _) { SQAI.obv(px.close, px.volume) }),
        "cci"    => Kind.new(title: "CCI", period: 20, levels: [-100, 100],
                             call: ->(px, n) { SQAI.cci(px.high, px.low, px.close, period: n) }),
        "willr"  => Kind.new(title: "Williams %R", period: 14, levels: [-80, -20], range: [-100, 0],
                             call: ->(px, n) { SQAI.willr(px.high, px.low, px.close, period: n) }),
        "mfi"    => Kind.new(title: "MFI", period: 14, levels: [20, 80], range: [0, 100],
                             call: ->(px, n) { SQAI.mfi(px.high, px.low, px.close, px.volume, period: n) }),
        "aroon"  => Kind.new(title: "Aroon", period: 14, outputs: %w[down up], levels: [30, 70], range: [0, 100],
                             call: ->(px, n) { SQAI.aroon(px.high, px.low, period: n) })
      }.freeze

      # A name and an optional trailing period: "rsi", "rsi_21", "linearreg_slope:10".
      PERIOD_SUFFIX = /\A(.+?)(?:[_:](\d+))?\z/

      # A requested indicator: its catalog entry and the period to use.
      Request = Data.define(:name, :kind, :period) do
        # @return [String] the indicator with its period, e.g. "RSI 14"
        def label = [kind.title, period].compact.join(" ")

        # @return [Array<String>] one record field (and legend label) per output series
        def fields = kind.outputs.map { it.nil? || it == kind.title ? label : "#{label} #{it}" }

        # @return [Symbol] :overlay, :points or :panel
        def place = kind.place

        # @return [Integer] bars the indicator needs before its first value
        def warmup = name == "macd" ? 35 : (period || 2) * 2
      end

      module_function

      # @param names [Array<String>, String] e.g. %w[rsi macd bbands_10], or "rsi,macd"
      # @return [Array<Request>]
      # @raise [SQA::Chart::Error] for a name not in CATALOG
      def parse(names)
        list = names.is_a?(String) ? names.split(",") : Array(names)
        list.map(&:to_s).map(&:strip).reject(&:empty?).map { request(it) }.uniq
      end

      # @param text [String] "rsi", "rsi_21" or "rsi:21"
      # @return [Request]
      def request(text)
        name, period = text.downcase.match(PERIOD_SUFFIX).captures
        kind = CATALOG.fetch(name) do
          raise Error, "unknown indicator #{text.inspect} (#{CATALOG.keys.join(", ")})"
        end
        Request.new(name: name, kind: kind, period: kind.period && (period ? Integer(period) : kind.period))
      end

      # @param requests [Array<Request>]
      # @param rows [Array<Hash>] store rows, oldest first
      # @return [Hash{String => Array}] each request's fields, aligned with the rows
      def series(requests, rows)
        px = columns(rows)
        requests.map { aligned(it, px, rows.size) }.reduce({}, :merge)
      end

      # @param req [Request]
      # @param px [Columns]
      # @param size [Integer] rows in the history
      # @return [Hash{String => Array}] the request's fields, each padded to size
      def aligned(req, px, size)
        req.fields.zip(compute(req, px)).to_h { |field, list| [field, align(list, size)] }
      end

      # @param req [Request]
      # @param px [Columns]
      # @return [Array<Array>] one series per output; empty ones when the history is too short
      def compute(req, px)
        result = req.kind.call.call(px, req.period)
        req.fields.size == 1 ? [result] : result
      rescue SQA::TAI::Error, ArgumentError
        Array.new(req.fields.size) { [] }
      end

      # @return [Array<Array>] ADX, +DI and -DI over the same period
      def directional(px, period)
        args = [px.high, px.low, px.close]
        [SQAI.adx(*args, period:), SQAI.plus_di(*args, period:), SQAI.minus_di(*args, period:)]
      end

      # Donchian channel over the previous `period` bars (today left out, as
      # a breakout screen compares today's close with it): the highest high,
      # the midpoint, the lowest low.
      #
      # @return [Array<Array>] upper, middle and lower, nil until `period` bars have passed
      def donchian(px, period)
        upper  = rolling(px.high, period, :max)
        lower  = rolling(px.low, period, :min)
        middle = upper.zip(lower).map { |top, bottom| top && ((top + bottom) / 2.0) }
        [upper, middle, lower]
      end

      # @param values [Array<Numeric>]
      # @param period [Integer]
      # @param pick [Symbol] :max or :min
      # @return [Array] at index i, pick over the `period` values before i
      def rolling(values, period, pick)
        values.each_index.map { |i| i < period ? nil : values[i - period, period].public_send(pick) }
      end

      # sqa-tai drops each indicator's warm-up; pad the front with nils so
      # index i of the series lines up with row i.
      def align(values, size) = Array.new([size - values.size, 0].max) + values.map { it&.round(4) }

      # @param rows [Array<Hash>] store rows
      # @return [Columns]
      def columns(rows)
        pick = ->(key) { rows.map { it[key].to_f } }
        Columns.new(open: pick.call("open_price"), high: pick.call("high_price"), low: pick.call("low_price"),
                    close: pick.call("close_price"), volume: pick.call("volume"))
      end
    end
  end
end
