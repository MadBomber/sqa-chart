# frozen_string_literal: true

require "test_helper"

class TerminalTest < Minitest::Test
  def test_command_without_width
    assert_equal %w[imgcat chart.png], SQA::Chart::Terminal.new.command("chart.png")
  end

  def test_command_with_width
    assert_equal %w[imgcat -W 80% chart.png], SQA::Chart::Terminal.new(width: "80%").command("chart.png")
  end

  def test_missing_executable_raises
    terminal = SQA::Chart::Terminal.new(executable: "definitely-not-imgcat")
    assert_raises(SQA::Chart::Error) { terminal.show("chart.png") }
  end
end
