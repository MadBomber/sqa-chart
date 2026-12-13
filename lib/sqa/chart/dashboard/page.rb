# frozen_string_literal: true

require "json"

module SQA
  module Chart
    class Dashboard
      # The single HTML page that hosts the dashboard: control bar, the Vega
      # view, and an educational-use footer. Vega, Vega-Lite and vega-embed
      # load from a CDN, so the page needs a network connection to draw.
      module Page
        TEMPLATE = <<~HTML
          <!DOCTYPE html>
          <html lang="en">
          <head>
          <meta charset="utf-8">
          <title>{{TITLE}} · Vega dashboard</title>
          <meta name="viewport" content="width=device-width, initial-scale=1">
          <script src="https://cdn.jsdelivr.net/npm/vega@6"></script>
          <script src="https://cdn.jsdelivr.net/npm/vega-lite@6"></script>
          <script src="https://cdn.jsdelivr.net/npm/vega-embed@7"></script>
          <style>
            :root { --bg: #0b0e14; --panel: #11151c; --border: #2b323d; --text: #f2f2f2; --muted: #9aa4b2; --accent: #4dc9ff; }
            * { box-sizing: border-box; }
            body { margin: 0; background: var(--bg); color: var(--text);
                   font: 15px/1.4 Inter, -apple-system, "Helvetica Neue", Arial, sans-serif; }
            .controls { position: sticky; top: 0; z-index: 10; display: flex; flex-wrap: wrap; gap: 10px 26px; align-items: center;
                        padding: 12px 24px; background: rgba(11, 14, 20, 0.94); border-bottom: 1px solid var(--border);
                        backdrop-filter: blur(6px); }
            .controls .group { display: flex; flex-wrap: wrap; gap: 6px 16px; align-items: center; }
            .vega-bind { display: inline-flex; align-items: center; gap: 6px; }
            .vega-bind-name { color: var(--muted); font-weight: 700; text-transform: uppercase; font-size: 13px; letter-spacing: .04em; margin-right: 4px; }
            .vega-bind label { display: inline-flex; align-items: center; gap: 4px; cursor: pointer; }
            .vega-bind select { background: var(--panel); color: var(--text); border: 1px solid var(--border); border-radius: 6px;
                                padding: 5px 8px; font-size: 15px; }
            .vega-bind input[type=radio], .vega-bind input[type=checkbox] { accent-color: var(--accent); width: 17px; height: 17px; }
            .vega-bind-radio label { padding: 3px 8px; border: 1px solid var(--border); border-radius: 6px; }
            #ctl-toggles .vega-bind label { padding: 3px 8px; border: 1px solid var(--border); border-radius: 6px; }
            #ctl-toggles .vega-bind-name { text-transform: none; letter-spacing: 0; font-size: 14px; color: var(--text); font-weight: 600; }
            main { padding: 18px 24px 8px; overflow-x: auto; }
            footer { padding: 12px 24px 28px; color: var(--muted); font-size: 13px; border-top: 1px solid var(--border); }
            footer strong { color: var(--text); }
            #vis canvas { display: block; }
            .vega-embed summary { background: var(--panel) !important; }
          </style>
          </head>
          <body>
          <div class="controls">
            <div class="group" id="ctl-range"></div>
            <div class="group" id="ctl-type"></div>
            <div class="group" id="ctl-trend"></div>
            <div class="group" id="ctl-osc"></div>
            <div class="group" id="ctl-toggles"></div>
          </div>
          <main><div id="vis"></div></main>
          <footer>
            <strong>Educational use only — not investment advice.</strong>
            Daily bars from the sqa market store, {{SPAN}} through {{ASOF}}; indicators from sqa-tai (TA-Lib); fundamentals from sqa's stored company overview.
            Volume profile, value area, regression channel, Fibonacci levels, crosses, drawdown, peer rebasing and densities are computed live by Vega.
            Generated {{GENERATED}}.
          </footer>
          <script>
            const spec = {{SPEC}};
            vegaEmbed("#vis", spec, {
              renderer: "canvas",
              actions: { export: true, source: true, compiled: false, editor: true },
              tooltip: { theme: "dark" }
            }).then(result => {
              window.view = result.view;   // for the browser console: view.signal("xdom"), view.data("visible")
            }).catch(err => {
              document.getElementById("vis").innerHTML = "<pre style='color:#ff4d5e'>" + err + "</pre>";
              console.error(err);
            });
          </script>
          </body>
          </html>
        HTML

        module_function

        # @param spec [Hash] Vega spec from {Spec.build}
        # @param meta [Hash] header metadata from {Dataset.build}
        # @param generated_at [Time]
        # @return [String] a complete HTML document
        def render(spec, meta, generated_at: Time.now)
          TEMPLATE.gsub("{{TITLE}}", escape("#{meta[:ticker]} · #{meta[:name]}"))
                  .gsub("{{ASOF}}", meta[:asOf].to_s)
                  .gsub("{{SPAN}}", meta[:span].to_s)
                  .gsub("{{GENERATED}}", generated_at.strftime("%Y-%m-%d %H:%M"))
                  .sub("{{SPEC}}") { script_json(spec) }
        end

        # JSON safe to embed in a <script> element.
        def script_json(spec) = JSON.generate(spec).gsub("</", "<\\/")

        def escape(text) = text.gsub("&", "&amp;").gsub("<", "&lt;").gsub(">", "&gt;")
      end
    end
  end
end
