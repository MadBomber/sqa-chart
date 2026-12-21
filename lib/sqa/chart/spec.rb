# frozen_string_literal: true

module SQA
  module Chart
    # Builds Vega-Lite specifications from chart records (see {Series.records}).
    #
    # The layout is a price panel (candlesticks or a close line, plus any
    # moving averages and overlay indicators) over one panel per panel
    # indicator (see {IndicatorSpec}) and a volume panel, sharing one time axis.
    module Spec
      SCHEMA = "https://vega.github.io/schema/vega-lite/v5.json"
      TYPES  = %i[candle line].freeze

      # Time axis for the bottom panel, and a bare one for the panel above it.
      X_AXIS        = { "labelAngle" => 0 }.freeze
      HIDDEN_X_AXIS = { "labels" => false, "ticks" => false, "domain" => false }.freeze

      module_function

      # @param records [Array<Hash>]
      # @param title [String, Hash] Vega-Lite title (a Hash may carry a subtitle)
      # @param width [Integer] Plot width in pixels (before render scaling)
      # @param layout [Hash] type:, sma_periods: and indicators:, as {.panels} takes them
      # @return [Hash] A complete Vega-Lite spec
      def build(records, title:, width: 1100, **layout)
        {
          "$schema"    => SCHEMA,
          "title"      => title,
          "background" => "transparent",
          "data"       => { "values" => records },
          "vconcat"    => panels(records, width, **layout),
          "resolve"    => { "scale" => { "x" => "shared", "color" => "independent" } },
          "config"     => Theme.config
        }
      end

      # The price panel, one panel per panel indicator, and the volume panel.
      #
      # @param records [Array<Hash>]
      # @param width [Integer]
      # @param type [Symbol] :candle or :line
      # @param sma_periods [Array<Integer>]
      # @param indicators [Array<Indicators::Request>] their fields must be in the records
      # @return [Array<Hash>]
      def panels(records, width, type: :candle, sma_periods: [], indicators: [])
        raise Error, "unknown chart type #{type.inspect} (#{TYPES.join(", ")})" unless TYPES.include?(type)

        count = records.size
        [price_panel(type, sma_periods, count, width, indicators),
         *IndicatorSpec.panels(indicators, count, width),
         volume_panel(count, width, date_axis(records))]
      end

      # @return [Hash] Upper panel: price marks plus moving-average and overlay lines
      def price_panel(type, sma_periods, count, width, indicators = [])
        layers = type == :candle ? candle_layers(count, width) : line_layers
        overlays = IndicatorSpec.overlay_fields(indicators)
        layers << sma_layer(sma_periods, overlays) unless sma_periods.empty? && overlays.empty?
        layers.concat(IndicatorSpec.point_layers(indicators))

        {
          "width"    => width,
          "height"   => 420,
          "encoding" => { "x" => x_encoding(HIDDEN_X_AXIS) },
          "layer"    => layers
        }
      end

      # @return [Hash] Lower panel: volume bars colored by the day's direction
      def volume_panel(count, width, axis = X_AXIS)
        {
          "width"    => width,
          "height"   => 120,
          "mark"     => { "type" => "bar", "size" => bar_size(count, width), "opacity" => 0.85 },
          "encoding" => {
            "x"     => x_encoding(axis),
            "y"     => { "field" => "volume", "type" => "quantitative", "title" => "Volume",
                         "axis" => { "format" => "~s", "tickCount" => 3 } },
            "color" => direction_color
          }
        }
      end

      # Candlesticks: a rule from low to high, a bar from open to close.
      #
      # @return [Array<Hash>]
      def candle_layers(count, width)
        [
          { "mark" => { "type" => "rule", "strokeWidth" => 1.5 },
            "encoding" => { "y"     => price_y("low", "Price"),
                            "y2"    => { "field" => "high" },
                            "color" => direction_color } },
          { "mark" => { "type" => "bar", "size" => bar_size(count, width) },
            "encoding" => { "y"     => price_y("open", "Price"),
                            "y2"    => { "field" => "close" },
                            "color" => direction_color } }
        ]
      end

      # @return [Array<Hash>] A single close-price line
      def line_layers
        [
          { "mark" => { "type" => "line", "color" => Theme::FOREGROUND, "strokeWidth" => 2.5 },
            "encoding" => { "y" => price_y("close", "Close") } }
        ]
      end

      # One line per SMA and overlay field, folded into long form so they
      # share a legend.
      #
      # @param overlays [Array<String>] overlay indicator fields (Bollinger Bands, EMA, ...)
      # @return [Hash]
      def sma_layer(sma_periods, overlays = [])
        labels = sma_periods.map { Series.sma_label(it) } + overlays

        {
          "transform" => [{ "fold" => labels, "as" => %w[average value] }],
          "mark"      => { "type" => "line", "strokeWidth" => 2.5 },
          "encoding"  => {
            "y"     => price_y("value", "Price"),
            "color" => { "field" => "average", "type" => "nominal", "title" => nil,
                         "scale" => { "domain" => labels, "range" => Theme::SERIES.first(labels.size) },
                         "legend" => { "orient" => "top", "direction" => "horizontal" } }
          }
        }
      end

      # @return [Hash] Quantitative price axis that does not start at zero
      def price_y(field, title)
        { "field" => field, "type" => "quantitative", "title" => title, "scale" => { "zero" => false } }
      end

      # Labels the time axis by month and day, or by month and year once the
      # records span more than about a year (Vega's own default switches to
      # weekday names for shorter spans, which reads badly on a price chart).
      #
      # @param records [Array<Hash>]
      # @return [Hash] Vega-Lite axis properties
      def date_axis(records)
        first, last = records.values_at(0, -1).map { Date.parse(it["date"]) }
        X_AXIS.merge("format" => last - first > 400 ? "%b %Y" : "%b %d")
      end

      # @param axis [Hash] Vega-Lite axis properties
      # @return [Hash] Shared temporal x encoding
      def x_encoding(axis = X_AXIS)
        { "field" => "date", "type" => "temporal", "title" => nil, "axis" => axis }
      end

      # @return [Hash] Green when the close is at or above the open, red otherwise
      def direction_color
        { "condition" => { "test" => "datum.close >= datum.open", "value" => Theme::UP },
          "value" => Theme::DOWN }
      end

      # Bar width in pixels: ~70% of the space per day, kept legible.
      #
      # @return [Float]
      def bar_size(count, width)
        (width * 0.7 / [count, 1].max).clamp(1.0, 14.0).round(1)
      end
    end
  end
end
