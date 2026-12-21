# frozen_string_literal: true

module SQA
  module Chart
    # Dark, high-contrast Vega-Lite config with a transparent background,
    # sized to be read at a glance in a terminal.
    module Theme
      FOREGROUND = "#f2f2f2"
      MUTED      = "#b0b0b0"
      GRID       = "#3c3c3c"
      UP         = "#2ee87a"
      DOWN       = "#ff4d5e"
      SERIES     = %w[#4dc9ff #ffc94d #e08cff #ff9f40 #ff7ac6 #a3a3ff #ffe6a0 #ffffff].freeze

      module_function

      # @return [Hash] Vega-Lite `config` block
      def config
        {
          "background" => "transparent",
          "view"       => { "stroke" => nil },
          "title"      => { "color" => FOREGROUND, "subtitleColor" => MUTED,
                            "fontSize" => 22, "subtitleFontSize" => 15, "anchor" => "start" },
          "axis"       => { "labelColor" => FOREGROUND, "titleColor" => FOREGROUND,
                            "gridColor" => GRID, "domainColor" => MUTED, "tickColor" => MUTED,
                            "labelFontSize" => 14, "titleFontSize" => 15 },
          "legend"     => { "labelColor" => FOREGROUND, "titleColor" => FOREGROUND,
                            "labelFontSize" => 15, "symbolStrokeWidth" => 4,
                            "orient" => "top-left", "direction" => "horizontal" }
        }
      end
    end
  end
end
