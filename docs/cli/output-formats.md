# Output Formats

With `--output FILE`, the file's extension chooses the format. Every format except `.json` is
produced by `vl-convert`.

| Extension | vl-convert command | Best for | Notes |
|---|---|---|---|
| `.png` | `vl2png --scale 2` | chat, slides, anything that wants a bitmap | 2× scale for Retina sharpness; the same format shown inline in iTerm2 |
| `.svg` | `vl2svg` | documentation, Markdown reports, print | Vector — sharp at any zoom, small files, text stays selectable |
| `.pdf` | `vl2pdf` | printing, attaching to documents | Vector |
| `.html` | `vl2html` | sharing an interactive chart | Self-contained page; loads Vega from a CDN when opened |
| `.json` | *(none)* | web apps, the Vega editor, further editing | The Vega-Lite specification, pretty-printed, data included |

Extensions are case-insensitive (`.SVG` works). Anything else fails:

```text
sqa-chart: unsupported output type "chart.gif" (.png, .svg, .pdf, .html, .json)
```

## PNG

```bash
sqa-chart IBM -o ibm.png
```

A 1100-pixel-wide plot rendered at scale 2 gives an image a little over 2300 pixels wide. The
background is transparent; viewers show it against their own background color.

## SVG

```bash
sqa-chart IBM -o ibm.svg
```

The format used throughout this documentation. Text is real text, so search engines and screen
readers can read axis labels and titles.

## PDF

```bash
sqa-chart IBM -o ibm.pdf
```

## HTML

```bash
sqa-chart IBM -o ibm.html
```

The page embeds the full spec and renders it with Vega in the browser, which needs network
access to the CDN on first load. For a page that works offline, write `.svg` or `.png` instead.

## JSON — the Vega-Lite spec

```bash
sqa-chart IBM -d 60 -o ibm.json
```

The spec is a complete, standalone Vega-Lite v5 document with the price data inlined under
`data.values`. Its top-level keys are:

```text
$schema  title  background  data  vconcat  resolve  config
```

Use it to:

- embed the chart in a web page with [vega-embed](https://github.com/vega/vega-embed);
- open it in the [Vega-Lite editor](https://vega.github.io/editor/);
- render it later with `vl-convert vl2png -i ibm.json -o ibm.png`.

The [Integration Guide](../integration/rendering-and-display.md#embedding-in-a-web-page) shows a
complete web page built from this JSON.

## About the theme

All formats share the dark, high-contrast theme: light text, a transparent background,
green/red direction colors and distinct colors for up to four moving averages. Place images on a
dark background. To change the look, see [Theme](../reference/theme.md) and
[Building Specs](../integration/building-specs.md#restyling).
