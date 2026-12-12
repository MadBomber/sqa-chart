# API Reference

Everything sqa-chart defines lives under the `SQA::Chart` namespace. `require "sqa/chart"` loads
all of it, and loads `sqa` too.

| Constant | Kind | Purpose |
|---|---|---|
| [`SQA::Chart`](chart.md) | module | `show` and `display` one-call helpers, `Error`, `VERSION` |
| [`SQA::Chart::PriceChart`](price-chart.md) | class | A ticker's chart window, records, title and spec |
| [`SQA::Chart::Series`](series.md) | module (functions) | Store rows → chart records; moving averages |
| [`SQA::Chart::Spec`](spec.md) | module (functions) | Chart records → Vega-Lite spec |
| [`SQA::Chart::Theme`](theme.md) | module | Colors and the Vega-Lite `config` block |
| [`SQA::Chart::Renderer`](renderer.md) | class | Spec → file, through `vl-convert` |
| [`SQA::Chart::Terminal`](terminal.md) | class | Image → iTerm2, through `imgcat` |
| [`SQA::Chart::CLI`](cli.md) | class | The `sqa-chart` command |
| [`SQA::Chart::LaunchBundle`](launch-bundle.md) | module (functions) | Bundle activation for `bin/sqa-chart` |

## Conventions

- **Hashes use String keys** throughout — store rows, chart records and specs — so they serialize
  to JSON unchanged.
- **Records are oldest-first**, as sqa's store returns them.
- **Tickers are case-insensitive.** `PriceChart` lower-cases them for the store and upper-cases
  them for titles and messages.
- **One error class.** Every anticipated failure raises `SQA::Chart::Error` with a message meant
  for end users.
- **Collaborators are injectable.** The market, renderer and terminal can each be replaced with any
  object that answers the same methods — see [Testing Integrations](../integration/testing.md).
- **Module functions are pure.** `Series` and `Spec` read nothing but their arguments, so each can
  be called and tested in isolation.
