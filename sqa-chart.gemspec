# frozen_string_literal: true

require_relative "lib/sqa/chart/version"

Gem::Specification.new do |spec|
  spec.name     = "sqa-chart"
  spec.version  = SQA::Chart::VERSION
  spec.authors  = ["Dewayne VanHoozer"]
  spec.email    = ["dvanhoozer@gmail.com"]

  spec.summary  = "Vega-Lite charts of SQA market data, rendered to the terminal"
  spec.description = <<~DESC
    SQA::Chart reads daily price history through the sqa gem's market store,
    builds Vega-Lite specifications (candlestick or line, with moving
    averages and a volume panel), renders them with the vl-convert binary,
    and displays the result inline in iTerm2 via imgcat. Intended as an
    add-in for sqa-cli and sqa-advisor.
  DESC

  spec.homepage = "https://github.com/MadBomber/sqa-chart"
  spec.license  = "MIT"
  spec.required_ruby_version = ">= 4.0" # matches sqa; the code also uses `it` (3.4+)

  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"]   = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata["rubygems_mfa_required"] = "true"

  # An allowlist, not a blocklist: only the library, the one published
  # executable, and the docs ship. bin/console and bin/setup are dev-only.
  spec.files = Dir.chdir(__dir__) do
    Dir[
      "lib/**/*.rb",
      "bin/sqa-chart",
      "README.md",
      "LICENSE.txt",
      "CHANGELOG.md"
    ].select { File.file?(it) }
  end
  spec.bindir        = "bin"
  spec.executables   = ["sqa-chart"]
  spec.require_paths = ["lib"]

  # All market data comes through sqa's store (SQA::Store.market); sqa-chart
  # never opens sqa.db itself. External programs (not gems): vl-convert for
  # rendering, iTerm2's imgcat for terminal display.
  spec.add_dependency "sqa", ">= 0.0.39"

  spec.add_development_dependency "debug_me"
  spec.add_development_dependency "flay"
  spec.add_development_dependency "flog"
  spec.add_development_dependency "minitest", "~> 6.0" # 6.x ships the `minitest` executable asgard test runs
  spec.add_development_dependency "minitest-reporters"
  spec.add_development_dependency "racc"  # flog/flay transitively need this on Ruby 4+
  spec.add_development_dependency "reek"  # code smell gate (asgard reek_check)
  spec.add_development_dependency "rubocop"
  spec.add_development_dependency "simplecov"
end
