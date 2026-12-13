# frozen_string_literal: true

module SQA
  module Chart
    class Dashboard
      # The right-hand column: snapshot grid, analyst ratings, gauges, return
      # distribution, return/volume density, and the recent pattern list.
      module Spec
        ROW = 25
        SNAP_ROWS = 15

        module_function

        # Vertical space each right-column section takes before the next one starts.
        SIDE_HEIGHTS = { snapshot: 40 + (SNAP_ROWS * ROW) + 30, ratings: 98, gauges: 202,
                         hist: HIST_H + 124, scatter: SC_H + 92 }.freeze

        # @param section [Symbol] :snapshot, :ratings, :gauges, :hist, :scatter or :patterns
        # @return [Integer] the section's top edge
        def side_y(section)
          above = SIDE_HEIGHTS.keys.take_while { it != section }
          HEADER + above.sum { SIDE_HEIGHTS[it] }
        end

        def side_group(section, marks, axes: [])
          { type: "group", encode: { enter: { x: val(RX), y: val(side_y(section)) } }, axes: axes, marks: marks }
        end

        def section_title(label, sub = nil)
          [text(x: 0, y: 0, text: label, size: 14, weight: 800, color: C[:muted])] +
            (sub ? [text(x: RW, y: 0, text: sub, size: 12, color: C[:muted], align: "right")] : [])
        end

        def side_marks(meta)
          [snapshot_group(meta), ratings_group, gauges_group, histogram_group, scatter_group, patterns_group]
        end

        def snapshot_group(meta)
          half = RW / 2
          col_x = "datum.col * #{half + 8}"
          tone = "datum.tone === 'up' ? '#{C[:up]}' : datum.tone === 'down' ? '#{C[:down]}' : datum.tone === 'warn' ? '#{C[:gold]}' : '#{C[:text]}'"
          side_group(:snapshot, section_title("SNAPSHOT", "fundamentals as of #{meta[:fundamentalsAsOf] || 'n/a'}") + [
            { type: "rule", from: { data: "snapshot" }, interactive: false,
              encode: { update: { x: sig(col_x), x2: sig("#{col_x} + #{half - 8}"), y: sig("32 + datum.row * #{ROW}"), stroke: val(C[:grid]) } } },
            text(from: "snapshot", x: sig(col_x), y: sig("26 + datum.row * #{ROW}"), text: sig("datum.k"), size: 13, color: C[:muted]),
            text(from: "snapshot", x: sig("#{col_x} + #{half - 8}"), y: sig("26 + datum.row * #{ROW}"), text: sig("datum.v"), size: 13,
                 weight: 800, color: sig(tone), align: "right")
          ])
        end

        def ratings_group
          tip = sig("{'Rating': datum.rating, 'Analysts': datum.n, 'Share': format(datum.n / datum.total, '.0%')}")
          side_group(:ratings, [
                       text(x: 0, y: 0, text: sig("data('ratings').length && data('ratings')[0].total ? 'ANALYST RATINGS · ' + data('ratings')[0].total + ' analysts · recom ' + " \
                                                  "format(data('ratings')[0].wsum / data('ratings')[0].total, '.2f') : 'ANALYST RATINGS · none stored'"),
                            size: 14, weight: 800, color: C[:muted]),
                       { type: "rect", from: { data: "ratings" },
                         encode: { update: { x: sf("rx", "x0"), x2: sf("rx", "x1", offset: -2), y: val(12), height: val(30), fill: sf("rateColor", "rating"),
                                             cornerRadius: val(3), tooltip: tip } } },
                       text(from: "ratings", x: sig("scale('rx', (datum.x0 + datum.x1) / 2)"), y: 32, text: sig("datum.n > 2 ? datum.n : ''"), size: 14,
                            weight: 800, color: "#0b0e14", align: "center"),
                       text(from: "ratings", x: sig("datum.order * #{RW / 5}"), y: 60, text: sig("datum.rating"), size: 12, weight: 700,
                            color: sf("rateColor", "rating")),
                       text(from: "ratings", x: sig("datum.order * #{RW / 5}"), y: 77,
                            text: sig("datum.n + (datum.total ? ' · ' + format(datum.n / datum.total, '.0%') : '')"), size: 12, color: C[:muted])
                     ])
        end

        # Three dials that follow the crosshair: RSI, position in the 52-week
        # range, ADX trend strength.
        # Dial geometry: radius, center, and the value each dial reads from the crosshair row.
        GAUGE_R  = 50
        GAUGE_CX = (RW / 6) - 4
        GAUGE_CY = 62
        GAUGE_VALUE = "rd[parent.key]"

        # @param expr [String] Vega expression for a value on the dial's 0..parent.max scale
        # @return [String] Vega expression for its angle in radians (a 270-degree sweep)
        def gauge_angle(expr) = "-2.356 + 4.712 * clamp((#{expr}) / parent.max, 0, 1)"

        def gauges_group
          dial = { type: "group", from: { data: "gauges" }, encode: { update: { x: { field: "x" }, y: val(0) } },
                   marks: gauge_arcs + gauge_readout }
          side_group(:gauges, section_title("GAUGES", "follow the crosshair") + [dial])
        end

        # The colored zones, then the filled arc up to the current value.
        def gauge_arcs
          ring = { x: val(GAUGE_CX), y: val(GAUGE_CY), innerRadius: val(GAUGE_R - 9), outerRadius: val(GAUGE_R) }
          value = GAUGE_VALUE
          [{ type: "arc", from: { data: "gaugeZones" }, interactive: false,
             encode: { update: ring.merge(startAngle: sig(gauge_angle("datum.from")), endAngle: sig(gauge_angle("datum.to")),
                                          fill: sig("datum.color"), opacity: sig("datum.g === parent.key ? 0.45 : 0")) } },
           { type: "arc", interactive: false,
             encode: { update: ring.merge(startAngle: val(-2.356), endAngle: sig("isValid(rd) ? #{gauge_angle(value)} : -2.356"),
                                          fill: sig("#{value} >= parent.hi ? parent.hiColor : #{value} <= parent.lo ? parent.loColor : '#{C[:blue]}'")) } }]
        end

        # Needle, value, and label.
        def gauge_readout
          cx = GAUGE_CX
          cy = GAUGE_CY
          len = GAUGE_R - 14
          angle = gauge_angle(GAUGE_VALUE)
          [{ type: "rule", interactive: false,
             encode: { update: { x: val(cx), y: val(cy), x2: sig("#{cx} + #{len} * sin(#{angle})"), y2: sig("#{cy} - #{len} * cos(#{angle})"),
                                 stroke: val(C[:text]), strokeWidth: val(2.5), strokeCap: val("round") } } },
           text(x: cx, y: cy + 24, text: sig("isValid(rd) ? format(#{GAUGE_VALUE}, '.1f') : ''"), size: 20, weight: 800, align: "center"),
           text(x: cx, y: cy + 46, text: sig("parent.label"), size: 13, color: C[:muted], align: "center")]
        end

        RET_STATS = "'μ ' + format(retStat.mu, '+.2f') + '%   σ ' + format(retStat.sd, '.2f') + '%   annualized σ ' + " \
                    "format(retStat.sd * sqrt(252), '.0f') + '%   n ' + retStat.n"

        def histogram_group
          side_group(:hist,
                     section_title("DAILY RETURN DISTRIBUTION", "visible range") +
                       [{ type: "group", encode: { enter: { y: val(28), width: val(RW), height: val(HIST_H) } },
                          axes: [{ orient: "bottom", scale: "hx", tickCount: 8, grid: false, encode: label_text("datum.value + '%'") },
                                 { orient: "left", scale: "hy", tickCount: 4, grid: true, gridOpacity: 0.5, labelFontSize: 11 }],
                          marks: histogram_marks },
                        text(x: 0, y: HIST_H + 78, text: sig(RET_STATS), size: 13, weight: 700)])
        end

        # Bars, kernel density, normal fit, and a rule at the crosshair day's return.
        def histogram_marks
          bars = { type: "rect", from: { data: "retHist" },
                   encode: { update: { x: sf("hx", "b0", offset: 1), x2: sf("hx", "b1"), y: sf("hy", "count"), y2: { scale: "hy", value: 0 },
                                       fill: sig("datum.b1 <= 0 ? '#{C[:down]}' : '#{C[:up]}'"), fillOpacity: val(0.55),
                                       tooltip: sig("{'Return': format(datum.b0, '+.1f') + '% to ' + format(datum.b1, '+.1f') + '%', 'Days': datum.count}") } } }
          kde = { type: "line", from: { data: "retKde" }, interactive: false,
                  encode: { update: { x: sf("hx", "value"), y: sf("hy", "y"), stroke: val(C[:text]), strokeWidth: val(2), interpolate: val("monotone") } } }
          norm = { type: "line", from: { data: "retNorm" }, interactive: false,
                   encode: { update: { x: sf("hx", "x"), y: sf("hy", "y"), stroke: val(C[:gold]), strokeWidth: val(1.6), strokeDash: val([5, 4]) } } }
          today = { type: "rule", interactive: false,
                    encode: { update: { x: sig("isValid(rd) && isValid(rd.ret) ? scale('hx', rd.ret) : -999"), y: val(0), y2: val(HIST_H),
                                        stroke: val(C[:blue]), strokeWidth: val(2.5) } } }
          [bars, kde, norm, today,
           text(x: RW, y: 14, text: "— density   - - normal fit   | crosshair day", size: 11, color: C[:muted], align: "right")]
        end

        def scatter_group
          points = { type: "symbol", from: { data: "rv" },
                     encode: { update: { x: sf("sx", "ret"), y: sf("sy", "rvol"), size: val(34), fill: sig("datum.ret >= 0 ? '#{C[:up]}' : '#{C[:down]}'"),
                                         fillOpacity: val(0.7),
                                         tooltip: sig("{'Date': utcFormat(datum.t, '%b %d, %Y'), 'Return': format(datum.ret / 100, '+.2%'), 'Rel volume': format(datum.rvol, '.2f') + '×'}") } } }
          contours = { type: "path", from: { data: "contours" }, interactive: false,
                       encode: { update: { stroke: sf("contourColor", "contour.value"), strokeWidth: val(1.4), fill: val(nil) } },
                       transform: [{ type: "geopath", field: "datum.contour" }] }
          focus = { type: "symbol", interactive: false,
                    encode: { update: { x: sig("isValid(rd) && isValid(rd.ret) ? scale('sx', rd.ret) : -999"), y: sig("isValid(rd) && rd.rvol > 0 ? scale('sy', rd.rvol) : -999"),
                                        size: val(260), fill: val(nil), stroke: val(C[:text]), strokeWidth: val(2.5) } } }
          side_group(:scatter,
                     section_title("RETURN vs RELATIVE VOLUME", "2-D kernel density") +
                       [{ type: "group", encode: { enter: { y: val(28), width: val(RW), height: val(SC_H) } },
                          axes: [{ orient: "bottom", scale: "sx", tickCount: 6, grid: true, gridOpacity: 0.4, encode: label_text("datum.value + '%'"),
                                   title: "daily return", titleFontSize: 12 },
                                 { orient: "left", scale: "sy", tickCount: 5, grid: true, gridOpacity: 0.4, encode: label_text("datum.value + '×'"),
                                   title: "relative volume (log)", titleFontSize: 12 }],
                          # Only the contours are clipped: clipping the group would clip its axes too.
                          marks: [{ type: "group", encode: { enter: { width: val(RW), height: val(SC_H), clip: val(true) } }, marks: [contours] },
                                  points, focus] }])
        end

        def patterns_group
          row_y = "18 + datum.rn * 26"
          row = sig(row_y)
          side_group(:patterns, section_title("RECENT CANDLE PATTERNS", "visible range · click to zoom") + [
            { type: "rect", name: "patRow", from: { data: "patList" },
              encode: { update: { x: val(0), width: val(RW), y: sig("#{row_y} - 18"), height: val(24), fill: val("#ffffff"), fillOpacity: val(0.0),
                                  cursor: val("pointer") },
                        hover: { fillOpacity: val(0.07) } } },
            text(from: "patList", x: 0, y: row, text: sig("utcFormat(datum.t, '%b %d')"), size: 13, color: C[:muted]),
            text(from: "patList", x: 70, y: row, text: sig("datum.dir > 0 ? '▲' : '▼'"), size: 13,
                 color: sig("datum.dir > 0 ? '#{C[:up]}' : '#{C[:down]}'")),
            text(from: "patList", x: 92, y: row, text: sig("datum.name"), size: 13, weight: 700),
            text(from: "patList", x: RW, y: row, text: sig("datum.dir > 0 ? 'bullish' : 'bearish'"), size: 13,
                 color: sig("datum.dir > 0 ? '#{C[:up]}' : '#{C[:down]}'"), align: "right")
          ])
        end
      end
    end
  end
end
