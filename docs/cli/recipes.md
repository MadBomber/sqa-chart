# Recipes

Practical ways to put `sqa-chart` to work. All of them use only the options described in the
[Command Reference](usage.md).

## Look at a whole watchlist

Chart several tickers, one after another, at a size that leaves room to scroll:

```bash
sqa-chart AAPL MSFT NVDA AMD -d 90 -W 70%
```

From a file of symbols (one per line):

```bash
sqa-chart $(cat watchlist.txt) -d 180
```

## Compare windows for one stock

```bash
for days in 30 180 730; do
  sqa-chart IBM -d $days -t $([ $days -gt 400 ] && echo line || echo candle)
done
```

## Long-term trend with classic averages

The 50- and 200-day averages are the usual long-term pair; a line keeps a multi-year chart
readable:

```bash
sqa-chart KO -t line -d 1825 -s 50,200
```

## Clean price action

Turn the averages off to see only the candles and volume:

```bash
sqa-chart MCD -d 90 -s none
```

<figure class="chart-frame" markdown>
  ![MCD candlesticks without moving averages](../assets/images/mcd-plain.svg)
  <figcaption>sqa-chart MCD -d 90 -s none</figcaption>
</figure>

## Export a whole watchlist

`--output` takes one ticker at a time; loop in the shell to export many:

```bash
mkdir -p charts
for t in IBM KO MCD; do
  sqa-chart "$t" -d 180 -o "charts/$(echo "$t" | tr A-Z a-z).svg" || echo "skipped $t"
done
```

Because `sqa-chart` exits `1` on failure, `|| echo` keeps the loop going past a ticker with no
stored prices.

## Charts for a Markdown report

SVG keeps text sharp at any size and is small enough to commit next to a report:

```bash
sqa-chart IBM -d 120 -o docs/ibm.svg
```

```markdown
![IBM, last 120 days](ibm.svg)
```

!!! note "Dark theme"
    Charts use light text on a transparent background. Put them on a dark page, or in a dark
    container, or the labels will be hard to read on white.

## A self-contained web page

```bash
sqa-chart IBM -o ibm.html && open ibm.html
```

The HTML file loads Vega from a CDN and renders the chart in the browser, so the reader can hover
and zoom with Vega's default tooling. See [Output Formats](output-formats.md#html).

## Hand the spec to the Vega editor

```bash
sqa-chart IBM -d 60 -o ibm.json
```

Paste the JSON into the [Vega-Lite editor](https://vega.github.io/editor/) to experiment with
marks, colors and layout, then port the change back — see
[Building Specs](../integration/building-specs.md).

## Use it in a script

Exit codes make `sqa-chart` easy to guard:

```bash
if sqa-chart "$TICKER" -o "/tmp/$TICKER.png"; then
  echo "chart ready"
else
  echo "no chart for $TICKER" >&2
fi
```
