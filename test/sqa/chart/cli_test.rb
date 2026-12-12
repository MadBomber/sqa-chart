# frozen_string_literal: true

require "test_helper"
require "stringio"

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
    assert_equal 180, options[:days]
    assert_equal :candle, options[:type]
    assert_equal [20, 50], options[:sma]
  end

  def test_parse_options
    options, = cli.parse(%w[ibm -d 90 -t line -s 10,30 -W 80% -o x.svg])

    assert_equal({ days: 90, type: :line, sma: [10, 30], width: "80%", output: "x.svg",
                   list: false, help: false, version: false }, options)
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

  def test_bad_type_is_an_error
    assert_equal 1, cli.run(%w[ibm -t pie])
    assert_match(/invalid argument/, @stderr.string)
  end
end
