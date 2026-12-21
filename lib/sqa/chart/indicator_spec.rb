# frozen_string_literal: true

module SQA
  module Chart
    # Vega-Lite pieces for the indicators of a {PriceChart} (see
    # {Indicators}): layers drawn over the price panel, and one panel per
    # :panel indicator, stacked between the price and the volume.
    module IndicatorSpec
      PANEL_HEIGHT = 150
      LEVEL_DASH   = [6, 4].freeze

      module_function

      # @param requests [Array<Indicators::Request>]
      # @return [Array<String>] fields drawn as lines over the price
      def overlay_fields(requests) = requests.select { it.place == :overlay }.flat_map(&:fields)

      # @param requests [Array<Indicators::Request>]
      # @return [Array<Hash>] a dot layer per :points indicator (Parabolic SAR)
      def point_layers(requests)
        requests.select { it.place == :points }.flat_map(&:fields).map do |field|
          { "mark"     => { "type" => "point", "filled" => true, "size" => 18, "color" => Theme::FOREGROUND },
            "encoding" => { "y" => Spec.price_y(field, "Price") } }
        end
      end

      # @param requests [Array<Indicators::Request>]
      # @param count [Integer] records in the chart
      # @param width [Integer]
      # @return [Array<Hash>] one panel per :panel indicator, in request order
      def panels(requests, count, width)
        requests.select { it.place == :panel }.map { panel(it, count, width) }
      end

      # The indicator's lines (one legend), its histogram if it has one, and
      # dashed rules at its reference levels.
      #
      # @param request [Indicators::Request]
      # @return [Hash]
      def panel(request, count, width)
        kind      = request.kind
        histogram = kind.histogram && request.fields[kind.outputs.index(kind.histogram)]
        layers    = [lines_layer(request.fields - [histogram], y_axis(request))]
        layers.unshift(histogram_layer(histogram, count, width)) if histogram
        layers << levels_layer(kind.levels) unless kind.levels.empty?
        { "width" => width, "height" => PANEL_HEIGHT, "layer" => layers }
      end

      # Lines folded into long form so they share one legend.
      #
      # @param fields [Array<String>]
      # @param y_encoding [Hash]
      # @return [Hash]
      def lines_layer(fields, y_encoding)
        { "transform" => [{ "fold" => fields, "as" => %w[series value] }],
          "mark"      => { "type" => "line", "strokeWidth" => 2.5 },
          "encoding"  => { "x" => hidden_x, "y" => y_encoding, "color" => legend(fields) } }
      end

      # @param fields [Array<String>]
      # @return [Hash] a color encoding naming each field in the legend
      def legend(fields)
        { "field" => "series", "type" => "nominal", "title" => nil,
          "scale" => { "domain" => fields, "range" => Theme::SERIES.first(fields.size) },
          "legend" => { "orient" => "top", "direction" => "horizontal" } }
      end

      # @param request [Indicators::Request]
      # @return [Hash] the panel's y encoding: fixed for bounded oscillators
      def y_axis(request)
        range = request.kind.range
        { "field" => "value", "type" => "quantitative", "title" => request.label,
          "scale" => range ? { "domain" => range } : { "zero" => false },
          "axis" => { "tickCount" => 4 } }
      end

      # @return [Hash] bars green above zero, red below (MACD histogram)
      def histogram_layer(field, count, width)
        { "mark"     => { "type" => "bar", "size" => Spec.bar_size(count, width), "opacity" => 0.7 },
          "encoding" => { "x" => hidden_x, "y" => { "field" => field, "type" => "quantitative" },
                          "color" => { "condition" => { "test" => "datum[#{field.inspect}] >= 0",
                                                        "value" => Theme::UP },
                                       "value" => Theme::DOWN } } }
      end

      # @param levels [Array<Numeric>]
      # @return [Hash] dashed horizontal rules
      def levels_layer(levels)
        { "data"     => { "values" => levels.map { { "level" => it } } },
          "mark"     => { "type" => "rule", "strokeDash" => LEVEL_DASH, "color" => Theme::MUTED,
                          "strokeWidth" => 1.5 },
          "encoding" => { "y" => { "field" => "level", "type" => "quantitative" } } }
      end

      # @return [Hash] the shared time axis, unlabeled (the volume panel labels it)
      def hidden_x = Spec.x_encoding(Spec::HIDDEN_X_AXIS)
    end
  end
end
