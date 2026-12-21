# frozen_string_literal: true

module SQA
  module Chart
    class Dashboard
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
          muted = C[:muted]
          tone = meta[:changePct].negative? ? C[:down] : C[:up]
          sub = [meta[:sector], meta[:industry], meta[:exchange], "Daily · last bar #{meta[:asOf]}"].compact.join("  ·  ")
          [
            text(x: 0, y: 36, text: meta[:ticker], size: 36, weight: 800),
            text(x: 118, y: 33, text: meta[:name], size: 20, color: muted),
            text(x: 118, y: 56, text: sub, size: 14, color: muted),
            text(x: W, y: 36, text: format("%.2f", meta[:last]), size: 32, weight: 800, align: "right", dx: val(-215)),
            text(x: W, y: 36, text: format("%<chg>+.2f  (%<pct>+.2f%%)", chg: meta[:change], pct: meta[:changePct]), size: 22, weight: 700,
                 color: tone, align: "right"),
            text(x: W, y: 58, text: "Wheel to zoom · drag to pan · double-click to reset", size: 13, color: muted, align: "right")
          ] + readout_marks
        end

        def readout_marks
          READOUT.flat_map do |label, expr, left, color|
            fill = color == "chg" ? sig("isValid(rd.ret) && rd.ret < 0 ? '#{C[:down]}' : '#{C[:up]}'") : color
            value_x = label.empty? ? left : left + (label.length * 9) + 8
            marks = [text(x: value_x, y: 88, text: sig("isValid(rd) ? #{expr} : ''"), size: 16, weight: 700, color: fill)]
            marks.unshift(text(x: left, y: 88, text: label, size: 14, color: C[:muted])) unless label.empty?
            marks
          end
        end

        # ---- detail panels ------------------------------------------------------

        def detail_group
          { type: "group", name: "detail",
            encode: { enter: { x: val(0), y: val(HEADER), width: sig("W"), height: val(detail_h), fill: val("transparent"), cursor: val("crosshair") } },
            signals: detail_signals,
            marks: [price_panel, volume_panel, rsi_panel, macd_panel, osc_panel, rel_panel, dd_panel] }
        end

        def detail_signals
          [
            { name: "zc", value: 0, on: [{ events: "scope:wheel", update: "time(invert('x', clamp(x(), 0, W)))" }] },
            { name: "zf", value: 1,
on: [{ events: "scope:wheel!", force: true, update: "pow(1.0018, event.deltaY * pow(16, event.deltaMode))" }] },
            { name: "pDown", value: nil, on: [{ events: "scope:mousedown", update: "[x(), time(xdom[0]), time(xdom[1])]" },
                                              { events: "window:mouseup", update: "null" }] },
            { name: "pDelta", value: 0,
on: [{ events: "[scope:mousedown, window:mouseup] > window:mousemove!", update: "pDown ? x() - pDown[0] : 0" }] },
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
        def panel(name, axes:, marks:, overlays: [], time_axis: x_axis(false))
          h = PANELS[name]
          { type: "group", name: "pnl_#{name}",
            encode: { enter: { y: val(panel_y(name)), width: sig("W"), height: val(h), fill: val(C[:panel]),
                               stroke: val(C[:border]), cornerRadius: val(6) } },
            axes: [time_axis] + axes,
            marks: [{ type: "group", encode: { enter: { width: sig("W"), height: val(h), clip: val(true) } },
                      marks: marks + [crosshair(h)] }] + overlays }
        end

        def x_axis(labels)
          { orient: "bottom", scale: "x", grid: true, labels: labels, ticks: labels, domain: false, tickCount: sig("ceil(W / 130)"),
            format: sig("spanDays > 200 ? '%b %Y' : '%b %d'"), formatType: "utc", labelFontSize: 14, labelPadding: 6, zindex: 0 }
        end

        def y_axis(scale, **opts)
          { orient: "right", scale: scale, grid: true, gridOpacity: 0.6, offset: 4, tickCount: 5, labelFontSize: 13, domain: false, **opts }
        end

        def legend_item(left, label, value_expr, color, show = "true")
          text(x: left, y: 18, text: sig("#{show} ? '#{label} ' + (#{value_expr}) : '#{label} (off)'"), size: 13, weight: 700,
               color: color, opacity: "#{show} ? 1 : 0.4")
        end

        # @param items [Array<Hash>] legend text marks
        # @return [Array<Hash>] the same marks, moved to the legend's second line
        def second_row(*items) = items.each { it[:encode][:update][:y] = val(38) }

        def panel_title(label, left: 10)
          text(x: left, y: 18, text: label, size: 13, weight: 800, color: C[:muted])
        end

        def value_tag(scale, expr, color, height, data: nil)
          mid = "clamp(scale('#{scale}', #{expr}), 10, #{height - 10})"
          rect = { type: "rect", interactive: false,
                   encode: { update: { x: sig("W + 1"), width: val(64), y: sig("#{mid} - 11"), height: val(22), fill: lit(color),
                                       cornerRadius: val(3) } } }
          label = text(x: sig("W + 6"), y: sig("#{mid} + 5"), text: sig("format(#{expr}, ',.2f')"), size: 13, weight: 800, color: "#0b0e14")
          [rect, label].each { it[:from] = { data: data } if data }
        end

        # ---- price --------------------------------------------------------------

        def price_panel
          panel(:price, axes: [y_axis("py", format: ",.2f", tickCount: 8)], marks: price_marks, overlays: price_overlays)
        end

        # Back to front: studies under the bars, signals and the crosshair on top.
        def price_marks
          [watermark] + volume_profile_marks + bollinger_marks + fib_marks + regression_marks +
            candle_marks + ma_marks + sar_marks + last_price_line + cross_marks + pattern_marks + [hover_hline]
        end

        def price_overlays
          h = PANELS[:price]
          price_legend + value_tag("py", "lastRow.c", sig("lastRow.up ? '#{C[:up]}' : '#{C[:down]}'"), h) +
            value_tag("py", "datum.c", "#f2f2f2", h, data: "hover")
        end

        def watermark
          text(x: sig("W / 2"), y: (PANELS[:price] / 2) + 40, text: sig("ticker"), size: 140, weight: 900,
               color: "#ffffff", align: "center", fillOpacity: val(0.035))
        end

        # Volume at price along the right edge: total (red) under up-day (green)
        # volume, the point of control and the 70% value area.
        def volume_profile_marks
          [vp_bar("W - scale('vx', datum.vol)", C[:down]), vp_bar("W - scale('vx', datum.volU)", C[:up])] +
            vp_levels + vp_labels
        end

        VP_TIP = "{'Price': format(datum.b0, ',.2f') + ' – ' + format(datum.b1, ',.2f'), 'Volume': format(datum.vol, '.3~s'), " \
                 "'Up volume': format(datum.volU / datum.vol, '.0%'), 'Value area (70%)': datum.inVA ? 'yes' : 'no'}"

        def vp_bar(x_expr, color)
          { type: "rect", from: { data: "vp" },
            encode: { update: { x: sig(x_expr), x2: sig("W"), y: sf("py", "b1"), y2: sf("py", "b0", offset: -1), fill: val(color),
                                fillOpacity: sig("showVP ? (datum.inVA ? 0.38 : 0.16) : 0"), tooltip: sig("showVP ? #{VP_TIP} : null") } } }
        end

        def vp_levels
          poc = { type: "rule", from: { data: "vpPOC" }, interactive: false,
                  encode: { update: { x: val(0), x2: sig("W"), y: sf("py", "mid"), stroke: val(C[:gold]), strokeDash: val([2, 3]),
                                      strokeWidth: val(1.5), strokeOpacity: sig("showVP ? 0.9 : 0") } } }
          [poc] + %w[val vah].map do |field|
            { type: "rule", from: { data: "vpVA" }, interactive: false,
              encode: { update: { x: sig("W - #{VP_W}"), x2: sig("W"), y: sf("py", field), stroke: val(C[:muted]), strokeDash: val([3, 3]),
                                  strokeOpacity: sig("showVP ? 0.8 : 0") } } }
          end
        end

        def vp_labels
          label_x = sig("W - #{VP_W + 8}")
          poc = text(from: "vpPOC", x: label_x, y: sf("py", "mid", offset: 4), text: sig("'POC ' + format(datum.mid, ',.2f')"),
                     size: 12, weight: 700, color: C[:gold], align: "right", opacity: "showVP ? 1 : 0")
          [poc] + [%w[vah VAH], %w[val VAL]].map do |field, label|
            text(from: "vpVA", x: label_x, y: sf("py", field, offset: 4), text: sig("'#{label} ' + format(datum.#{field}, ',.2f')"),
                 size: 12, color: C[:muted], align: "right", opacity: "showVP ? 1 : 0")
          end
        end

        def bollinger_marks
          blue = C[:blue]
          band = { type: "area", from: { data: "visible" }, interactive: false,
                   encode: { update: { x: tx, y: sf("py", "bbU"), y2: sf("py", "bbL"), defined: sig("isValid(datum.bbU)"),
                                       fill: val(blue), fillOpacity: sig("showBB ? 0.07 : 0"), interpolate: val("monotone") } } }
          [band] + %w[bbU bbL].map { line("visible", it, "py", blue, width: 1, opacity: "showBB ? 0.55 : 0") } +
            [line("visible", "bbM", "py", blue, width: 1, dash: [2, 3], opacity: "showBB ? 0.4 : 0")]
        end

        def fib_marks
          color = "datum.lv === 0.618 || datum.lv === 0.382 ? '#{C[:gold]}' : '#{C[:violet]}'"
          [{ type: "rule", from: { data: "fib" }, interactive: false,
             encode: { update: { x: val(0), x2: sig("W"), y: sf("py", "p"), stroke: sig(color), strokeOpacity: val(0.75),
                                 strokeDash: val([6, 4]), strokeWidth: sig("datum.lv === 0.618 ? 2 : 1") } } },
           text(from: "fib", x: 8, y: sf("py", "p", offset: -4), text: sig("format(datum.lv, '.1%') + '   ' + format(datum.p, ',.2f')"),
                size: 12, weight: 700, color: sig(color))]
        end

        def regression_marks
          chan = { type: "area", from: { data: "regChan" }, interactive: false,
                   encode: { update: { x: tx, y: sf("py", "upper"), y2: sf("py", "lower"), fill: val("#ffffff"), fillOpacity: val(0.045) } } }
          edges = %w[upper lower].map do |edge|
            line("regChan", edge, "py", "#ffffff", width: 1, dash: [3, 4], opacity: "0.45", interpolate: "linear")
          end
          curve = { type: "line", from: { data: "regLine" }, interactive: false,
                    encode: { update: { x: tx, y: sf("py", "yc"), stroke: val("#ffffff"), strokeWidth: val(1.8), strokeDash: val([8, 5]),
                                        strokeOpacity: val(0.8) } } }
          [chan] + edges + [curve]
        end

        def candle_marks
          candles = "chartType === 'Candles' || chartType === 'Heikin-Ashi'"
          dir = sig("datum.bup ? '#{C[:up]}' : '#{C[:down]}'")
          wick = { type: "rule", from: { data: "bars" }, interactive: false,
                   encode: { update: { x: tx, y: sf("py", "bl"), y2: sf("py", "bh"), stroke: dir, strokeWidth: sig("barW > 6 ? 1.5 : 1"),
                                       strokeOpacity: sig("#{candles} || chartType === 'OHLC' ? 1 : 0") } } }
          body = { type: "rect", from: { data: "bars" }, interactive: false,
                   encode: { update: { xc: tx, width: sig("barW"), y: sf("py", "bo"), y2: sf("py", "bc"), fill: dir, stroke: dir,
                                       strokeWidth: val(1), opacity: sig("#{candles} ? 1 : 0") } } }
          ticks = [["bo", "-barW / 2"], ["bc", "barW / 2"]].map do |field, offset|
            { type: "rule", from: { data: "bars" }, interactive: false,
              encode: { update: { x: tx, x2: sf("x", "t", offset: sig(offset)), y: sf("py", field), stroke: dir, strokeWidth: val(1.5),
                                  strokeOpacity: sig("chartType === 'OHLC' ? 1 : 0") } } }
          end
          area = { type: "area", from: { data: "visible" }, interactive: false,
                   encode: { update: { x: tx, y: sf("py", "c"), y2: val(PANELS[:price]), fill: val(gradient(C[:blue], top: 0.35)),
                                       opacity: sig("chartType === 'Area' ? 1 : 0"), interpolate: val("linear") } } }
          [area, wick, body] + ticks +
            [line("visible", "c", "py", C[:text], width: 2.2, opacity: "chartType === 'Line' || chartType === 'Area' ? 1 : 0",
interpolate: "linear")]
        end

        def ma_marks
          [line("visible", "sma20", "py", C[:blue], opacity: "showSMA ? 1 : 0"),
           line("visible", "sma50", "py", C[:gold], opacity: "showSMA ? 1 : 0"),
           line("visible", "sma200", "py", C[:violet], width: 2.5, opacity: "showSMA ? 1 : 0"),
           line("visible", "ema9", "py", C[:orange], width: 1.5, dash: [5, 3], opacity: "showEMA ? 1 : 0"),
           line("visible", "ema21", "py", C[:pink], width: 1.5, dash: [5, 3], opacity: "showEMA ? 1 : 0"),
           line("visible", "kama", "py", C[:white], width: 1.8, opacity: "showKAMA ? 0.9 : 0"),
           line("visible", "linreg", "py", C[:teal], width: 2, opacity: "showLR ? 1 : 0")] + donchian_marks
        end

        # The channel over the previous 20 days: a close above the upper line is a breakout.
        def donchian_marks
          %w[donU donL].map { line("visible", it, "py", C[:orange], width: 1.6, opacity: "showDon ? 0.9 : 0", interpolate: "step-after") } +
            [line("visible", "donM", "py", C[:orange], width: 1, dash: [2, 3], opacity: "showDon ? 0.6 : 0", interpolate: "step-after")]
        end

        def sar_marks
          [{ type: "symbol", from: { data: "visible" }, interactive: false,
             encode: { update: { x: tx, y: sf("py", "sar"), shape: val("circle"), size: sig("barW > 5 ? 14 : 6"),
                                 fill: sig("datum.sar < datum.c ? '#{C[:up]}' : '#{C[:down]}'"), opacity: sig("showSAR ? 0.9 : 0") } } }]
        end

        def last_price_line
          [{ type: "rule", interactive: false,
             encode: { update: { x: val(0), x2: sig("W"), y: sig("scale('py', lastRow.c)"), strokeDash: val([2, 2]), strokeOpacity: val(0.8),
                                 stroke: sig("lastRow.up ? '#{C[:up]}' : '#{C[:down]}'") } } }]
        end

        def cross_marks
          tip = sig("{'Signal': datum.kind, 'Date': utcFormat(datum.t, '%b %d, %Y'), 'Close': format(datum.c, ',.2f')}")
          [{ type: "symbol", from: { data: "crossVis" },
             encode: { update: { x: tx, y: sf("py", "sma50"), shape: val("diamond"), size: sig("datum.major ? 320 : 120"),
                                 fill: sig("datum.bull ? '#{C[:gold]}' : '#{C[:pink]}'"), stroke: val("#0b0e14"), strokeWidth: val(1.5),
                                 tooltip: tip, cursor: val("help") } } },
           text(from: "crossVis", x: tx, y: sf("py", "sma50", offset: -16), text: sig("datum.major ? datum.kind : ''"), size: 13,
                weight: 800, color: sig("datum.bull ? '#{C[:gold]}' : '#{C[:pink]}'"),
                align: sig("scale('x', datum.t) > W - 170 ? 'right' : scale('x', datum.t) < 170 ? 'left' : 'center'"))]
        end

        def pattern_marks
          tip = sig("{'Pattern': datum.name, 'Signal': datum.dir > 0 ? 'Bullish' : 'Bearish', 'Date': utcFormat(datum.t, '%a %b %d, %Y'), 'Click': 'zoom here'}")
          [{ type: "symbol", name: "patHit", from: { data: "patMarks" },
             encode: { update: { x: tx, y: sf("py", "price", offset: sig("datum.dir > 0 ? 16 : -16")),
                                 shape: sig("datum.dir > 0 ? 'triangle-up' : 'triangle-down'"), size: val(130),
                                 fill: sig("datum.dir > 0 ? '#{C[:up]}' : '#{C[:down]}'"), stroke: val("#0b0e14"), strokeWidth: val(1),
                                 tooltip: tip, cursor: val("pointer") } } }]
        end

        def hover_hline
          { type: "rule", from: { data: "hover" }, interactive: false,
            encode: { update: { x: val(0), x2: sig("W"), y: sf("py", "c"), stroke: val("#ffffff"), strokeOpacity: val(0.45), strokeDash: val([4, 4]) } } }
        end

        def price_legend
          [text(x: 10, y: 18, text: sig("chartType + ' · daily'"), size: 13, weight: 800, color: C[:muted]),
           legend_item(140, "SMA 20", "format(rd.sma20, ',.2f')", C[:blue], "showSMA"),
           legend_item(265, "SMA 50", "format(rd.sma50, ',.2f')", C[:gold], "showSMA"),
           legend_item(390, "SMA 200", "format(rd.sma200, ',.2f')", C[:violet], "showSMA"),
           legend_item(525, "EMA 9", "format(rd.ema9, ',.2f')", C[:orange], "showEMA"),
           legend_item(640, "EMA 21", "format(rd.ema21, ',.2f')", C[:pink], "showEMA"),
           legend_item(765, "BB 20,2", "format(rd.bbU, ',.1f') + ' / ' + format(rd.bbL, ',.1f')", C[:blue], "showBB"),
           legend_item(955, "Trend", "trend === 'linear' ? 'R² ' + format(regR2, '.2f') + ' · σ ' + format(regSd, ',.2f') : trend",
                       "#ffffff", "trend !== 'none'"),
           *second_row(legend_item(140, "Donchian 20", "format(rd.donU, ',.1f') + ' / ' + format(rd.donL, ',.1f')",
                                   C[:orange], "showDon"),
                       legend_item(390, "KAMA 30", "format(rd.kama, ',.2f')", C[:white], "showKAMA"),
                       legend_item(525, "LinReg 20", "format(rd.linreg, ',.2f')", C[:teal], "showLR"))]
        end

        # ---- volume, RSI, MACD, oscillator, relative, drawdown ------------------

        def volume_panel
          bars = { type: "rect", from: { data: "visible" }, interactive: false,
                   encode: { update: { xc: tx, width: sig("barW"), y: sf("pv", "v"), y2: { scale: "pv", value: 0 },
                                       fill: sig("datum.up ? '#{C[:up]}' : '#{C[:down]}'"),
                                       fillOpacity: sig("isValid(datum.rvol) && datum.rvol >= 2 ? 0.95 : 0.55") } } }
          panel(:volume,
                axes: [y_axis("pv", format: ".2~s", tickCount: 3)],
                marks: [bars, line("visible", "vma20", "pv", C[:gold], width: 1.8),
                        line("visible", "obv", "pobv", C[:blue], width: 1.5, opacity: "0.85")],
                overlays: [panel_title("VOLUME"),
                           legend_item(90, "MA 20", "format(rd.vma20, '.3~s')", C[:gold]),
                           legend_item(220, "OBV", "format(rd.obv, '.3~s')", C[:blue]),
                           text(x: 340, y: 18, text: "bright bars: ≥ 2× average volume", size: 12, color: C[:muted])])
        end

        def rsi_panel
          violet = C[:violet]
          h = PANELS[:rsi]
          zone = { type: "rect", interactive: false,
                   encode: { update: { x: val(0), x2: sig("W"), y: { scale: "prsi", value: 70 }, y2: { scale: "prsi", value: 30 },
                                       fill: val("#ffffff"), fillOpacity: val(0.035) } } }
          over = lambda do |expr, edge, color|
            { type: "area", from: { data: "visible" }, interactive: false,
              encode: { update: { x: tx, y: { scale: "prsi", signal: expr }, y2: { scale: "prsi", value: edge },
                                  defined: sig("isValid(datum.rsi)"), fill: val(color), fillOpacity: val(0.45), interpolate: val("monotone") } } }
          end
          panel(:rsi,
                axes: [y_axis("prsi", values: [30, 50, 70], grid: false)],
                marks: [zone, hrule(30, "prsi", C[:up]), hrule(70, "prsi", C[:down]), hrule(50, "prsi", C[:muted], opacity: 0.35),
                        over.call("max(datum.rsi, 70)", 70, C[:down]), over.call("min(datum.rsi, 30)", 30, C[:up]),
                        line("visible", "rsi", "prsi", violet, width: 2)],
                overlays: [panel_title("RSI 14"),
                           legend_item(80, "",
                                       "format(rd.rsi, '.1f') + (rd.rsi >= 70 ? '  overbought' : rd.rsi <= 30 ? '  oversold' : '')", violet)] +
                          value_tag("prsi", "lastRow.rsi", violet, h))
        end

        def macd_panel
          down = C[:down]
          up = C[:up]
          fill = "datum.macdHist >= 0 ? (datum.macdHist >= datum.histPrev ? '#{up}' : '#{C[:upDim]}') : " \
                 "(datum.macdHist <= datum.histPrev ? '#{down}' : '#{C[:downDim]}')"
          hist = { type: "rect", from: { data: "visible" }, interactive: false,
                   encode: { update: { xc: tx, width: sig("barW"), y: sf("pmacd", "macdHist"), y2: { scale: "pmacd", value: 0 }, fill: sig(fill) } } }
          crosses = { type: "symbol", from: { data: "macdX" },
                      encode: { update: { x: tx, y: sf("pmacd", "macd"), size: val(70), shape: val("circle"),
                                          fill: sig("datum.s > 0 ? '#{up}' : '#{down}'"), stroke: val("#0b0e14"),
                                          tooltip: sig("{'MACD cross': datum.s > 0 ? 'bullish' : 'bearish', 'Date': utcFormat(datum.t, '%b %d, %Y')}") } } }
          panel(:macd,
                axes: [y_axis("pmacd", format: ",.1f", tickCount: 4)],
                marks: [hist, hrule(0, "pmacd", C[:muted], dash: [1, 0], opacity: 0.5), line("visible", "macd", "pmacd", C[:blue]),
                        line("visible", "macdSig", "pmacd", C[:gold]), crosses],
                overlays: [panel_title("MACD 12,26,9"),
                           legend_item(130, "MACD", "format(rd.macd, ',.2f')", C[:blue]),
                           legend_item(250, "Signal", "format(rd.macdSig, ',.2f')", C[:gold]),
                           legend_item(375, "Hist", "format(rd.macdHist, '+,.2f')", sig("rd.macdHist >= 0 ? '#{up}' : '#{down}'"))])
        end

        # Second series color: +DI for ADX / DMI, %D for the stochastic.
        OSC_B_COLOR = "osc === 'ADX / DMI' ? '#{C[:up]}' : osc === 'Aroon' ? '#{C[:down]}' : '#{C[:gold]}'".freeze

        def osc_panel
          refs = { type: "rule", from: { data: "oscRefs" }, interactive: false,
                   encode: { update: { x: val(0), x2: sig("W"), y: sf("posc", "v"), stroke: val(C[:muted]), strokeDash: val([4, 4]), strokeOpacity: val(0.6) } } }
          panel(:osc,
                axes: [y_axis("posc", format: sig("osc === 'OBV' ? '.2~s' : osc === 'LinReg slope' ? ',.2f' : ',.0f'"), tickCount: 4)],
                marks: [refs, line("oscv", "a", "posc", C[:blue], width: 2), line("oscv", "b", "posc", sig(OSC_B_COLOR), width: 1.6),
                        line("oscv", "c", "posc", C[:down], width: 1.6)],
                overlays: osc_legend)
        end

        def osc_legend
          e = osc_expr("rd")
          fmt = "osc === 'OBV' ? '.3~s' : ',.2f'"
          [text(x: 10, y: 18, text: sig("upper(osc)"), size: 13, weight: 800, color: C[:muted]),
           text(x: 170, y: 18, text: sig("isValid(rd) ? (osc === 'ADX / DMI' ? 'ADX ' : osc === 'Stochastic' ? '%K ' : osc === 'Aroon' ? 'Up ' : '') + format(#{e[:a]}, #{fmt}) : ''"),
                size: 13, weight: 700, color: C[:blue]),
           text(x: 300, y: 18, text: sig("isValid(rd) && #{e[:b]} != null ? (osc === 'ADX / DMI' ? '+DI ' : osc === 'Aroon' ? 'Down ' : '%D ') + format(#{e[:b]}, ',.2f') : ''"),
                size: 13, weight: 700, color: sig(OSC_B_COLOR)),
           text(x: 420, y: 18, text: sig("isValid(rd) && #{e[:c]} != null ? '−DI ' + format(#{e[:c]}, ',.2f') : ''"),
                size: 13, weight: 700, color: C[:down]),
           text(x: 560, y: 18, text: "choose with the Oscillator menu", size: 12, color: C[:muted])]
        end

        def rel_panel
          peer_color = sf("peerColor", "sym")
          lines = { type: "group", from: { facet: { name: "peerSeries", data: "visPeers", groupby: "sym" } },
                    marks: [{ type: "line", from: { data: "peerSeries" }, interactive: false,
                              encode: { update: { x: tx, y: sf("prel", "perf"), stroke: peer_color,
                                                  strokeWidth: sig("datum.sym === ticker ? 3 : 1.6"), interpolate: val("monotone") } } }] }
          dots = { type: "symbol", from: { data: "peerHover" }, interactive: false,
                   encode: { update: { x: tx, y: sf("prel", "perf"), size: val(60), fill: peer_color, stroke: val("#0b0e14") } } }
          dot_labels = text(from: "peerHover", x: sf("x", "t", offset: 8), y: sf("prel", "perf", offset: 4),
                            text: sig("datum.sym + ' ' + format(datum.perf, '+.1%')"), size: 12, weight: 800, color: peer_color)
          legend = text(from: "peerLast", x: sig("150 + datum.order * 140"), y: 18,
                        text: sig("datum.sym + '  ' + format(datum.perf, '+.1%')"), size: 13, weight: 800, color: peer_color)
          panel(:rel,
                axes: [y_axis("prel", format: "+.0%", tickCount: 4)],
                marks: [hrule(0, "prel", C[:muted], dash: [1, 0], opacity: 0.6), lines, dots, dot_labels],
                overlays: [panel_title("RELATIVE"), legend,
                           text(x: W - 10, y: 18, text: "rebased to the first visible day", size: 12, color: C[:muted], align: "right")])
        end

        def dd_panel
          down = C[:down]
          area = { type: "area", from: { data: "visible" }, interactive: false,
                   encode: { update: { x: tx, y: sf("pdd", "dd"), y2: { scale: "pdd", value: 0 }, fill: val(gradient(down, top: 0.15)),
                                       interpolate: val("monotone") } } }
          area[:encode][:update][:fill] = val({ gradient: "linear", x1: 0, y1: 1, x2: 0, y2: 0,
                                              stops: [{ offset: 0, color: "rgba(255,77,94,0.55)" }, { offset: 1, color: "rgba(255,77,94,0.05)" }] })
          panel(:dd, time_axis: x_axis(true),
                     axes: [y_axis("pdd", format: ".0%", tickCount: 3)],
                     marks: [area, line("visible", "dd", "pdd", down, width: 1.6)],
                     overlays: [panel_title("DRAWDOWN"),
                                legend_item(110, "from running peak in window", "format(rd.dd, '.1%')", down),
                                hover_date_tag])
        end

        def hover_date_tag
          top = PANELS[:dd] + 4
          { type: "group", from: { data: "hover" }, interactive: false,
            encode: { update: { x: sf("x", "t", offset: -52), y: val(top), width: val(104), height: val(24), fill: val("#f2f2f2"), cornerRadius: val(3) } },
            marks: [text(x: 52, y: 17, text: sig("utcFormat(parent.t, '%b %d, %Y')"), size: 13, weight: 800, color: "#0b0e14", align: "center")] }
        end

        # ---- overview -----------------------------------------------------------

        def overview_group
          ext = "(tExtent[1] - tExtent[0])"
          px = "clamp(x(), 0, W)"
          { type: "group", name: "overview",
            encode: { enter: { x: val(0), y: val(overview_y), width: sig("W"), height: val(OV_H), fill: val(C[:panel]), stroke: val(C[:border]), cornerRadius: val(6) } },
            signals: [
              { name: "ovDown", value: 0, on: [{ events: "@ovBg:mousedown, @ovBrush:mousedown", update: "x()" }] },
              { name: "ovMove", value: nil, on: [{ events: "@ovBrush:mousedown", update: "[x(), time(xdom[0]), time(xdom[1])]" }] },
              # A window that already spans (nearly) the whole year cannot move, so
              # dragging on it starts a new selection instead.
              { name: "ovFull", value: false,
on: [{ events: "@ovBrush:mousedown", update: "time(xdom[1]) - time(xdom[0]) >= 0.97 * #{ext}" }] },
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
            axes: [{ orient: "bottom", scale: "xo", format: sig("tExtent[1] - tExtent[0] > 200 * 864e5 ? '%b %Y' : '%b %d'"), formatType: "utc", labelFontSize: 13, grid: true, tickCount: 12, domain: false }],
            marks: overview_marks }
        end

        # New brush selection from the press point to the pointer (ignores jitter under 4px).
        def overview_select
          "(abs(x() - ovDown) < 4 ? xdom : [time(invert('xo', clamp(min(ovDown, x()), 0, W))), " \
            "time(invert('xo', clamp(max(ovDown, x()), 0, W)))])"
        end

        BX0 = "scale('xo', xdom[0])"
        BX1 = "scale('xo', xdom[1])"

        # The whole window's close as a filled line, with the brush over it.
        def overview_marks
          [
            { type: "area", from: { data: "prices" }, interactive: false,
              encode: { enter: { x: sf("xo", "t"), y: sf("yo", "c"), y2: val(OV_H), fill: val(gradient(C[:blue], top: 0.4)) } } },
            { type: "line", from: { data: "prices" }, interactive: false,
              encode: { enter: { x: sf("xo", "t"), y: sf("yo", "c"), stroke: val(C[:blue]), strokeWidth: val(1.5) } } },
            { type: "rect", name: "ovBg", encode: { enter: { x: val(0), x2: sig("W"), y: val(0), y2: val(OV_H), fill: val("transparent"), cursor: val("crosshair") } } }
          ] + overview_brush_marks
        end

        # Dimmed shoulders outside the window, the window itself, its two resize handles, the caption.
        def overview_brush_marks
          [
            overview_dim("0", BX0), overview_dim(BX1, "W"),
            { type: "rect", name: "ovBrush",
              encode: { update: { x: sig(BX0), x2: sig(BX1), y: val(0), y2: val(OV_H), fill: val(C[:blue]), fillOpacity: val(0.1),
                                  stroke: val(C[:blue]), strokeWidth: val(1.5), cursor: val("move") } } },
            overview_handle("ovL", BX0), overview_handle("ovR", BX1),
            text(x: 0, y: -10, text: sig("'OVERVIEW · ' + format(spanDays, 'd') + ' days shown · drag to select, drag the window to move, pull its edges to resize'"),
                 size: 13, color: C[:muted])
          ]
        end

        def overview_dim(x_expr, x2_expr)
          { type: "rect", interactive: false,
            encode: { update: { x: sig(x_expr), x2: sig(x2_expr), y: val(0), y2: val(OV_H), fill: val("#000000"), fillOpacity: val(0.5) } } }
        end

        def overview_handle(name, x_expr)
          { type: "rect", name: name, encode: { update: { xc: sig(x_expr), width: val(10), y: val(OV_H * 0.2), y2: val(OV_H * 0.8),
                                                           fill: val(C[:blue]), cornerRadius: val(3), cursor: val("ew-resize") } } }
        end

        # ---- calendar heatmap ---------------------------------------------------

        # Calendar month labels: every month when cells are large, only each
        # January once they are too small for that. The window's first month
        # also carries the year, unless it is too short to hold its label
        # without running into the next one.
        #
        # @param cell [Integer] calendar cell size in pixels
        # @return [String] Vega expression
        def month_label(cell)
          if cell < 14
            # Starting in November or December would collide with the next January.
            first = "datum.t0 === tExtent[0] && utcmonth(datum.t0) < 10"
            return "utcmonth(datum.t0) === 0 || (#{first}) ? utcFormat(datum.t0, '%Y') : ''"
          end

          first = "datum.t0 === tExtent[0]"
          "#{first} && datum.cols * #{cell} < 75 ? '' : utcmonth(datum.t0) === 0 || #{first} ? " \
            "utcFormat(datum.t0, '%b %Y') : utcFormat(datum.t0, '%b')"
        end

        # One cell per trading day, one column per week. `cell` shrinks for
        # windows longer than a year so the heatmap stays within the detail width.
        def calendar_group(cell)
          box = cell > 8 ? cell - 3 : cell - 1
          { type: "group", encode: { enter: { x: val(44), y: val(calendar_y) } },
            marks: [
              text(x: -44, y: -40, text: "DAILY RETURNS · each cell one trading day · click a cell to zoom to its month",
                   size: 13, weight: 800, color: C[:muted]),
              text(from: "weekdays", x: -8, y: sig("(datum.d - 1) * #{cell} + #{(cell / 2) + 4}"),
                   text: sig(cell >= 12 ? "datum.label" : "''"), size: 12, color: C[:muted], align: "right"),
              calendar_cells(cell, box),
              text(from: "calMonths", x: sig("datum.w * #{cell}"), y: -8, text: sig(month_label(cell)),
                   size: 13, weight: 700, color: C[:text])
            ] }
        end

        def calendar_cells(cell, box)
          tip = sig("{'Date': utcFormat(datum.t, '%a %b %d, %Y'), 'Return': isValid(datum.ret) ? format(datum.ret / 100, '+.2%') : '—', " \
                    "'Close': format(datum.c, ',.2f'), 'Volume': format(datum.v, '.3~s'), 'Click': 'zoom to month'}")
          { type: "rect", name: "calCell", from: { data: "cal" },
            encode: { update: { x: sig("datum.wk * #{cell}"), y: sig("(datum.dow - 1) * #{cell}"), width: val(box), height: val(box),
                                fill: sig("isValid(datum.ret) ? scale('calColor', datum.ret) : '#1b2029'"),
                                cornerRadius: val(cell > 8 ? 3 : 1), opacity: sig("datum.inView ? 1 : 0.3"), cursor: val("pointer"), tooltip: tip,
                                stroke: sig("isValid(rd) && datum.t === rd.t ? '#ffffff' : null"), strokeWidth: val(cell > 8 ? 2 : 1) } } }
        end
      end
    end
  end
end
