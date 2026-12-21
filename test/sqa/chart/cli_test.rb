# frozen_string_literal: true

require "test_helper"
require "stringio"
require "tmpdir"

class CLITest < Minitest::Test
  def setup
    @stdout = StringIO.new
    @stderr = StringIO.new
    @market = FakeMarket.rising("ibm", from: "2026-01-01", to: "2026-06-30")
  end

  def cli = SQA::Chart::CLI.new(market: @market, stdout: @stdout, stderr: @stderr)

  def test_parse_defaults
    options, tickers = cli.parse(%w[ibm ko])

    assert_equal %w[ibm ko], tickers
    assert_nil options[:days]
    refute options[:dashboard]
    assert_equal :candle, options[:type]
    assert_equal [20, 50], options[:sma]
  end

  def test_parse_options
    options, = cli.parse(%w[ibm -d 90 -t line -s 10,30 -W 80% -o x.svg])

    assert_equal({ days: 90, type: :line, sma: [10, 30], indicators: [], width: "80%", output: "x.svg",
                   list: false, help: false, version: false,
                   dashboard: false, peers: %w[spy], refresh: false, open: true }, options)
  end

  def test_sma_none
    options, = cli.parse(%w[ibm --sma none])

    assert_empty options[:sma]
  end

  def test_list_prints_tickers
    assert_equal 0, cli.run(%w[--list])
    assert_equal "IBM\n", @stdout.string
  end

  def test_no_arguments_prints_usage
    assert_equal 0, cli.run([])
    assert_match(/\AUsage: sqa-chart TICKER\.\.\. \[options\]/, @stdout.string)
    assert_match(/Examples:/, @stdout.string)
    assert_empty @stderr.string
  end

  def test_help_flags_print_usage_without_charting
    %w[-h --help].each do |flag|
      @stdout.truncate(0)
      @stdout.rewind

      assert_equal 0, cli.run(["ibm", flag])
      assert_match(/Usage: sqa-chart/, @stdout.string)
    end
  end

  def test_version_flag
    assert_equal 0, cli.run(%w[--version])
    assert_equal "#{SQA::Chart::VERSION}\n", @stdout.string
  end

  def test_output_rejects_multiple_tickers
    assert_equal 1, cli.run(%w[ibm ko -o x.png])
    assert_match(/single ticker/, @stderr.string)
  end

  def test_json_output_writes_spec
    SQA::Chart::Renderer.with_tempfile(".json") do |path|
      assert_equal 0, cli.run(["ibm", "-d", "30", "-o", path])
      assert_equal "IBM", JSON.parse(File.read(path)).dig("title", "text")
    end
  end

  def test_parse_dashboard_options
    options, = cli.parse(%w[nvda -D -p SPY,qqq --no-open --refresh])

    assert options[:dashboard]
    assert_equal %w[spy qqq], options[:peers]
    refute options[:open]
    assert options[:refresh]
  end

  def test_dashboard_writes_and_opens_the_page
    opened = []
    Dir.mktmpdir do |dir|
      path = File.join(dir, "ibm.html")
      cli = SQA::Chart::CLI.new(market: @market, stdout: @stdout, stderr: @stderr, opener: ->(p) { opened << p })

      assert_equal 0, cli.run(["ibm", "-D", "-d", "60", "-o", path])
      assert_match(/\A<!DOCTYPE html>/, File.read(path))
      assert_equal [path], opened
      assert_equal "wrote #{path}\n", @stdout.string
    end
  end

  def test_dashboard_no_open_and_json_never_open
    opened = []
    cli = SQA::Chart::CLI.new(market: @market, stdout: @stdout, stderr: @stderr, opener: ->(p) { opened << p })
    Dir.mktmpdir do |dir|
      assert_equal 0, cli.run(["ibm", "-D", "--no-open", "-o", File.join(dir, "a.html")])
      assert_equal 0, cli.run(["ibm", "-D", "-o", File.join(dir, "a.json")])
    end
    assert_empty opened
  end

  def test_refresh_covers_tickers_and_peers
    asked = []
    cli = SQA::Chart::CLI.new(market: @market, stdout: @stdout, stderr: @stderr,
                              opener: ->(_) {}, refresher: ->(t) { asked.concat(t) })
    Dir.mktmpdir do |dir|
      cli.run(["ibm", "-D", "--refresh", "-p", "spy,qqq", "-o", File.join(dir, "a.html")])
    end
    assert_equal %w[ibm spy qqq], asked
  end

  def test_dashboard_too_few_days_is_an_error
    assert_equal 1, cli.run(%w[ibm -D -d 5 --no-open])
    assert_match(/at least 30/, @stderr.string)
  end

  def test_bad_type_is_an_error
    assert_equal 1, cli.run(%w[ibm -t pie])
    assert_match(/invalid argument/, @stderr.string)
  end
end
