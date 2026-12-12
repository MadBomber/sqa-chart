# Rendering and Display

A spec becomes pixels in two steps: [`Renderer`](../reference/renderer.md) runs `vl-convert` to
write a file, and [`Terminal`](../reference/terminal.md) runs `imgcat` to show it.
`SQA::Chart.display` combines them.

## Writing files: `Renderer#render`

```ruby
renderer = SQA::Chart::Renderer.new                  # vl-convert, PNG scale 2
renderer.render(spec, "chart.png")                   # => "chart.png"
renderer.render(spec, "chart.svg")
renderer.render(spec, "chart.pdf")
renderer.render(spec, "chart.html")
renderer.render(spec, "chart.json")                  # the spec itself, no vl-convert
```

The output path's extension (case-insensitive) chooses the `vl-convert` sub-command. The method
returns the path, so it composes:

```ruby
path = renderer.render(spec, File.join(dir, "#{ticker}.png"))
```

The directory must exist; `render` does not create it.

### Options

```ruby
SQA::Chart::Renderer.new(executable: "/opt/bin/vl-convert", scale: 3)
```

| Keyword | Default | Meaning |
|---|---|---|
| `executable:` | `"vl-convert"` | Binary name (looked up on `PATH`) or absolute path |
| `scale:` | `2` | PNG scale factor; ignored for other formats |

### What actually runs

`Renderer#command` shows the argument vector without running anything:

```ruby
SQA::Chart::Renderer.new.command("in.vl.json", "out.png")
# => ["vl-convert", "vl2png", "--input", "in.vl.json", "--output", "out.png", "--scale", "2"]
```

`render` writes the spec to a temporary `.vl.json` file, runs that command with `Open3.capture3`
(an argument array — no shell), and deletes the temporary file.

## Showing images: `Terminal#show`

```ruby
SQA::Chart::Terminal.new.show("chart.png")
SQA::Chart::Terminal.new(width: "80%").show("chart.png")
```

| Keyword | Default | Meaning |
|---|---|---|
| `executable:` | `"imgcat"` | Binary name or path |
| `width:` | `nil` | `imgcat -W` value: cells (`120`), pixels (`"900px"`) or percent (`"80%"`) |

`imgcat` writes iTerm2's inline-image escape sequence to the process's standard output. Flush
your own output first if you are mixing text and images.

## Rendering and showing together

```ruby
SQA::Chart.display(spec)                                           # any spec
SQA::Chart.display(spec, terminal: SQA::Chart::Terminal.new(width: "70%"))
SQA::Chart.show("ibm", days: 90, terminal: SQA::Chart::Terminal.new(width: 100))
```

`display` renders to a temporary PNG (via `Renderer.with_tempfile(".png")`), shows it, and removes
it. Both `display` and `show` accept `renderer:` and `terminal:` so you can substitute your own —
or fakes in tests.

### Only show where it works

Inline images make sense only on an iTerm2 terminal. Decide before trying, as sqa-advisor does:

```ruby
def inline_images?(out = $stdout, env = ENV)
  out.tty? && (env["TERM_PROGRAM"] == "iTerm.app" || env["LC_TERMINAL"] == "iTerm2")
end

if inline_images?
  SQA::Chart.display(spec)
else
  path = SQA::Chart::Renderer.new.render(spec, "chart.png")
  puts "Chart saved to #{path}"
end
```

## Keeping files around

`Renderer.with_tempfile` is handy when you want a file only for the length of a block:

```ruby
SQA::Chart::Renderer.with_tempfile(".svg") do |path|
  SQA::Chart::Renderer.new.render(spec, path)
  upload(path)            # your code
end                        # file removed here
```

For files that should outlive the call — report assets, cached charts — render into a directory
you own. sqa-advisor uses `SQA_ADVISOR_CHART_DIR`, falling back to a temp directory, and names
files `<ticker>-<range>-<timestamp>.png` so repeated charts never collide.

## Embedding in a web page

The spec is standard Vega-Lite, so any web page can render it with
[vega-embed](https://github.com/vega/vega-embed). Serve the JSON from your app:

```ruby
# e.g. a Sinatra route
get "/charts/:ticker.json" do
  content_type :json
  JSON.generate(SQA::Chart::PriceChart.new(params[:ticker], days: 180).spec)
end
```

and render it in the browser:

```html
<div id="chart"></div>
<script src="https://cdn.jsdelivr.net/npm/vega@5"></script>
<script src="https://cdn.jsdelivr.net/npm/vega-lite@5"></script>
<script src="https://cdn.jsdelivr.net/npm/vega-embed@6"></script>
<script>
  vegaEmbed("#chart", "/charts/ibm.json", { actions: false });
</script>
```

Give the page a dark background (or restyle the spec — see
[Building Specs](building-specs.md#restyling)). For a single self-contained file with no server,
`renderer.render(spec, "chart.html")` produces one.

## Errors

All rendering and display failures raise `SQA::Chart::Error`:

| Message | Cause |
|---|---|
| `vl-convert not found; install it from https://github.com/vega/vl-convert/releases` | executable not on `PATH` |
| `vl-convert failed: <vl-convert's stderr>` | invalid spec, unwritable path, missing directory |
| `unsupported output type "x.gif" (.png, .svg, .pdf, .html, .json)` | unknown extension |
| `imgcat failed or not found (it needs iTerm2's shell integration utilities)` | not iTerm2, or `imgcat` missing |

Decide per application whether a missing chart is fatal. A CLI command should usually report the
message and exit non-zero; an LLM tool should return the message as its result so the model can
carry on without the chart.
