# frozen_string_literal: true

require "sqa"

require_relative "chart/version"
require_relative "chart/launch_bundle"

module SQA
  # Vega-Lite charts of SQA market data.
  #
  # Price history comes from sqa's market store ({SQA::Store.market}); this
  # gem never opens sqa.db itself. Specs are rendered by the external
  # vl-convert binary and shown inline in iTerm2 by imgcat.
  #
  # @example Show a candlestick chart in the terminal
  #   SQA::Chart.show("ibm", days: 120, sma: [20, 50])
  #
  # @example Just the Vega-Lite spec, for a web page or the Vega editor
  #   SQA::Chart::PriceChart.new("ibm").spec
  #
  module Chart
    class Error < StandardError; end

    # Builds, renders, and displays a price chart in one call.
    #
    # @param ticker [String]
    # @param terminal [SQA::Chart::Terminal]
    # @param renderer [SQA::Chart::Renderer]
    # @param options [Hash] Passed to {PriceChart#initialize} (days:, type:, sma:, market:)
    # @return [true]
    def self.show(ticker, terminal: Terminal.new, renderer: Renderer.new, **)
      display(PriceChart.new(ticker, **).spec, terminal:, renderer:)
    end

    # Renders any Vega-Lite spec to a temporary PNG and displays it.
    #
    # @param spec [Hash] Vega-Lite spec
    # @param terminal [SQA::Chart::Terminal]
    # @param renderer [SQA::Chart::Renderer]
    # @return [true]
    def self.display(spec, terminal: Terminal.new, renderer: Renderer.new)
      Renderer.with_tempfile(".png") do |path|
        renderer.render(spec, path)
        terminal.show(path)
      end
    end
  end
end

require_relative "chart/series"
require_relative "chart/theme"
require_relative "chart/indicators"
require_relative "chart/spec"
require_relative "chart/indicator_spec"
require_relative "chart/price_chart"
require_relative "chart/dashboard"
require_relative "chart/renderer"
require_relative "chart/terminal"
require_relative "chart/cli"
