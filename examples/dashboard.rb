#!/usr/bin/env ruby
# frozen_string_literal: true

# Writes an interactive dashboard for one ticker with SQA::Chart::Dashboard.
# The same thing from the command line: sqa-chart TICKER --dashboard
#
#   ruby examples/dashboard.rb NVDA            last year, compared with SPY
#   ruby examples/dashboard.rb NVDA 730 spy,amd,avgo

require_relative "../lib/sqa/chart/launch_bundle"
SQA::Chart::LaunchBundle.activate!(File.expand_path("..", __dir__))

require "sqa/chart"

ticker, days, peers = ARGV
abort "Usage:\n#{File.read(__FILE__).lines.grep(/^#   /).map { it.delete_prefix("#") }.join}" unless ticker

board = SQA::Chart::Dashboard.new(ticker, days: days || SQA::Chart::Dashboard::DEFAULT_DAYS,
                                          peers: peers ? peers.split(",") : SQA::Chart::Dashboard::DEFAULT_PEERS)
path = board.write(File.join(Dir.pwd, board.default_filename))
$stderr.puts "wrote #{path}"
