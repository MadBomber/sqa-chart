# frozen_string_literal: true

module SQA
  module Chart
    # Displays images inline in iTerm2 with its imgcat utility.
    class Terminal
      # @param executable [String] imgcat binary name or path
      # @param width [String, Integer, nil] imgcat -W value: cells, "Npx", or "N%"
      def initialize(executable: "imgcat", width: nil)
        @executable = executable
        @width      = width
      end

      # @param path [String] Image to display
      # @return [Array<String>] argv for imgcat
      def command(path)
        [@executable, *(["-W", @width.to_s] if @width), path]
      end

      # @param path [String] Image to display
      # @return [true]
      def show(path)
        system(*command(path)) or
          raise Error, "#{@executable} failed or not found (it needs iTerm2's shell integration utilities)"
      end
    end
  end
end
