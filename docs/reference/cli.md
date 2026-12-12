# SQA::Chart::CLI

The `sqa-chart` command as a class. `bin/sqa-chart` is three lines around it; everything it does is
testable in-process. For the user-facing options see the [Command Reference](../cli/usage.md).

## `CLI.start(argv = ARGV) → Integer`

`new.run(argv)`: the executable calls `exit SQA::Chart::CLI.start(ARGV)`.

## `CLI.new(market: nil, stdout: $stdout, stderr: $stderr)`

| Keyword | Description |
|---|---|
| `market:` | market for charts and `--list`; `nil` means `SQA::Store.market`, resolved on first use |
| `stdout:` | where help, version, `--list` and `wrote FILE` go |
| `stderr:` | where error messages go |

## `#run(argv) → Integer`

Parses `argv` and acts, in this order:

1. `--version` → prints `VERSION`, returns 0.
2. `--help`, or no tickers without `--list` → prints `help`, returns 0.
3. `--list` → prints the store's tickers upper-cased on one line, returns 0.
4. `--output` with more than one ticker → error.
5. Charts each ticker in turn: displays it, or renders it to `--output` and prints `wrote FILE`.

Returns 0 on success. `SQA::Chart::Error`, `OptionParser::ParseError` and `ArgumentError` are
reported to `stderr` as `sqa-chart: <message>` and return 1. `run` never calls `exit`.

## `#parse(argv) → [Hash, Array<String>]`

The options (merged over `DEFAULTS`) and the remaining tickers:

```ruby
SQA::Chart::CLI.new.parse(%w[ibm ko -d 90 -s none])
# => [{days: 90, type: :candle, sma: [], width: nil, output: nil, list: false, help: false, version: false},
#     ["ibm", "ko"]]
```

## `#help → String`

The full usage statement: synopsis, description, options, examples and requirements.

## `DEFAULTS`

```ruby
{ days: 180, type: :candle, sma: [20, 50], width: nil, output: nil,
  list: false, help: false, version: false }
```
