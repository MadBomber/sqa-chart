## [Unreleased]

## [0.1.1] - 2026-12-13

- Require `sqa >= 0.0.39`, the first released `sqa` backed by the SQLite
  market store.

- `SQA::Chart::Dashboard`: an interactive, single-page Vega technical
  dashboard for any ticker over the last N calendar days (default 365),
  grown from the NVDA example. Range buttons, the calendar heatmap and the
  snapshot labels adapt to the window; short histories show "-" rather than
  failing. Writes HTML, or the bare Vega spec for a `.json` path.
- `sqa-chart --dashboard` (`-D`) with `--peers`, `--[no-]open` and `--refresh`.
  `--days` now defaults to 180 for charts and 365 for dashboards.
- `Dashboard.refresh` / `--refresh`: opt-in update of the store through
  `SQA::Stock`; nothing is downloaded otherwise.

## [0.1.0]

- Initial experiment: candlestick and line charts with SMA overlays and a
  volume panel, built as Vega-Lite specs from sqa's market store, rendered by
  vl-convert, and displayed in iTerm2 via imgcat (`sqa-chart` executable).
