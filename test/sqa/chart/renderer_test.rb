# frozen_string_literal: true

require "test_helper"

class RendererTest < Minitest::Test
  def renderer = SQA::Chart::Renderer.new(executable: "vlc", scale: 3)

  def test_png_command_includes_scale
    assert_equal %w[vlc vl2png --input in.json --output out.png --scale 3], renderer.command("in.json", "out.png")
  end

  def test_svg_command_has_no_scale
    assert_equal %w[vlc vl2svg --input in.json --output out.SVG], renderer.command("in.json", "out.SVG")
  end

  def test_unsupported_extension_raises
    assert_raises(SQA::Chart::Error) { renderer.command("in.json", "out.gif") }
  end

  def test_json_output_writes_spec_without_converting
    SQA::Chart::Renderer.with_tempfile(".json") do |path|
      renderer.render({ "mark" => "bar" }, path)

      assert_equal({ "mark" => "bar" }, JSON.parse(File.read(path)))
    end
  end

  def test_missing_executable_raises_helpful_error
    missing = SQA::Chart::Renderer.new(executable: "definitely-not-vl-convert")
    SQA::Chart::Renderer.with_tempfile(".png") do |path|
      error = assert_raises(SQA::Chart::Error) { missing.render({}, path) }
      assert_match(/not found/, error.message)
    end
  end
end
