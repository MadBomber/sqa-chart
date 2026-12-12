# frozen_string_literal: true

module Dashboard
  # The right-hand column: snapshot grid, analyst ratings, gauges, return
  # distribution, return/volume density, and the recent pattern list.
  module Spec
    ROW = 25
    SNAP_ROWS = 15

    module_function

    def side_y(section)
      { snapshot: HEADER, ratings: HEADER + 40 + (SNAP_ROWS * ROW) + 30, gauges: HEADER + 40 + (SNAP_ROWS * ROW) + 128,
        hist: HEADER + 40 + (SNAP_ROWS * ROW) + 330, scatter: HEADER + 40 + (SNAP_ROWS * ROW) + 330 + HIST_H + 124,
        patterns: HEADER + 40 + (SNAP_ROWS * ROW) + 330 + HIST_H + 124 + SC_H + 92 }.fetch(section)
    end

    def side_group(section, marks, axes: [])
      { type: "group", encode: { enter: { x: v(RX), y: v(side_y(section)) } }, axes: axes, marks: marks }
    end

    def section_title(label, sub = nil)
      [text(x: 0, y: 0, text: label, size: 14, weight: 800, color: C[:muted])] +
        (sub ? [text(x: RW, y: 0, text: sub, size: 12, color: C[:muted], align: "right")] : [])
    end

    def side_marks(meta)
      [snapshot_group(meta), ratings_group, gauges_group, histogram_group, scatter_group, patterns_group]
    end

    def snapshot_group(meta)
      col_x = "datum.col * #{(RW / 2) + 8}"
      tone = "datum.tone === 'up' ? '#{C[:up]}' : datum.tone === 'down' ? '#{C[:down]}' : datum.tone === 'warn' ? '#{C[:gold]}' : '#{C[:text]}'"
      side_group(:snapshot, section_title("SNAPSHOT", "fundamentals as of #{meta[:fundamentalsAsOf] || 'n/a'}") + [
        { type: "rule", from: { data: "snapshot" }, interactive: false,
          encode: { update: { x: s(col_x), x2: s("#{col_x} + #{(RW / 2) - 8}"), y: s("32 + datum.row * #{ROW}"), stroke: v(C[:grid]) } } },
        text(from: "snapshot", x: s(col_x), y: s("26 + datum.row * #{ROW}"), text: s("datum.k"), size: 13, color: C[:muted]),
        text(from: "snapshot", x: s("#{col_x} + #{(RW / 2) - 8}"), y: s("26 + datum.row * #{ROW}"), text: s("datum.v"), size: 13,
             weight: 800, color: s(tone), align: "right")
      ])
    end

    def ratings_group
      tip = s("{'Rating': datum.rating, 'Analysts': datum.n, 'Share': format(datum.n / datum.total, '.0%')}")
      side_group(:ratings, [
        text(x: 0, y: 0, text: s("data('ratings').length ? 'ANALYST RATINGS · ' + data('ratings')[0].total + ' analysts · recom ' + " \
                                 "format(data('ratings')[0].wsum / data('ratings')[0].total, '.2f') : ''"),
             size: 14, weight: 800, color: C[:muted]),
        { type: "rect", from: { data: "ratings" },
          encode: { update: { x: sf("rx", "x0"), x2: sf("rx", "x1", offset: -2), y: v(12), height: v(30), fill: sf("rateColor", "rating"),
                              cornerRadius: v(3), tooltip: tip } } },
        text(from: "ratings", x: s("scale('rx', (datum.x0 + datum.x1) / 2)"), y: 32, text: s("datum.n > 2 ? datum.n : ''"), size: 14,
             weight: 800, color: "#0b0e14", align: "center"),
        text(from: "ratings", x: s("datum.order * #{RW / 5}"), y: 60, text: s("datum.rating"), size: 12, weight: 700,
             color: sf("rateColor", "rating")),
        text(from: "ratings", x: s("datum.order * #{RW / 5}"), y: 77,
             text: s("datum.n + (datum.total ? ' · ' + format(datum.n / datum.total, '.0%') : '')"), size: 12, color: C[:muted])
      ])
    end

    # Three dials that follow the crosshair: RSI, position in the 52-week
    # range, ADX trend strength.
    def gauges_group
      r = 50
      cx = (RW / 6) - 4
      cy = 62
      angle = ->(expr) { "-2.356 + 4.712 * clamp((#{expr}) / parent.max, 0, 1)" }
      value = "rd[parent.key]"
      dial = {
        type: "group", from: { data: "gauges" }, encode: { update: { x: { field: "x" }, y: v(0) } },
        marks: [
          { type: "arc", from: { data: "gaugeZones" }, interactive: false,
            encode: { update: { x: v(cx), y: v(cy), innerRadius: v(r - 9), outerRadius: v(r), startAngle: s(angle.call("datum.from")),
                                endAngle: s(angle.call("datum.to")), fill: s("datum.color"), opacity: s("datum.g === parent.key ? 0.45 : 0") } } },
          { type: "arc", interactive: false,
            encode: { update: { x: v(cx), y: v(cy), innerRadius: v(r - 9), outerRadius: v(r), startAngle: v(-2.356),
                                endAngle: s("isValid(rd) ? #{angle.call(value)} : -2.356"),
                                fill: s("#{value} >= parent.hi ? parent.hiColor : #{value} <= parent.lo ? parent.loColor : '#{C[:blue]}'") } } },
          { type: "rule", interactive: false,
            encode: { update: { x: v(cx), y: v(cy), x2: s("#{cx} + #{r - 14} * sin(#{angle.call(value)})"),
                                y2: s("#{cy} - #{r - 14} * cos(#{angle.call(value)})"), stroke: v(C[:text]), strokeWidth: v(2.5),
                                strokeCap: v("round") } } },
          text(x: cx, y: cy + 24, text: s("isValid(rd) ? format(#{value}, '.1f') : ''"), size: 20, weight: 800, align: "center"),
          text(x: cx, y: cy + 46, text: s("parent.label"), size: 13, color: C[:muted], align: "center")
        ]
      }
      side_group(:gauges, section_title("GAUGES", "follow the crosshair") + [dial])
    end

    def histogram_group
      bars = { type: "rect", from: { data: "retHist" },
               encode: { update: { x: sf("hx", "b0", offset: 1), x2: sf("hx", "b1"), y: sf("hy", "count"), y2: { scale: "hy", value: 0 },
                                   fill: s("datum.b1 <= 0 ? '#{C[:down]}' : '#{C[:up]}'"), fillOpacity: v(0.55),
                                   tooltip: s("{'Return': format(datum.b0, '+.1f') + '% to ' + format(datum.b1, '+.1f') + '%', 'Days': datum.count}") } } }
      kde = { type: "line", from: { data: "retKde" }, interactive: false,
              encode: { update: { x: sf("hx", "value"), y: sf("hy", "y"), stroke: v(C[:text]), strokeWidth: v(2), interpolate: v("monotone") } } }
      norm = { type: "line", from: { data: "retNorm" }, interactive: false,
               encode: { update: { x: sf("hx", "x"), y: sf("hy", "y"), stroke: v(C[:gold]), strokeWidth: v(1.6), strokeDash: v([5, 4]) } } }
      today = { type: "rule", interactive: false,
                encode: { update: { x: s("isValid(rd) && isValid(rd.ret) ? scale('hx', rd.ret) : -999"), y: v(0), y2: v(HIST_H),
                                    stroke: v(C[:blue]), strokeWidth: v(2.5) } } }
      stats = "'μ ' + format(retStat.mu, '+.2f') + '%   σ ' + format(retStat.sd, '.2f') + '%   annualized σ ' + " \
              "format(retStat.sd * sqrt(252), '.0f') + '%   n ' + retStat.n"
      side_group(:hist,
                 section_title("DAILY RETURN DISTRIBUTION", "visible range") +
                   [{ type: "group", encode: { enter: { y: v(28), width: v(RW), height: v(HIST_H) } },
                      axes: [{ orient: "bottom", scale: "hx", tickCount: 8, grid: false, encode: label_text("datum.value + '%'") },
                             { orient: "left", scale: "hy", tickCount: 4, grid: true, gridOpacity: 0.5, labelFontSize: 11 }],
                      marks: [bars, kde, norm, today,
                              text(x: RW, y: 14, text: "— density   - - normal fit   | crosshair day", size: 11, color: C[:muted], align: "right")] },
                    text(x: 0, y: HIST_H + 78, text: s(stats), size: 13, weight: 700)])
    end

    def scatter_group
      points = { type: "symbol", from: { data: "rv" },
                 encode: { update: { x: sf("sx", "ret"), y: sf("sy", "rvol"), size: v(34), fill: s("datum.ret >= 0 ? '#{C[:up]}' : '#{C[:down]}'"),
                                     fillOpacity: v(0.7),
                                     tooltip: s("{'Date': utcFormat(datum.t, '%b %d, %Y'), 'Return': format(datum.ret / 100, '+.2%'), 'Rel volume': format(datum.rvol, '.2f') + '×'}") } } }
      contours = { type: "path", from: { data: "contours" }, interactive: false,
                   encode: { update: { stroke: sf("contourColor", "contour.value"), strokeWidth: v(1.4), fill: v(nil) } },
                   transform: [{ type: "geopath", field: "datum.contour" }] }
      focus = { type: "symbol", interactive: false,
                encode: { update: { x: s("isValid(rd) && isValid(rd.ret) ? scale('sx', rd.ret) : -999"), y: s("isValid(rd) && rd.rvol > 0 ? scale('sy', rd.rvol) : -999"),
                                    size: v(260), fill: v(nil), stroke: v(C[:text]), strokeWidth: v(2.5) } } }
      side_group(:scatter,
                 section_title("RETURN vs RELATIVE VOLUME", "2-D kernel density") +
                   [{ type: "group", encode: { enter: { y: v(28), width: v(RW), height: v(SC_H) } },
                      axes: [{ orient: "bottom", scale: "sx", tickCount: 6, grid: true, gridOpacity: 0.4, encode: label_text("datum.value + '%'"),
                               title: "daily return", titleFontSize: 12 },
                             { orient: "left", scale: "sy", tickCount: 5, grid: true, gridOpacity: 0.4, encode: label_text("datum.value + '×'"),
                               title: "relative volume (log)", titleFontSize: 12 }],
                      # Only the contours are clipped: clipping the group would clip its axes too.
                      marks: [{ type: "group", encode: { enter: { width: v(RW), height: v(SC_H), clip: v(true) } }, marks: [contours] },
                              points, focus] }])
    end

    def patterns_group
      row_y = "18 + datum.rn * 26"
      side_group(:patterns, section_title("RECENT CANDLE PATTERNS", "visible range · click to zoom") + [
        { type: "rect", name: "patRow", from: { data: "patList" },
          encode: { update: { x: v(0), width: v(RW), y: s("#{row_y} - 18"), height: v(24), fill: v("#ffffff"), fillOpacity: v(0.0),
                              cursor: v("pointer") },
                    hover: { fillOpacity: v(0.07) } } },
        text(from: "patList", x: 0, y: s(row_y), text: s("utcFormat(datum.t, '%b %d')"), size: 13, color: C[:muted]),
        text(from: "patList", x: 70, y: s(row_y), text: s("datum.dir > 0 ? '▲' : '▼'"), size: 13,
             color: s("datum.dir > 0 ? '#{C[:up]}' : '#{C[:down]}'")),
        text(from: "patList", x: 92, y: s(row_y), text: s("datum.name"), size: 13, weight: 700),
        text(from: "patList", x: RW, y: s(row_y), text: s("datum.dir > 0 ? 'bullish' : 'bearish'"), size: 13,
             color: s("datum.dir > 0 ? '#{C[:up]}' : '#{C[:down]}'"), align: "right")
      ])
    end
  end
end
