# frozen_string_literal: true

module Dashboard
  # A full Vega (not Vega-Lite) specification, built as plain Ruby Hashes.
  #
  # One signal, `xdom`, is the visible time window. Wheel zoom and drag pan
  # on the chart, the overview brush (drag, move, resize), the range presets,
  # and clicks on the heatmap or the pattern list all write it; every
  # time-aligned panel, the volume profile, the regression, the Fibonacci
  # levels, the peer rebasing and the return statistics recompute from it.
  module Spec
    W        = 1180          # detail panel width
    HEADER   = 100
    GAP      = 18
    PANELS   = { price: 440, volume: 100, rsi: 100, macd: 120, osc: 115, rel: 130, dd: 90 }.freeze
    RX       = W + 120       # right column
    RW       = 380
    OV_H     = 64
    CELL     = 22
    HIST_H   = 170
    SC_H     = 200
    VP_W     = 170

    C = {
      text: "#f2f2f2", muted: "#9aa4b2", grid: "#262c36", border: "#2b323d", panel: "#11151c",
      up: "#2ee87a", down: "#ff4d5e", upDim: "#1d6b45", downDim: "#8a2c36",
      blue: "#4dc9ff", gold: "#ffc94d", violet: "#e08cff", orange: "#ff9f40", pink: "#ff6fae"
    }.freeze

    OSC = ["ADX / DMI", "Stochastic", "MFI", "CCI", "Williams %R", "ATR %", "OBV"].freeze

    module_function

    def panel_y(name)
      PANELS.keys.take_while { it != name }.sum { PANELS[it] + GAP }
    end

    def detail_h = PANELS.values.sum + (GAP * (PANELS.size - 1))
    def overview_y = HEADER + detail_h + 58
    def calendar_y = overview_y + OV_H + 78

    # ---- helpers ------------------------------------------------------------

    def s(expr) = { signal: expr }
    def v(value) = { value: value }
    def sf(scale, field, **opts) = { scale: scale, field: field, **opts }
    def tx = sf("x", "t")

    def text(x:, y:, text:, size: 13, color: C[:text], weight: "normal", align: "left", from: nil, opacity: nil, **extra)
      enc = { x: num(x), y: num(y), text: text.is_a?(Hash) ? text : v(text), fontSize: v(size),
              fill: color.is_a?(Hash) ? color : v(color), fontWeight: v(weight), align: v(align),
              baseline: v("alphabetic") }
      enc[:opacity] = s(opacity) if opacity
      mark = { type: "text", interactive: false, encode: { update: enc.merge(extra) } }
      mark[:from] = { data: from } if from
      mark
    end

    def num(x) = x.is_a?(Hash) ? x : v(x)

    # Vega (unlike Vega-Lite) has no labelExpr; axis label text goes through encode.
    def label_text(expr) = { labels: { update: { text: s(expr) } } }

    def line(data, field, scale, color, width: 2, dash: nil, opacity: "1", interpolate: "monotone")
      { type: "line", from: { data: data }, interactive: false,
        encode: { update: { x: tx, y: sf(scale, field), defined: s("isValid(datum['#{field}'])"),
                            stroke: color.is_a?(Hash) ? color : v(color), strokeWidth: v(width),
                            strokeDash: v(dash || [1, 0]), strokeOpacity: s(opacity),
                            interpolate: v(interpolate) } } }
    end

    def hrule(y, h_scale, color, dash: [4, 4], opacity: 0.6, width: 1)
      { type: "rule", interactive: false,
        encode: { update: { x: v(0), x2: s("W"), y: { scale: h_scale, value: y },
                            stroke: v(color), strokeDash: v(dash), strokeOpacity: v(opacity), strokeWidth: v(width) } } }
    end

    def crosshair(height)
      { type: "rule", from: { data: "hover" }, interactive: false,
        encode: { update: { x: tx, y: v(0), y2: v(height), stroke: v("#ffffff"), strokeOpacity: v(0.55),
                            strokeDash: v([4, 4]) } } }
    end

    def gradient(color, top: 0.45)
      rgb = color.delete("#").scan(/../).map { it.to_i(16) }.join(",")
      { gradient: "linear", x1: 0, y1: 0, x2: 0, y2: 1,
        stops: [{ offset: 0, color: "rgba(#{rgb},#{top})" }, { offset: 1, color: "rgba(#{rgb},0)" }] }
    end

    # ---- top level ----------------------------------------------------------

    def build(data)
      {
        "$schema": "https://vega.github.io/schema/vega/v6.json",
        description: "#{data[:meta][:ticker]} technical dashboard built from sqa market data",
        background: "transparent", padding: 12, autosize: "pad",
        width: RX + RW, height: calendar_y + (5 * CELL) + 20,
        config: config,
        signals: signals(data),
        data: datasets(data),
        scales: scales,
        marks: header_marks(data[:meta]) + [detail_group, overview_group, calendar_group] + side_marks(data[:meta])
      }
    end

    def config
      font = "Inter, -apple-system, Helvetica Neue, Arial, sans-serif"
      { text: { font: font }, title: { font: font },
        axis: { labelFont: font, labelColor: C[:muted], labelFontSize: 13, titleFont: font, titleColor: C[:muted],
                gridColor: C[:grid], domainColor: C[:border], tickColor: C[:border], titleFontSize: 13 } }
    end

    def toggle(name, label, value)
      { name: name, value: value, bind: { input: "checkbox", name: label, element: "#ctl-toggles" } }
    end

    PRESET = "[max(tExtent[0], preset === '1M' ? tExtent[1] - 30 * 864e5 : preset === '3M' ? tExtent[1] - 91 * 864e5 : " \
             "preset === '6M' ? tExtent[1] - 182 * 864e5 : preset === 'YTD' ? utc(utcyear(tExtent[1]), 0, 1) : tExtent[0]), tExtent[1]]"

    def signals(data)
      prices = data[:prices]
      [
        { name: "W", value: W },
        { name: "ticker", value: data[:meta][:ticker] },
        { name: "tExtent", value: [prices.first[:t], prices.last[:t]] },
        { name: "chartType", value: "Candles",
          bind: { input: "select", options: ["Candles", "Heikin-Ashi", "OHLC", "Line", "Area"], name: "Chart", element: "#ctl-type" } },
        { name: "preset", value: "1Y", bind: { input: "radio", options: %w[1M 3M 6M YTD 1Y], name: "Range", element: "#ctl-range" } },
        { name: "trend", value: "linear",
          bind: { input: "select", options: %w[none linear quad poly exp],
                  labels: ["None", "Linear ±2σ channel", "Quadratic", "Cubic", "Exponential"], name: "Trend", element: "#ctl-trend" } },
        { name: "osc", value: OSC.first, bind: { input: "select", options: OSC, name: "Oscillator", element: "#ctl-osc" } },
        toggle("showSMA", "SMA 20/50/200", true), toggle("showEMA", "EMA 9/21", false),
        toggle("showBB", "Bollinger 20,2", true), toggle("showSAR", "Parabolic SAR", false),
        toggle("showVP", "Volume profile", true), toggle("showFib", "Fibonacci", false),
        toggle("showPat", "Candle patterns", true), toggle("showCross", "MA crosses", true),
        { name: "presetDom", update: PRESET },
        { name: "xdom", update: "presetDom",
          on: [{ events: "@calCell:click", update: "clampRange([utc(utcyear(datum.t), utcmonth(datum.t), 1), utc(utcyear(datum.t), utcmonth(datum.t) + 1, 1) - 864e5], tExtent[0], tExtent[1])" },
               { events: "@patRow:click, @patHit:click", update: "clampRange([datum.t - 30 * 864e5, datum.t + 30 * 864e5], tExtent[0], tExtent[1])" }] },
        { name: "hoverT", value: nil },
        { name: "barW", update: "clamp(W * 0.68 / max(1, length(data('visible'))), 1, 18)" },
        { name: "rd", update: "length(data('hover')) ? data('hover')[0] : peek(data('visible'))" },
        { name: "lastRow", update: "peek(data('prices'))" },
        { name: "pyDom", update: "domain('py')" },
        { name: "regCoef", update: "length(data('regParams')) ? data('regParams')[0].coef : [0, 0]" },
        { name: "regR2", update: "length(data('regParams')) ? data('regParams')[0].rSquared : 0" },
        { name: "regSd", update: "length(data('regResid')) ? data('regResid')[0].sd : 0" },
        { name: "retStat", update: "length(data('retAgg')) ? data('retAgg')[0] : {mu: 0, sd: 1, n: 0, lo: -1, hi: 1}" },
        { name: "retExt", update: "[min(-1, floor(retStat.lo)), max(1, ceil(retStat.hi))]" },
        { name: "spanDays", update: "round((xdom[1] - xdom[0]) / 864e5)" }
      ]
    end

    # Each value is parenthesized so it can be embedded in larger expressions.
    def osc_expr(row)
      d = row
      { a: "(osc === 'ADX / DMI' ? #{d}.adx : osc === 'Stochastic' ? #{d}.stochK : osc === 'MFI' ? #{d}.mfi : " \
           "osc === 'CCI' ? #{d}.cci : osc === 'Williams %R' ? #{d}.willr : osc === 'ATR %' ? #{d}.natr : #{d}.obv)",
        b: "(osc === 'ADX / DMI' ? #{d}.pdi : osc === 'Stochastic' ? #{d}.stochD : null)",
        c: "(osc === 'ADX / DMI' ? #{d}.mdi : null)" }
    end

    # ---- data ---------------------------------------------------------------

    def in_view(field = "t") = "datum.#{field} >= xdom[0] && datum.#{field} <= xdom[1]"

    def datasets(data)
      price_data(data) + overlay_data(data) + analysis_data(data) + side_data(data)
    end

    def price_data(data)
      [
        { name: "prices", values: data[:prices], transform: [
          { type: "formula", as: "up", expr: "datum.c >= datum.o" },
          { type: "window", sort: { field: "t" }, ops: ["max"], fields: ["c"], as: ["peak"], frame: [nil, 0] },
          { type: "formula", as: "dd", expr: "datum.c / datum.peak - 1" },
          { type: "window", sort: { field: "t" }, ops: ["lag"], fields: ["macdHist"], as: ["histPrev"] }
        ] },
        { name: "visible", source: "prices", transform: [
          { type: "filter", expr: "datum.t >= xdom[0] - 864e5 && datum.t <= xdom[1] + 864e5" },
          # A filter re-appends tuples that re-enter it, so restore date order for peek() and line marks.
          { type: "collect", sort: { field: "t" } }
        ] },
        { name: "bars", source: "visible", transform: %w[o h l c].map do |k|
          { type: "formula", as: "b#{k}", expr: "chartType === 'Heikin-Ashi' ? datum.ha#{k.upcase} : datum.#{k}" }
        end + [{ type: "formula", as: "bup", expr: "datum.bc >= datum.bo" }] },
        { name: "hover", source: "visible", transform: [
          { type: "filter", expr: "hoverT != null" },
          { type: "formula", as: "dist", expr: "abs(datum.t - hoverT)" },
          { type: "window", sort: { field: "dist" }, ops: ["row_number"], as: ["rk"] },
          { type: "filter", expr: "datum.rk === 1" }
        ] },
        { name: "oscv", source: "visible", transform: osc_expr("datum").map { |as, expr| { type: "formula", as: as.to_s, expr: expr } } },
        { name: "oscRefsAll", values: [["ADX / DMI", 25], ["Stochastic", 20], ["Stochastic", 80], ["MFI", 20], ["MFI", 80],
                                        ["CCI", -100], ["CCI", 100], ["Williams %R", -20], ["Williams %R", -80]].map { { osc: it[0], v: it[1] } } },
        { name: "oscRefs", source: "oscRefsAll", transform: [{ type: "filter", expr: "datum.osc === osc" }] }
      ]
    end

    def overlay_data(data)
      [
        { name: "patternsAll", values: data[:patterns] },
        { name: "patVis", source: "patternsAll", transform: [{ type: "filter", expr: in_view }] },
        { name: "patMarks", source: "patVis", transform: [{ type: "filter", expr: "showPat" }] },
        { name: "patList", source: "patVis", transform: [
          { type: "window", sort: { field: "t", order: "descending" }, ops: ["row_number"], as: ["rn"] },
          { type: "filter", expr: "datum.rn <= 8" }
        ] },
        { name: "crosses", source: "prices", transform: [
          { type: "formula", as: "s1", expr: "isValid(datum.sma200) ? datum.sma50 - datum.sma200 : null" },
          { type: "formula", as: "s2", expr: "isValid(datum.sma50) ? datum.sma20 - datum.sma50 : null" },
          { type: "window", sort: { field: "t" }, ops: %w[lag lag], fields: %w[s1 s2], as: %w[p1 p2] },
          { type: "formula", as: "major", expr: "isValid(datum.p1) && isValid(datum.s1) && (datum.p1 < 0) !== (datum.s1 < 0)" },
          { type: "formula", as: "minor", expr: "isValid(datum.p2) && isValid(datum.s2) && (datum.p2 < 0) !== (datum.s2 < 0)" },
          { type: "filter", expr: "datum.major || datum.minor" },
          { type: "formula", as: "bull", expr: "datum.major ? datum.s1 > 0 : datum.s2 > 0" },
          { type: "formula", as: "kind", expr: "datum.major ? (datum.bull ? 'Golden Cross 50/200' : 'Death Cross 50/200') : (datum.bull ? 'Bullish Cross 20/50' : 'Bearish Cross 20/50')" }
        ] },
        { name: "crossVis", source: "crosses", transform: [{ type: "filter", expr: "showCross && #{in_view}" }] },
        { name: "macdX", source: "prices", transform: [
          { type: "formula", as: "s", expr: "datum.macd - datum.macdSig" },
          { type: "window", sort: { field: "t" }, ops: ["lag"], fields: ["s"], as: ["p"] },
          { type: "filter", expr: "isValid(datum.p) && (datum.p < 0) !== (datum.s < 0) && #{in_view}" }
        ] }
      ]
    end

    def analysis_data(data)
      volume_profile_data + fib_data + regression_data + peer_data(data)
    end

    def volume_profile_data
      [
        { name: "vp", source: "visible", transform: [
          { type: "formula", as: "tp", expr: "(datum.h + datum.l + datum.c) / 3" },
          { type: "bin", field: "tp", extent: s("pyDom"), maxbins: 32, nice: false, as: %w[b0 b1] },
          { type: "formula", as: "vu", expr: "datum.up ? datum.v : 0" },
          { type: "aggregate", groupby: %w[b0 b1], ops: %w[sum sum], fields: %w[v vu], as: %w[vol volU] },
          { type: "joinaggregate", ops: ["sum"], fields: ["vol"], as: ["total"] },
          { type: "window", sort: { field: "vol", order: "descending" }, ops: %w[sum row_number], fields: ["vol", nil],
            as: %w[cum rank], frame: [nil, 0] },
          { type: "formula", as: "inVA", expr: "datum.cum - datum.vol < 0.7 * datum.total" }
        ] },
        { name: "vpVA", source: "vp", transform: [
          { type: "filter", expr: "datum.inVA" },
          { type: "aggregate", ops: %w[min max], fields: %w[b0 b1], as: %w[val vah] }
        ] },
        { name: "vpPOC", source: "vp", transform: [
          { type: "filter", expr: "datum.rank === 1" },
          { type: "formula", as: "mid", expr: "(datum.b0 + datum.b1) / 2" }
        ] }
      ]
    end

    def fib_data
      [{ name: "fib", source: "visible", transform: [
        { type: "aggregate", ops: %w[min max argmin argmax], fields: %w[l h l h], as: %w[lo hi loRow hiRow] },
        { type: "formula", as: "upTrend", expr: "datum.loRow.t < datum.hiRow.t" },
        { type: "formula", as: "lv", expr: "[0, 0.236, 0.382, 0.5, 0.618, 0.786, 1]" },
        { type: "flatten", fields: ["lv"] },
        { type: "formula", as: "p", expr: "datum.upTrend ? datum.hi - (datum.hi - datum.lo) * datum.lv : datum.lo + (datum.hi - datum.lo) * datum.lv" },
        { type: "filter", expr: "showFib" }
      ] }]
    end

    def regression_data
      [
        { name: "regBase", source: "visible", transform: [
          { type: "formula", as: "xd", expr: "(datum.t - tExtent[0]) / 864e5" }
        ] },
        { name: "regLine", source: "regBase", transform: [
          { type: "regression", x: "xd", y: "c", method: s("trend === 'none' ? 'linear' : trend"), order: 3, as: %w[xd yc] },
          { type: "formula", as: "t", expr: "tExtent[0] + datum.xd * 864e5" },
          { type: "filter", expr: "trend !== 'none'" }
        ] },
        { name: "regParams", source: "regBase", transform: [
          { type: "regression", x: "xd", y: "c", method: "linear", params: true }
        ] },
        { name: "regResid", source: "regBase", transform: [
          { type: "formula", as: "res", expr: "datum.c - (regCoef[0] + regCoef[1] * datum.xd)" },
          { type: "aggregate", ops: ["stdev"], fields: ["res"], as: ["sd"] }
        ] },
        { name: "regChan", source: "regBase", transform: [
          { type: "aggregate", ops: %w[min max], fields: %w[xd xd], as: %w[x0 x1] },
          { type: "formula", as: "pts", expr: "[datum.x0, datum.x1]" },
          { type: "flatten", fields: ["pts"] },
          { type: "formula", as: "t", expr: "tExtent[0] + datum.pts * 864e5" },
          { type: "formula", as: "mid", expr: "regCoef[0] + regCoef[1] * datum.pts" },
          { type: "formula", as: "upper", expr: "datum.mid + 2 * regSd" },
          { type: "formula", as: "lower", expr: "datum.mid - 2 * regSd" },
          { type: "filter", expr: "trend === 'linear'" }
        ] }
      ]
    end

    def peer_data(data)
      [
        { name: "peers", values: data[:peers] },
        { name: "visPeers", source: "peers", transform: [
          { type: "filter", expr: in_view },
          { type: "window", groupby: ["sym"], sort: { field: "t" }, ops: ["first_value"], fields: ["c"], as: ["base"] },
          { type: "formula", as: "perf", expr: "datum.c / datum.base - 1" }
        ] },
        { name: "peerLast", source: "visPeers", transform: [
          { type: "aggregate", groupby: ["sym"], ops: ["argmax"], fields: ["t"], as: ["row"] },
          { type: "formula", as: "perf", expr: "datum.row.perf" },
          { type: "formula", as: "order", expr: "indexof(domain('peerColor'), datum.sym)" }
        ] },
        { name: "peerHover", source: "visPeers", transform: [{ type: "filter", expr: "isValid(rd) && datum.t === rd.t && length(data('hover')) > 0" }] }
      ]
    end

    def side_data(data)
      returns_data + scatter_data + calendar_data + [
        { name: "snapshot", values: data[:snapshot] },
        { name: "ratings", values: data[:ratings], transform: [
          { type: "joinaggregate", ops: ["sum"], fields: ["n"], as: ["total"] },
          { type: "formula", as: "w", expr: "datum.n * (datum.order + 1)" },
          { type: "joinaggregate", ops: ["sum"], fields: ["w"], as: ["wsum"] },
          { type: "window", sort: { field: "order" }, ops: ["sum"], fields: ["n"], as: ["cum"], frame: [nil, 0] },
          { type: "formula", as: "x0", expr: "(datum.cum - datum.n) / datum.total" },
          { type: "formula", as: "x1", expr: "datum.cum / datum.total" }
        ] },
        { name: "gauges", values: [
          { key: "rsi", label: "RSI (14)", max: 100, lo: 30, hi: 70, loColor: C[:up], hiColor: C[:down], x: 0 },
          { key: "pos52", label: "52-week range", max: 100, lo: 20, hi: 80, loColor: C[:down], hiColor: C[:up], x: RW / 3 },
          { key: "adx", label: "ADX trend", max: 60, lo: 20, hi: 40, loColor: C[:muted], hiColor: C[:gold], x: RW * 2 / 3 }
        ] },
        { name: "gaugeZones", values: [
          ["rsi", 0, 30, C[:up]], ["rsi", 30, 70, "#3a4250"], ["rsi", 70, 100, C[:down]],
          ["pos52", 0, 20, C[:down]], ["pos52", 20, 80, "#3a4250"], ["pos52", 80, 100, C[:up]],
          ["adx", 0, 20, "#3a4250"], ["adx", 20, 40, C[:blue]], ["adx", 40, 60, C[:gold]]
        ].map { |g, from, to, color| { g: g, from: from, to: to, color: color } } }
      ]
    end

    def returns_data
      [
        { name: "retBase", source: "visible", transform: [{ type: "filter", expr: "isValid(datum.ret)" }] },
        { name: "retAgg", source: "retBase", transform: [
          { type: "aggregate", ops: %w[mean stdev count min max], fields: %w[ret ret ret ret ret], as: %w[mu sd n lo hi] }
        ] },
        { name: "retHist", source: "retBase", transform: [
          { type: "bin", field: "ret", extent: s("retExt"), maxbins: 40, signal: "retBins", as: %w[b0 b1] },
          { type: "aggregate", groupby: %w[b0 b1], ops: ["count"], as: ["count"] }
        ] },
        { name: "retKde", source: "retBase", transform: [
          { type: "kde", field: "ret", extent: s("retExt"), steps: 160, counts: true, as: %w[value density] },
          { type: "formula", as: "y", expr: "datum.density * retBins.step" }
        ] },
        { name: "retNorm", transform: [
          { type: "sequence", start: 0, stop: 161, as: "k" },
          { type: "formula", as: "x", expr: "retExt[0] + datum.k * (retExt[1] - retExt[0]) / 160" },
          { type: "formula", as: "y",
            expr: "retStat.n * retBins.step * exp(-0.5 * pow((datum.x - retStat.mu) / retStat.sd, 2)) / (retStat.sd * sqrt(2 * PI))" }
        ] }
      ]
    end

    def scatter_data
      [
        { name: "rv", source: "visible", transform: [{ type: "filter", expr: "isValid(datum.ret) && isValid(datum.rvol) && datum.rvol > 0" }] },
        { name: "density", source: "rv", transform: [
          { type: "kde2d", size: [RW, SC_H], x: { expr: "scale('sx', datum.ret)" }, y: { expr: "scale('sy', datum.rvol)" },
            bandwidth: [26, 26], as: "grid" }
        ] },
        { name: "contours", source: "density", transform: [{ type: "isocontour", field: "grid", levels: 7 }] }
      ]
    end

    def calendar_data
      week0 = "(tExtent[0] - utcday(tExtent[0]) * 864e5)"
      [
        { name: "cal", source: "prices", transform: [
          { type: "formula", as: "wk", expr: "floor((datum.t - #{week0}) / 6048e5)" },
          { type: "formula", as: "dow", expr: "utcday(datum.t)" },
          { type: "formula", as: "mo", expr: "utcmonth(datum.t)" },
          { type: "formula", as: "yr", expr: "utcyear(datum.t)" },
          { type: "formula", as: "inView", expr: in_view }
        ] },
        { name: "calMonths", source: "cal", transform: [
          { type: "aggregate", groupby: %w[yr mo], ops: %w[min min], fields: %w[wk t], as: %w[w t0] }
        ] },
        { name: "weekdays", values: %w[Mon Tue Wed Thu Fri].each_with_index.map { |d, i| { d: i + 1, label: d } } }
      ]
    end

    # ---- scales -------------------------------------------------------------

    def scales
      [
        { name: "x", type: "utc", domain: s("xdom"), range: [0, s("W")] },
        { name: "xo", type: "utc", domain: s("tExtent"), range: [0, s("W")] },
        { name: "py", type: "linear", domain: { data: "visible", fields: %w[l h] }, zero: false, nice: false, padding: 14, range: [PANELS[:price], 0] },
        { name: "pv", type: "linear", domain: { data: "visible", field: "v" }, zero: true, nice: true, range: [PANELS[:volume], 0] },
        { name: "pobv", type: "linear", domain: { data: "visible", field: "obv" }, zero: false, padding: 8, range: [PANELS[:volume], 0] },
        { name: "prsi", type: "linear", domain: [0, 100], range: [PANELS[:rsi], 0] },
        { name: "pmacd", type: "linear", domain: { data: "visible", fields: %w[macd macdSig macdHist] }, nice: true, zero: true, range: [PANELS[:macd], 0] },
        { name: "posc", type: "linear", nice: true, zero: false, range: [PANELS[:osc], 0],
          domain: { fields: [{ data: "oscv", field: "a" }, { data: "oscv", field: "b" }, { data: "oscv", field: "c" }, { data: "oscRefs", field: "v" }] } },
        { name: "prel", type: "linear", domain: { data: "visPeers", field: "perf" }, nice: true, zero: true, range: [PANELS[:rel], 0] },
        { name: "pdd", type: "linear", domain: { data: "visible", field: "dd" }, domainMax: 0, nice: true, range: [PANELS[:dd], 0] },
        { name: "peerColor", type: "ordinal", domain: { data: "peers", field: "sym" }, range: [C[:up], C[:blue], C[:gold], C[:violet], C[:orange]] },
        { name: "vx", type: "linear", domain: { data: "vp", field: "vol" }, zero: true, range: [0, VP_W] },
        { name: "yo", type: "linear", domain: { data: "prices", field: "c" }, zero: false, range: [OV_H, 0] },
        { name: "calColor", type: "linear", domain: [-6, 0, 6], range: [C[:down], "#1b2029", C[:up]], clamp: true, interpolate: "rgb" },
        { name: "hx", type: "linear", domain: s("retExt"), range: [0, RW] },
        { name: "hy", type: "linear", domain: { fields: [{ data: "retHist", field: "count" }, { data: "retKde", field: "y" }] }, nice: true, range: [HIST_H, 0] },
        { name: "sx", type: "linear", domain: { data: "rv", field: "ret" }, nice: true, zero: false, range: [0, RW] },
        { name: "sy", type: "log", base: 2, domain: { data: "rv", field: "rvol" }, nice: true, range: [SC_H, 0] },
        { name: "contourColor", type: "linear", domain: { data: "contours", field: "contour.value" }, range: ["#1e3a52", C[:blue]], zero: true },
        { name: "rateColor", type: "ordinal", domain: ["Strong Buy", "Buy", "Hold", "Sell", "Strong Sell"],
          range: ["#14b866", C[:up], C[:gold], C[:orange], C[:down]] },
        { name: "rx", type: "linear", domain: [0, 1], range: [0, RW] }
      ]
    end
  end
end

require_relative "dashboard_marks"
require_relative "dashboard_side"
