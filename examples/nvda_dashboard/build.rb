#!/usr/bin/env ruby
# frozen_string_literal: true

# Builds a single-page, interactive Vega dashboard for one ticker from the
# sqa market store. Run `ruby examples/nvda_dashboard/build.rb --help`.

require_relative "../../lib/sqa/chart/launch_bundle"
SQA::Chart::LaunchBundle.activate!(File.expand_path("../..", __dir__))

require "optparse"
require "json"
require "fileutils"
require "sqa"
require_relative "dataset"
require_relative "dashboard_spec"

module Dashboard
  # Command line: options, data refresh, output files.
  module Build
    DEFAULTS = { ticker: nil, peers: %w[spy amd avgo], days: 365, refresh: true,
                 out: File.join(__dir__, "output"), help: false }.freeze

    USAGE = <<~TEXT
      Usage: ruby examples/nvda_dashboard/build.rb TICKER [options]

      Builds an interactive Vega dashboard (one HTML page) for TICKER from the sqa
      market store: candles or Heikin-Ashi, moving averages, Bollinger
      bands, volume profile, regression channel, Fibonacci levels, RSI, MACD, a
      selectable oscillator, peer performance, drawdown, a return heatmap, return
      and volume densities, candle patterns and a Finviz-style snapshot.

      Prices are refreshed through SQA::Stock first; when the provider refuses
      (rate limits), the stored history is used as is.

    TEXT

    module_function

    def parse(argv)
      opts = DEFAULTS.dup
      rest = OptionParser.new do |o|
        o.banner = USAGE + "Options:"
        o.on("-p", "--peers LIST", "Comparison tickers (default spy,amd,avgo)") { opts[:peers] = it.split(",") }
        o.on("-d", "--days N", Integer, "Calendar days to chart (default 365)") { opts[:days] = it }
        o.on("-o", "--out DIR", "Output directory (default examples/nvda_dashboard/output)") { opts[:out] = it }
        o.on("--no-refresh", "Use stored prices only") { opts[:refresh] = false }
        o.on("-h", "--help", "Show this help") { opts[:help] = true }
        o.separator "\nExample:\n  ruby examples/nvda_dashboard/build.rb NVDA\n\nThen open the printed .html file in a browser (it loads Vega from a CDN)."
        opts[:parser] = o
      end.parse(argv)
      opts[:ticker] = rest.first.downcase if rest.first
      opts
    end

    def refresh(tickers)
      tickers.each do |t|
        SQA::Stock.new(ticker: t)
      rescue StandardError => e
        warn "  refresh #{t.upcase} skipped (#{e.class}); using stored prices"
      end
    end

    def run(argv)
      opts = parse(argv)
      return puts(opts[:parser].help) || 0 if opts[:help] || opts[:ticker].nil?

      refresh([opts[:ticker]] + opts[:peers]) if opts[:refresh]
      data = Dataset.build(opts[:ticker], peers: opts[:peers], days: opts[:days])
      spec = Spec.build(data)
      paths = write(opts[:out], opts[:ticker], spec, data[:meta])
      puts "wrote #{paths.join("\n      ")}"
      0
    end

    def write(dir, ticker, spec, meta)
      FileUtils.mkdir_p(dir)
      json = File.join(dir, "#{ticker}.vg.json")
      html = File.join(dir, "#{ticker}.html")
      File.write(json, JSON.pretty_generate(spec))
      File.write(html, page(spec, meta))
      [html, json]
    end

    def page(spec, meta)
      File.read(File.join(__dir__, "page.html"))
          .gsub("{{TITLE}}", "#{meta[:ticker]} · #{meta[:name]}")
          .gsub("{{ASOF}}", meta[:asOf])
          .gsub("{{GENERATED}}", Time.now.strftime("%Y-%m-%d %H:%M"))
          .sub("{{SPEC}}") { JSON.generate(spec).gsub("</", "<\\/") }
    end
  end
end

exit Dashboard::Build.run(ARGV) if $PROGRAM_NAME == __FILE__
