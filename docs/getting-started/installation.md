# Installation

`sqa-chart` is a Ruby gem with two external, non-Ruby helpers: **vl-convert** renders charts,
and **imgcat** (part of iTerm2) displays them. Only vl-convert is required; imgcat is needed only
to show charts inside the terminal.

## Requirements at a glance

| Requirement | Needed for | How to get it |
|---|---|---|
| Ruby **4.0** or newer | everything | rbenv, asdf, Homebrew … (`sqa` itself requires 4.0) |
| The `sqa` gem with price history stored | everything | a dependency of `sqa-chart`; see [Price data](#price-data) |
| `vl-convert` on your `PATH` | rendering any image or HTML | [GitHub releases](https://github.com/vega/vl-convert/releases) |
| iTerm2 with `imgcat` | showing charts inline | [iterm2.com](https://iterm2.com) — *Install Shell Integration* |

## 1. Install the gem

=== "Bundler"

    ```ruby
    # Gemfile
    gem "sqa-chart"
    ```

    ```bash
    bundle install
    ```

=== "RubyGems"

    ```bash
    gem install sqa-chart
    ```

=== "From a checkout"

    ```bash
    git clone https://github.com/MadBomber/sqa-chart.git
    cd sqa-chart
    bundle install
    bin/sqa-chart --help        # runs straight from the clone
    ```

    `bin/sqa-chart` activates the checkout's own bundle before loading anything (see
    [`SQA::Chart::LaunchBundle`](../reference/launch-bundle.md)), so it works from any directory
    without `bundle exec`.

!!! note "Inside the SQA workspace"
    In the `sqa_project` workspace, dev bundle mode (`asgard dev`) points `BUNDLE_GEMFILE` at
    `Gemfile.local`, which resolves `sqa`, `sqa-tai` and `sqa-bi` from their sibling checkouts.
    Prod mode (`Gemfile`) needs a released `sqa` ≥ 0.1.0.

## 2. Install vl-convert

`vl-convert` is a single self-contained binary (it bundles the Vega and Vega-Lite JavaScript
libraries and a renderer — no Node.js or browser needed). There is no Homebrew formula; download
the build for your platform from the
[releases page](https://github.com/vega/vl-convert/releases) and put it on your `PATH`:

```bash
# macOS on Apple silicon — adjust the asset name for your platform
gh release download --repo vega/vl-convert -p 'vl-convert_osx-arm64.zip'
unzip vl-convert_osx-arm64.zip
cp bin/vl-convert ~/.local/bin/          # any directory on PATH
vl-convert --version                     # vl-convert 1.9.0
```

!!! tip "Gatekeeper"
    If macOS refuses to run a downloaded binary, clear the quarantine attribute:
    `xattr -d com.apple.quarantine ~/.local/bin/vl-convert`.

## 3. Install imgcat (optional)

`imgcat` ships with iTerm2's shell-integration utilities. In iTerm2 choose
**iTerm2 › Install Shell Integration** and include the utilities, or use the copy inside the
application bundle:

```bash
ls /Applications/iTerm.app/Contents/Resources/utilities/imgcat
```

Without iTerm2 you can still use everything else: write charts to files with
`sqa-chart TICKER -o chart.png` or `Renderer#render`.

## Price data

`sqa-chart` **never downloads prices**. It reads whatever the `sqa` gem's market store
(`sqa.db` inside sqa's `data_dir`) already holds. Fill the store with any of:

```bash
sqa-advisor --preload IBM KO MCD          # sqa-advisor's preloader
```

```ruby
require "sqa"
SQA::Stock.new(ticker: "ibm")             # loads and stores the ticker's history
```

Check what is stored:

```bash
sqa-chart --list
```

The store's location comes from sqa's configuration — `SQA_DATA_DIR`, `~/.config/sqa/sqa.yml`,
or the default `~/sqa_data`. Error messages name the database they looked in.

## Verify the installation

```bash
sqa-chart --version          # 0.0.1
sqa-chart --list             # tickers in the store
sqa-chart IBM -d 30          # a chart appears inline in iTerm2
```

If something fails, see [Troubleshooting](../cli/troubleshooting.md).
