# SQA::Chart::Renderer

Renders Vega-Lite specs with the external [vl-convert](https://github.com/vega/vl-convert) binary.
The output file's extension chooses the format.

## `SUBCOMMANDS`

| Extension | vl-convert sub-command |
|---|---|
| `.png` | `vl2png` (plus `--scale`) |
| `.svg` | `vl2svg` |
| `.pdf` | `vl2pdf` |
| `.html` | `vl2html` |

`.json` is handled without vl-convert.

## `Renderer.with_tempfile(extension) { |path| … } → block value`

Yields the path of a new, empty temporary file named `sqa-chart…<extension>` and removes it when
the block returns.

## `Renderer.new(executable: "vl-convert", scale: 2)`

| Keyword | Description |
|---|---|
| `executable:` | binary name (looked up on `PATH`) or path |
| `scale:` | PNG scale factor; 2 suits Retina displays |

## `#render(spec, output) → String`

Writes `spec` to `output` and returns `output`.

- `.json` — writes `JSON.pretty_generate(spec)` directly.
- Otherwise — writes the spec to a temporary `.vl.json` file and runs `command(input, output)`
  with `Open3.capture3` (an argument array, never a shell string).

Raises `Error`:

- `vl-convert failed: <stderr>` when vl-convert exits non-zero;
- `<executable> not found; install it from https://github.com/vega/vl-convert/releases` when the
  binary is missing;
- `unsupported output type …` for any other extension.

## `#command(input, output) → Array<String>`

The vl-convert argument vector, without running it:

```ruby
SQA::Chart::Renderer.new.command("in.vl.json", "out.png")
# => ["vl-convert", "vl2png", "--input", "in.vl.json", "--output", "out.png", "--scale", "2"]
```
