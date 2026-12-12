# frozen_string_literal: true

require "json"
require "open3"
require "tempfile"

module SQA
  module Chart
    # Renders Vega-Lite specs with the external vl-convert binary
    # (https://github.com/vega/vl-convert). The output format follows the
    # output file's extension; `.json` writes the spec itself.
    class Renderer
      SUBCOMMANDS = {
        ".png"  => "vl2png",
        ".svg"  => "vl2svg",
        ".pdf"  => "vl2pdf",
        ".html" => "vl2html"
      }.freeze

      # Yields a fresh temp file path with the given extension, removing it afterwards.
      #
      # @param extension [String]
      # @yieldparam path [String]
      # @return [Object] The block's value
      def self.with_tempfile(extension)
        Tempfile.create(["sqa-chart", extension]) { yield it.path }
      end

      # @param executable [String] vl-convert binary name or path
      # @param scale [Numeric] PNG scale factor (2 suits Retina displays)
      def initialize(executable: "vl-convert", scale: 2)
        @executable = executable
        @scale      = scale
      end

      # @param input [String] Path of the Vega-Lite JSON
      # @param output [String] Path to write; its extension picks the format
      # @return [Array<String>] argv for vl-convert
      def command(input, output)
        subcommand = SUBCOMMANDS.fetch(File.extname(output).downcase) do
          raise Error, "unsupported output type #{output.inspect} (#{(SUBCOMMANDS.keys + [".json"]).join(", ")})"
        end

        argv = [@executable, subcommand, "--input", input, "--output", output]
        argv += ["--scale", @scale.to_s] if subcommand == "vl2png"
        argv
      end

      # @param spec [Hash] Vega-Lite spec
      # @param output [String] Path to write
      # @return [String] The output path
      def render(spec, output)
        json = JSON.pretty_generate(spec)
        return File.write(output, json) && output if File.extname(output).casecmp?(".json")

        self.class.with_tempfile(".vl.json") do |input|
          File.write(input, json)
          run(command(input, output))
        end
        output
      end

      private

      def run(argv)
        _stdout, stderr, status = Open3.capture3(*argv)
        raise Error, "vl-convert failed: #{stderr.strip}" unless status.success?
      rescue Errno::ENOENT
        raise Error, "#{@executable} not found; install it from https://github.com/vega/vl-convert/releases"
      end
    end
  end
end
