# frozen_string_literal: true

module Dashboard
  # Header, the seven time-aligned panels, the overview brush and the
  # calendar heatmap.
  module Spec
    module_function

    # ---- header -------------------------------------------------------------

    READOUT = [
      ["", "utcFormat(rd.t, '%a %b %d, %Y')", 0, C[:text]],
      ["O", "format(rd.o, ',.2f')", 215, C[:text]],
      ["H", "format(rd.h, ',.2f')", 315, C[:text]],
      ["L", "format(rd.l, ',.2f')", 415, C[:text]],
      ["C", "format(rd.c, ',.2f')", 515, C[:text]],
      ["Chg", "isValid(rd.ret) ? format(rd.ret / 100, '+.2%') : '—'", 615, "chg"],
      ["Vol", "format(rd.v, '.3~s')", 735, C[:text]],
      ["RVol", "isValid(rd.rvol) ? format(rd.rvol, '.2f') + '×' : '—'", 845, C[:text]],
      ["RSI", "format(rd.rsi, '.1f')", 960, C[:text]],
      ["ATR", "format(rd.atr, '.2f')", 1050, C[:text]]
    ].freeze

    def header_marks(meta)
      tone = meta[:changePct].negative? ? C[:down] : C[:up]
      sub = [meta[:sector], meta[:industry], meta[:exchange], "Daily · last bar #{meta[:asOf]}"].compact.join("  ·  ")
      [
        text(x: 0, y: 36, text: meta[:ticker], size: 36, weight: 800),
        text(x: 118, y: 33, text: meta[:name], size: 20, color: C[:muted]),
        text(x: 118, y: 56, text: sub, size: 14, color: C[:muted]),
        text(x: W, y: 36, text: format("%.2f", meta[:last]), size: 32, weight: 800, align: "right", dx: v(-215)),
        text(x: W, y: 36, text: format("%+.2f  (%+.2f%%)", meta[:change], meta[:changePct]), size: 22, weight: 700,
             color: tone, align: "right"),
        text(x: W, y: 58, text: "Wheel to zoom · drag to pan · double-click to reset", size: 13, color: C[:muted], align: "right")
      ] + readout_marks
    end

    def readout_marks
      READOUT.flat_map do |label, expr, x, color|
        fill = color == "chg" ? s("isValid(rd.ret) && rd.ret < 0 ? '#{C[:down]}' : '#{C[:up]}'") : color
        value_x = label.empty? ? x : x + (label.length * 9) + 8
        marks = [text(x: value_x, y: 88, text: s("isValid(rd) ? #{expr} : ''"), size: 16, weight: 700, color: fill)]
        marks.unshift(text(x: x, y: 88, text: label, size: 14, color: C[:muted])) unless label.empty?
        marks
      end
    end

    # ---- detail panels ------------------------------------------------------

    def detail_group
      { type: "group", name: "detail",
        encode: { enter: { x: v(0), y: v(HEADER), width: s("W"), height: v(detail_h), fill: v("transparent"), cursor: v("crosshair") } },
        signals: detail_signals,
        marks: [price_panel, volume_panel, rsi_panel, macd_panel, osc_panel, rel_panel, dd_panel] }
    end

    def detail_signals
      [
        { name: "zc", value: 0, on: [{ events: "scope:wheel", update: "time(invert('x', clamp(x(), 0, W)))" }] },
        { name: "zf", value: 1, on: [{ events: "scope:wheel!", force: true, update: "pow(1.0018, event.deltaY * pow(16, event.deltaMode))" }] },
        { name: "pDown", value: nil, on: [{ events: "scope:mousedown", update: "[x(), time(xdom[0]), time(xdom[1])]" },
                                          { events: "window:mouseup", update: "null" }] },
        { name: "pDelta", value: 0, on: [{ events: "[scope:mousedown, window:mouseup] > window:mousemove!", update: "pDown ? x() - pDown[0] : 0" }] },
        { name: "xdom", push: "outer", on: [
          { events: { signal: "zf" },
            update: "(time(xdom[1]) - time(xdom[0])) * zf < 10 * 864e5 ? xdom : " \
                    "clampRange([zc + (time(xdom[0]) - zc) * zf, zc + (time(xdom[1]) - zc) * zf], tExtent[0], tExtent[1])" },
          { events: { signal: "pDelta" },
            update: "pDown && pDelta !== 0 ? clampRange([pDown[1] - pDelta * (pDown[2] - pDown[1]) / W, " \
                    "pDown[2] - pDelta * (pDown[2] - pDown[1]) / W], tExtent[0], tExtent[1]) : xdom" },
          { events: "scope:dblclick", update: "slice(tExtent)" }
        ] },
        { name: "hoverT", push: "outer", on: [
          { events: "scope:mousemove", update: "time(invert('x', clamp(x(), 0, W)))" },
          { events: "scope:mouseout", update: "inrange(x(), [1, W - 1]) && inrange(y(), [1, #{detail_h - 1}]) ? hoverT : null" }
        ] }
      ]
    end

    # A panel: background, axes, a clipped layer for the data marks, then
    # overlays (titles, tags) that may sit outside the plot area.
    def panel(name, axes:, marks:, overlays: [], x_labels: false)
      h = PANELS[name]
      { type: "group", name: "pnl_#{name}",
        encode: { enter: { y: v(panel_y(name)), width: s("W"), height: v(h), fill: v(C[:panel]),
                           stroke: v(C[:border]), cornerRadius: v(6) } },
        axes: [x_axis(x_labels)] + axes,
        marks: [{ type: "group", encode: { enter: { width: s("W"), height: v(h), clip: v(true) } },
                  marks: marks + [crosshair(h)] }] + overlays }
    end

    def x_axis(labels)
      { orient: "bottom", scale: "x", grid: true, labels: labels, ticks: labels, domain: false, tickCount: s("ceil(W / 130)"),
        format: s("spanDays > 200 ? '%b %Y' : '%b %d'"), formatType: "utc", labelFontSize: 14, labelPadding: 6, zindex: 0 }
    end

    def y_axis(scale, **opts)
      { orient: "right", scale: scale, grid: true, gridOpacity: 0.6, offset: 4, tickCount: 5, labelFontSize: 13, domain: false, **opts }
    end

    def legend_item(x, label, value_expr, color, show = "true")
      text(x: x, y: 18, text: s("#{show} ? '#{label} ' + (#{value_expr}) : '#{label} (off)'"), size: 13, weight: 700,
           color: color, opacity: "#{show} ? 1 : 0.4")
    end

    def panel_title(label, x: 10)
      text(x: x, y: 18, text: label, size: 13, weight: 800, color: C[:muted])
    end

    def value_tag(scale, expr, color, height, data: nil)
      y = "clamp(scale('#{scale}', #{expr}), 10, #{height - 10})"
      rect = { type: "rect", interactive: false,
               encode: { update: { x: s("W + 1"), width: v(64), y: s("#{y} - 11"), height: v(22), fill: color.is_a?(Hash) ? color : v(color),
                                   cornerRadius: v(3) } } }
      label = text(x: s("W + 6"), y: s("#{y} + 5"), text: s("format(#{expr}, ',.2f')"), size: 13, weight: 800, color: "#0b0e14")
      [rect, label].each { it[:from] = { data: data } if data }
    end

    # ---- price --------------------------------------------------------------

    def price_panel
      h = PANELS[:price]
      panel(:price,
            axes: [y_axis("py", format: ",.2f", tickCount: 8)],
            marks: [watermark] + volume_profile_marks + bollinger_marks + fib_marks + regression_marks +
                   candle_marks + ma_marks + sar_marks + last_price_line + cross_marks + pattern_marks + [hover_hline],
            overlays: price_legend + value_tag("py", "lastRow.c", s("lastRow.up ? '#{C[:up]}' : '#{C[:down]}'"), h) +
                      value_tag("py", "datum.c", "#f2f2f2", h, data: "hover"))
    end

    def watermark
      text(x: s("W / 2"), y: PANELS[:price] / 2 + 40, text: s("ticker"), size: 140, weight: 900,
           color: "#ffffff", align: "center", fillOpacity: v(0.035))
    end

    def volume_profile_marks
      tip = s("{'Price': format(datum.b0, ',.2f') + ' – ' + format(datum.b1, ',.2f'), 'Volume': format(datum.vol, '.3~s'), " \
              "'Up volume': format(datum.volU / datum.vol, '.0%'), 'Value area (70%)': datum.inVA ? 'yes' : 'no'}")
      opacity = "showVP ? (datum.inVA ? 0.38 : 0.16) : 0"
      bar = lambda do |x_expr, color|
        { type: "rect", from: { data: "vp" },
          encode: { update: { x: s(x_expr), x2: s("W"), y: sf("py", "b1"), y2: sf("py", "b0", offset: -1),
                              fill: v(color), fillOpacity: s(opacity), tooltip: s("showVP ? #{tip.fetch(:signal)} : null") } } }
      end
      poc = { type: "rule", from: { data: "vpPOC" }, interactive: false,
              encode: { update: { x: v(0), x2: s("W"), y: sf("py", "mid"), stroke: v(C[:gold]), strokeDash: v([2, 3]),
                                  strokeWidth: v(1.5), strokeOpacity: s("showVP ? 0.9 : 0") } } }
      va = %w[val vah].map do |f|
        { type: "rule", from: { data: "vpVA" }, interactive: false,
          encode: { update: { x: s("W - #{VP_W}"), x2: s("W"), y: sf("py", f), stroke: v(C[:muted]), strokeDash: v([3, 3]),
                              strokeOpacity: s("showVP ? 0.8 : 0") } } }
      end
      labels = [text(from: "vpPOC", x: s("W - #{VP_W + 8}"), y: sf("py", "mid", offset: 4), text: s("'POC ' + format(datum.mid, ',.2f')"),
                     size: 12, weight: 700, color: C[:gold], align: "right", opacity: "showVP ? 1 : 0")] +
               [["vah", "VAH"], ["val", "VAL"]].map do |f, l|
                 text(from: "vpVA", x: s("W - #{VP_W + 8}"), y: sf("py", f, offset: 4), text: s("'#{l} ' + format(datum.#{f}, ',.2f')"),
                      size: 12, color: C[:muted], align: "right", opacity: "showVP ? 1 : 0")
               end
      [bar.call("W - scale('vx', datum.vol)", C[:down]), bar.call("W - scale('vx', datum.volU)", C[:up]), poc] + va + labels
    end

    def bollinger_marks
      band = { type: "area", from: { data: "visible" }, interactive: false,
               encode: { update: { x: tx, y: sf("py", "bbU"), y2: sf("py", "bbL"), defined: s("isValid(datum.bbU)"),
                                   fill: v(C[:blue]), fillOpacity: s("showBB ? 0.07 : 0"), interpolate: v("monotone") } } }
      [band] + %w[bbU bbL].map { line("visible", it, "py", C[:blue], width: 1, opacity: "showBB ? 0.55 : 0") } +
        [line("visible", "bbM", "py", C[:blue], width: 1, dash: [2, 3], opacity: "showBB ? 0.4 : 0")]
    end

    def fib_marks
      color = "datum.lv === 0.618 || datum.lv === 0.382 ? '#{C[:gold]}' : '#{C[:violet]}'"
      [{ type: "rule", from: { data: "fib" }, interactive: false,
         encode: { update: { x: v(0), x2: s("W"), y: sf("py", "p"), stroke: s(color), strokeOpacity: v(0.75),
                             strokeDash: v([6, 4]), strokeWidth: s("datum.lv === 0.618 ? 2 : 1") } } },
       text(from: "fib", x: 8, y: sf("py", "p", offset: -4), text: s("format(datum.lv, '.1%') + '   ' + format(datum.p, ',.2f')"),
            size: 12, weight: 700, color: s(color))]
    end

    def regression_marks
      chan = { type: "area", from: { data: "regChan" }, interactive: false,
               encode: { update: { x: tx, y: sf("py", "upper"), y2: sf("py", "lower"), fill: v("#ffffff"), fillOpacity: v(0.045) } } }
      edges = %w[upper lower].map { line("regChan", it, "py", "#ffffff", width: 1, dash: [3, 4], opacity: "0.45", interpolate: "linear") }
      curve = { type: "line", from: { data: "regLine" }, interactive: false,
                encode: { update: { x: tx, y: sf("py", "yc"), stroke: v("#ffffff"), strokeWidth: v(1.8), strokeDash: v([8, 5]),
                                    strokeOpacity: v(0.8) } } }
      [chan] + edges + [curve]
    end

    def candle_marks
      candles = "chartType === 'Candles' || chartType === 'Heikin-Ashi'"
      dir = s("datum.bup ? '#{C[:up]}' : '#{C[:down]}'")
      wick = { type: "rule", from: { data: "bars" }, interactive: false,
               encode: { update: { x: tx, y: sf("py", "bl"), y2: sf("py", "bh"), stroke: dir, strokeWidth: s("barW > 6 ? 1.5 : 1"),
                                   strokeOpacity: s("#{candles} || chartType === 'OHLC' ? 1 : 0") } } }
      body = { type: "rect", from: { data: "bars" }, interactive: false,
               encode: { update: { xc: tx, width: s("barW"), y: sf("py", "bo"), y2: sf("py", "bc"), fill: dir, stroke: dir,
                                   strokeWidth: v(1), opacity: s("#{candles} ? 1 : 0") } } }
      ticks = [["bo", "-barW / 2"], ["bc", "barW / 2"]].map do |field, offset|
        { type: "rule", from: { data: "bars" }, interactive: false,
          encode: { update: { x: tx, x2: sf("x", "t", offset: s(offset)), y: sf("py", field), stroke: dir, strokeWidth: v(1.5),
                              strokeOpacity: s("chartType === 'OHLC' ? 1 : 0") } } }
      end
      area = { type: "area", from: { data: "visible" }, interactive: false,
               encode: { update: { x: tx, y: sf("py", "c"), y2: v(PANELS[:price]), fill: v(gradient(C[:blue], top: 0.35)),
                                   opacity: s("chartType === 'Area' ? 1 : 0"), interpolate: v("linear") } } }
      [area, wick, body] + ticks +
        [line("visible", "c", "py", C[:text], width: 2.2, opacity: "chartType === 'Line' || chartType === 'Area' ? 1 : 0", interpolate: "linear")]
    end

    def ma_marks
      [line("visible", "sma20", "py", C[:blue], opacity: "showSMA ? 1 : 0"),
       line("visible", "sma50", "py", C[:gold], opacity: "showSMA ? 1 : 0"),
       line("visible", "sma200", "py", C[:violet], width: 2.5, opacity: "showSMA ? 1 : 0"),
       line("visible", "ema9", "py", C[:orange], width: 1.5, dash: [5, 3], opacity: "showEMA ? 1 : 0"),
       line("visible", "ema21", "py", C[:pink], width: 1.5, dash: [5, 3], opacity: "showEMA ? 1 : 0")]
    end

    def sar_marks
      [{ type: "symbol", from: { data: "visible" }, interactive: false,
         encode: { update: { x: tx, y: sf("py", "sar"), shape: v("circle"), size: s("barW > 5 ? 14 : 6"),
                             fill: s("datum.sar < datum.c ? '#{C[:up]}' : '#{C[:down]}'"), opacity: s("showSAR ? 0.9 : 0") } } }]
    end

    def last_price_line
      [{ type: "rule", interactive: false,
         encode: { update: { x: v(0), x2: s("W"), y: s("scale('py', lastRow.c)"), strokeDash: v([2, 2]), strokeOpacity: v(0.8),
                             stroke: s("lastRow.up ? '#{C[:up]}' : '#{C[:down]}'") } } }]
    end

    def cross_marks
      tip = s("{'Signal': datum.kind, 'Date': utcFormat(datum.t, '%b %d, %Y'), 'Close': format(datum.c, ',.2f')}")
      [{ type: "symbol", from: { data: "crossVis" },
         encode: { update: { x: tx, y: sf("py", "sma50"), shape: v("diamond"), size: s("datum.major ? 320 : 120"),
                             fill: s("datum.bull ? '#{C[:gold]}' : '#{C[:pink]}'"), stroke: v("#0b0e14"), strokeWidth: v(1.5),
                             tooltip: tip, cursor: v("help") } } },
       text(from: "crossVis", x: tx, y: sf("py", "sma50", offset: -16), text: s("datum.major ? datum.kind : ''"), size: 13,
            weight: 800, color: s("datum.bull ? '#{C[:gold]}' : '#{C[:pink]}'"),
            align: s("scale('x', datum.t) > W - 170 ? 'right' : scale('x', datum.t) < 170 ? 'left' : 'center'"))]
    end

    def pattern_marks
      tip = s("{'Pattern': datum.name, 'Signal': datum.dir > 0 ? 'Bullish' : 'Bearish', 'Date': utcFormat(datum.t, '%a %b %d, %Y'), 'Click': 'zoom here'}")
      [{ type: "symbol", name: "patHit", from: { data: "patMarks" },
         encode: { update: { x: tx, y: sf("py", "price", offset: s("datum.dir > 0 ? 16 : -16")),
                             shape: s("datum.dir > 0 ? 'triangle-up' : 'triangle-down'"), size: v(130),
                             fill: s("datum.dir > 0 ? '#{C[:up]}' : '#{C[:down]}'"), stroke: v("#0b0e14"), strokeWidth: v(1),
                             tooltip: tip, cursor: v("pointer") } } }]
    end

    def hover_hline
      { type: "rule", from: { data: "hover" }, interactive: false,
        encode: { update: { x: v(0), x2: s("W"), y: sf("py", "c"), stroke: v("#ffffff"), strokeOpacity: v(0.45), strokeDash: v([4, 4]) } } }
    end

    def price_legend
      [text(x: 10, y: 18, text: s("chartType + ' · daily'"), size: 13, weight: 800, color: C[:muted]),
       legend_item(140, "SMA 20", "format(rd.sma20, ',.2f')", C[:blue], "showSMA"),
       legend_item(265, "SMA 50", "format(rd.sma50, ',.2f')", C[:gold], "showSMA"),
       legend_item(390, "SMA 200", "format(rd.sma200, ',.2f')", C[:violet], "showSMA"),
       legend_item(525, "EMA 9", "format(rd.ema9, ',.2f')", C[:orange], "showEMA"),
       legend_item(640, "EMA 21", "format(rd.ema21, ',.2f')", C[:pink], "showEMA"),
       legend_item(765, "BB 20,2", "format(rd.bbU, ',.1f') + ' / ' + format(rd.bbL, ',.1f')", C[:blue], "showBB"),
       legend_item(955, "Trend", "trend === 'linear' ? 'R² ' + format(regR2, '.2f') + ' · σ ' + format(regSd, ',.2f') : trend",
                   "#ffffff", "trend !== 'none'")]
    end

    # ---- volume, RSI, MACD, oscillator, relative, drawdown ------------------

    def volume_panel
      bars = { type: "rect", from: { data: "visible" }, interactive: false,
               encode: { update: { xc: tx, width: s("barW"), y: sf("pv", "v"), y2: { scale: "pv", value: 0 },
                                   fill: s("datum.up ? '#{C[:up]}' : '#{C[:down]}'"),
                                   fillOpacity: s("isValid(datum.rvol) && datum.rvol >= 2 ? 0.95 : 0.55") } } }
      panel(:volume,
            axes: [y_axis("pv", format: ".2~s", tickCount: 3)],
            marks: [bars, line("visible", "vma20", "pv", C[:gold], width: 1.8), line("visible", "obv", "pobv", C[:blue], width: 1.5, opacity: "0.85")],
            overlays: [panel_title("VOLUME"),
                       legend_item(90, "MA 20", "format(rd.vma20, '.3~s')", C[:gold]),
                       legend_item(220, "OBV", "format(rd.obv, '.3~s')", C[:blue]),
                       text(x: 340, y: 18, text: "bright bars: ≥ 2× average volume", size: 12, color: C[:muted])])
    end

    def rsi_panel
      h = PANELS[:rsi]
      zone = { type: "rect", interactive: false,
               encode: { update: { x: v(0), x2: s("W"), y: { scale: "prsi", value: 70 }, y2: { scale: "prsi", value: 30 },
                                   fill: v("#ffffff"), fillOpacity: v(0.035) } } }
      over = lambda do |expr, edge, color|
        { type: "area", from: { data: "visible" }, interactive: false,
          encode: { update: { x: tx, y: { scale: "prsi", signal: expr }, y2: { scale: "prsi", value: edge },
                              defined: s("isValid(datum.rsi)"), fill: v(color), fillOpacity: v(0.45), interpolate: v("monotone") } } }
      end
      panel(:rsi,
            axes: [y_axis("prsi", values: [30, 50, 70], grid: false)],
            marks: [zone, hrule(30, "prsi", C[:up]), hrule(70, "prsi", C[:down]), hrule(50, "prsi", C[:muted], opacity: 0.35),
                    over.call("max(datum.rsi, 70)", 70, C[:down]), over.call("min(datum.rsi, 30)", 30, C[:up]),
                    line("visible", "rsi", "prsi", C[:violet], width: 2)],
            overlays: [panel_title("RSI 14"),
                       legend_item(80, "", "format(rd.rsi, '.1f') + (rd.rsi >= 70 ? '  overbought' : rd.rsi <= 30 ? '  oversold' : '')", C[:violet])] +
                      value_tag("prsi", "lastRow.rsi", C[:violet], h))
    end

    def macd_panel
      fill = "datum.macdHist >= 0 ? (datum.macdHist >= datum.histPrev ? '#{C[:up]}' : '#{C[:upDim]}') : " \
             "(datum.macdHist <= datum.histPrev ? '#{C[:down]}' : '#{C[:downDim]}')"
      hist = { type: "rect", from: { data: "visible" }, interactive: false,
               encode: { update: { xc: tx, width: s("barW"), y: sf("pmacd", "macdHist"), y2: { scale: "pmacd", value: 0 }, fill: s(fill) } } }
      crosses = { type: "symbol", from: { data: "macdX" },
                  encode: { update: { x: tx, y: sf("pmacd", "macd"), size: v(70), shape: v("circle"),
                                      fill: s("datum.s > 0 ? '#{C[:up]}' : '#{C[:down]}'"), stroke: v("#0b0e14"),
                                      tooltip: s("{'MACD cross': datum.s > 0 ? 'bullish' : 'bearish', 'Date': utcFormat(datum.t, '%b %d, %Y')}") } } }
      panel(:macd,
            axes: [y_axis("pmacd", format: ",.1f", tickCount: 4)],
            marks: [hist, hrule(0, "pmacd", C[:muted], dash: [1, 0], opacity: 0.5), line("visible", "macd", "pmacd", C[:blue]),
                    line("visible", "macdSig", "pmacd", C[:gold]), crosses],
            overlays: [panel_title("MACD 12,26,9"),
                       legend_item(130, "MACD", "format(rd.macd, ',.2f')", C[:blue]),
                       legend_item(250, "Signal", "format(rd.macdSig, ',.2f')", C[:gold]),
                       legend_item(375, "Hist", "format(rd.macdHist, '+,.2f')", s("rd.macdHist >= 0 ? '#{C[:up]}' : '#{C[:down]}'"))])
    end

    def osc_panel
      e = osc_expr("rd")
      fmt = "osc === 'OBV' ? '.3~s' : ',.2f'"
      refs = { type: "rule", from: { data: "oscRefs" }, interactive: false,
               encode: { update: { x: v(0), x2: s("W"), y: sf("posc", "v"), stroke: v(C[:muted]), strokeDash: v([4, 4]), strokeOpacity: v(0.6) } } }
      b_color = s("osc === 'ADX / DMI' ? '#{C[:up]}' : '#{C[:gold]}'")
      panel(:osc,
            axes: [y_axis("posc", format: s("osc === 'OBV' ? '.2~s' : ',.0f'"), tickCount: 4)],
            marks: [refs, line("oscv", "a", "posc", C[:blue], width: 2), line("oscv", "b", "posc", b_color, width: 1.6),
                    line("oscv", "c", "posc", C[:down], width: 1.6)],
            overlays: [text(x: 10, y: 18, text: s("upper(osc)"), size: 13, weight: 800, color: C[:muted]),
                       text(x: 170, y: 18, text: s("isValid(rd) ? (osc === 'ADX / DMI' ? 'ADX ' : osc === 'Stochastic' ? '%K ' : '') + format(#{e[:a]}, #{fmt}) : ''"),
                            size: 13, weight: 700, color: C[:blue]),
                       text(x: 300, y: 18, text: s("isValid(rd) && #{e[:b]} != null ? (osc === 'ADX / DMI' ? '+DI ' : '%D ') + format(#{e[:b]}, ',.2f') : ''"),
                            size: 13, weight: 700, color: b_color),
                       text(x: 420, y: 18, text: s("isValid(rd) && #{e[:c]} != null ? '−DI ' + format(#{e[:c]}, ',.2f') : ''"),
                            size: 13, weight: 700, color: C[:down]),
                       text(x: 560, y: 18, text: "choose with the Oscillator menu", size: 12, color: C[:muted])])
    end

    def rel_panel
      lines = { type: "group", from: { facet: { name: "peerSeries", data: "visPeers", groupby: "sym" } },
                marks: [{ type: "line", from: { data: "peerSeries" }, interactive: false,
                          encode: { update: { x: tx, y: sf("prel", "perf"), stroke: sf("peerColor", "sym"),
                                              strokeWidth: s("datum.sym === 'NVDA' ? 3 : 1.6"), interpolate: v("monotone") } } }] }
      dots = { type: "symbol", from: { data: "peerHover" }, interactive: false,
               encode: { update: { x: tx, y: sf("prel", "perf"), size: v(60), fill: sf("peerColor", "sym"), stroke: v("#0b0e14") } } }
      dot_labels = text(from: "peerHover", x: sf("x", "t", offset: 8), y: sf("prel", "perf", offset: 4),
                        text: s("datum.sym + ' ' + format(datum.perf, '+.1%')"), size: 12, weight: 800, color: sf("peerColor", "sym"))
      legend = text(from: "peerLast", x: s("150 + datum.order * 140"), y: 18,
                    text: s("datum.sym + '  ' + format(datum.perf, '+.1%')"), size: 13, weight: 800, color: sf("peerColor", "sym"))
      panel(:rel,
            axes: [y_axis("prel", format: "+.0%", tickCount: 4)],
            marks: [hrule(0, "prel", C[:muted], dash: [1, 0], opacity: 0.6), lines, dots, dot_labels],
            overlays: [panel_title("RELATIVE"), legend,
                       text(x: W - 10, y: 18, text: "rebased to the first visible day", size: 12, color: C[:muted], align: "right")])
    end

    def dd_panel
      area = { type: "area", from: { data: "visible" }, interactive: false,
               encode: { update: { x: tx, y: sf("pdd", "dd"), y2: { scale: "pdd", value: 0 }, fill: v(gradient(C[:down], top: 0.15)),
                                   interpolate: v("monotone") } } }
      area[:encode][:update][:fill] = v({ gradient: "linear", x1: 0, y1: 1, x2: 0, y2: 0,
                                          stops: [{ offset: 0, color: "rgba(255,77,94,0.55)" }, { offset: 1, color: "rgba(255,77,94,0.05)" }] })
      panel(:dd, x_labels: true,
                 axes: [y_axis("pdd", format: ".0%", tickCount: 3)],
                 marks: [area, line("visible", "dd", "pdd", C[:down], width: 1.6)],
                 overlays: [panel_title("DRAWDOWN"),
                            legend_item(110, "from 1-year running peak", "format(rd.dd, '.1%')", C[:down]),
                            hover_date_tag])
    end

    def hover_date_tag
      y = PANELS[:dd] + 4
      { type: "group", from: { data: "hover" }, interactive: false,
        encode: { update: { x: sf("x", "t", offset: -52), y: v(y), width: v(104), height: v(24), fill: v("#f2f2f2"), cornerRadius: v(3) } },
        marks: [text(x: 52, y: 17, text: s("utcFormat(parent.t, '%b %d, %Y')"), size: 13, weight: 800, color: "#0b0e14", align: "center")] }
    end

    # ---- overview -----------------------------------------------------------

    def overview_group
      ext = "(tExtent[1] - tExtent[0])"
      px = "clamp(x(), 0, W)"
      { type: "group", name: "overview",
        encode: { enter: { x: v(0), y: v(overview_y), width: s("W"), height: v(OV_H), fill: v(C[:panel]), stroke: v(C[:border]), cornerRadius: v(6) } },
        signals: [
          { name: "ovDown", value: 0, on: [{ events: "@ovBg:mousedown, @ovBrush:mousedown", update: "x()" }] },
          { name: "ovMove", value: nil, on: [{ events: "@ovBrush:mousedown", update: "[x(), time(xdom[0]), time(xdom[1])]" }] },
          # A window that already spans (nearly) the whole year cannot move, so
          # dragging on it starts a new selection instead.
          { name: "ovFull", value: false, on: [{ events: "@ovBrush:mousedown", update: "time(xdom[1]) - time(xdom[0]) >= 0.97 * #{ext}" }] },
          { name: "xdom", push: "outer", on: [
            { events: "[@ovBg:mousedown, window:mouseup] > window:mousemove!", update: overview_select },
            { events: "[@ovBrush:mousedown, window:mouseup] > window:mousemove!",
              update: "ovFull ? #{overview_select} : ovMove ? clampRange([ovMove[1] + (x() - ovMove[0]) * #{ext} / W, " \
                      "ovMove[2] + (x() - ovMove[0]) * #{ext} / W], tExtent[0], tExtent[1]) : xdom" },
            { events: "[@ovL:mousedown, window:mouseup] > window:mousemove!",
              update: "[min(time(invert('xo', #{px})), time(xdom[1]) - 7 * 864e5), xdom[1]]" },
            { events: "[@ovR:mousedown, window:mouseup] > window:mousemove!",
              update: "[xdom[0], max(time(invert('xo', #{px})), time(xdom[0]) + 7 * 864e5)]" },
            { events: "@ovBg:dblclick, @ovBrush:dblclick", update: "slice(tExtent)" }
          ] }
        ],
        axes: [{ orient: "bottom", scale: "xo", format: "%b %Y", formatType: "utc", labelFontSize: 13, grid: true, tickCount: 12, domain: false }],
        marks: overview_marks }
    end

    # New brush selection from the press point to the pointer (ignores jitter under 4px).
    def overview_select
      "(abs(x() - ovDown) < 4 ? xdom : [time(invert('xo', clamp(min(ovDown, x()), 0, W))), " \
        "time(invert('xo', clamp(max(ovDown, x()), 0, W)))])"
    end

    def overview_marks
      bx0 = "scale('xo', xdom[0])"
      bx1 = "scale('xo', xdom[1])"
      dim = ->(x, x2) { { type: "rect", interactive: false, encode: { update: { x: s(x), x2: s(x2), y: v(0), y2: v(OV_H), fill: v("#000000"), fillOpacity: v(0.5) } } } }
      handle = lambda do |name, x|
        { type: "rect", name: name, encode: { update: { xc: s(x), width: v(10), y: v(OV_H * 0.2), y2: v(OV_H * 0.8),
                                                         fill: v(C[:blue]), cornerRadius: v(3), cursor: v("ew-resize") } } }
      end
      [
        { type: "area", from: { data: "prices" }, interactive: false,
          encode: { enter: { x: sf("xo", "t"), y: sf("yo", "c"), y2: v(OV_H), fill: v(gradient(C[:blue], top: 0.4)) } } },
        { type: "line", from: { data: "prices" }, interactive: false,
          encode: { enter: { x: sf("xo", "t"), y: sf("yo", "c"), stroke: v(C[:blue]), strokeWidth: v(1.5) } } },
        { type: "rect", name: "ovBg", encode: { enter: { x: v(0), x2: s("W"), y: v(0), y2: v(OV_H), fill: v("transparent"), cursor: v("crosshair") } } },
        dim.call("0", bx0), dim.call(bx1, "W"),
        { type: "rect", name: "ovBrush",
          encode: { update: { x: s(bx0), x2: s(bx1), y: v(0), y2: v(OV_H), fill: v(C[:blue]), fillOpacity: v(0.1),
                              stroke: v(C[:blue]), strokeWidth: v(1.5), cursor: v("move") } } },
        handle.call("ovL", bx0), handle.call("ovR", bx1),
        text(x: 0, y: -10, text: s("'OVERVIEW · ' + format(spanDays, 'd') + ' days shown · drag to select, drag the window to move, pull its edges to resize'"),
             size: 13, color: C[:muted])
      ]
    end

    # ---- calendar heatmap ---------------------------------------------------

    def calendar_group
      tip = s("{'Date': utcFormat(datum.t, '%a %b %d, %Y'), 'Return': isValid(datum.ret) ? format(datum.ret / 100, '+.2%') : '—', " \
              "'Close': format(datum.c, ',.2f'), 'Volume': format(datum.v, '.3~s'), 'Click': 'zoom to month'}")
      { type: "group", encode: { enter: { x: v(44), y: v(calendar_y) } },
        marks: [
          text(x: -44, y: -40, text: "DAILY RETURNS · each cell one trading day · click a cell to zoom to its month", size: 13, weight: 800, color: C[:muted]),
          text(from: "weekdays", x: -8, y: s("(datum.d - 1) * #{CELL} + #{(CELL / 2) + 4}"), text: s("datum.label"), size: 12,
               color: C[:muted], align: "right"),
          { type: "rect", name: "calCell", from: { data: "cal" },
            encode: { update: { x: s("datum.wk * #{CELL}"), y: s("(datum.dow - 1) * #{CELL}"), width: v(CELL - 3), height: v(CELL - 3),
                                fill: s("isValid(datum.ret) ? scale('calColor', datum.ret) : '#1b2029'"), cornerRadius: v(3),
                                opacity: s("datum.inView ? 1 : 0.3"), cursor: v("pointer"), tooltip: tip,
                                stroke: s("isValid(rd) && datum.t === rd.t ? '#ffffff' : null"), strokeWidth: v(2) } } },
          text(from: "calMonths", x: s("datum.w * #{CELL}"), y: -8,
               text: s("utcmonth(datum.t0) === 0 || datum.t0 === tExtent[0] ? utcFormat(datum.t0, '%b %Y') : utcFormat(datum.t0, '%b')"),
               size: 13, weight: 700, color: C[:text])
        ] }
    end
  end
end
