## [Unreleased]

## [0.3.0] - 2026-12-21

- Dashboard: Donchian 20, KAMA 30 and LinReg 20 toggles over the price
  (off by default, their values on a second legend line), and Aroon and
  LinReg slope in the Oscillator menu, with reference lines at 30/70 and 0.

- Indicators `donchian` (channel over the previous N days, so a breakout
  closes above it), `linearreg` (regression line over the price) and
  `linearreg_slope` (a panel with a zero line). An indicator's period is
  now only a trailing number, so names may contain underscores.

## [0.2.0] - 2026-12-21

- Indicators on price charts: `PriceChart.new(..., indicators: %w[bbands rsi macd])`
  and `sqa-chart --indicators` (`-i`). Bollinger Bands, EMA and KAMA are drawn
  over the price, Parabolic SAR as dots; RSI, MACD (with its histogram),
  Stochastic, ADX with +DI/-DI, ATR, OBV, CCI, Williams %R, MFI and Aroon get
  a panel each between the price and the volume, with dashed lines at their
  customary levels. Names take a period: `rsi_21`. Computed with sqa-tai
  (`SQA::Chart::Indicators`); drawn by `SQA::Chart::IndicatorSpec`.
- Legends sit above their panel rather than over the lines, and the theme
  has eight series colors instead of four.
- `Spec.build` takes `type:`, `sma_periods:` and `indicators:` through
  `Spec.panels`.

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
