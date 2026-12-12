# SQA::Chart::Theme

A dark, high-contrast Vega-Lite theme with a transparent background, sized to be read at a glance
in a terminal.

## Colors

| Constant | Value | Used for |
|---|---|---|
| `FOREGROUND` | `#f2f2f2` | titles, axis labels, legend text, the close line |
| `MUTED` | `#b0b0b0` | subtitles, axis domain and ticks |
| `GRID` | `#3c3c3c` | grid lines |
| `UP` | `#2ee87a` | candles and volume when close ≥ open |
| `DOWN` | `#ff4d5e` | candles and volume when close < open |
| `SERIES` | `#4dc9ff #ffc94d #e08cff #ff9f40` | moving averages, in order |

With more than four averages, Vega-Lite reuses colors — keep to four for a readable chart.

## `Theme.config → Hash`

The Vega-Lite `config` block placed in every spec:

| Section | Settings |
|---|---|
| `background` | `transparent` |
| `view` | no outline stroke |
| `title` | `FOREGROUND` 22 px, subtitle `MUTED` 15 px, anchored left |
| `axis` | `FOREGROUND` labels 14 px and titles 15 px, `GRID` grid, `MUTED` domain and ticks |
| `legend` | `FOREGROUND` 15 px labels, 4 px symbol strokes, horizontal at top-left |

Returns a new Hash on every call, so changing one spec's config never affects another.

## Restyling

Change a built spec's `config`, or merge your own over `Theme.config` when you build specs yourself:

```ruby
config = SQA::Chart::Theme.config
config["axis"]["labelFontSize"] = 18
spec = my_spec.merge("config" => config)
```

See [Building Specs](../integration/building-specs.md#restyling) for a complete light-page
example.
