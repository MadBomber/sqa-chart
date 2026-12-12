# SQA::Chart::Terminal

Displays images inline in iTerm2 with its `imgcat` utility.

## `Terminal.new(executable: "imgcat", width: nil)`

| Keyword | Description |
|---|---|
| `executable:` | binary name or path, e.g. `/Applications/iTerm.app/Contents/Resources/utilities/imgcat` |
| `width:` | `imgcat -W` value: character cells (`120`), pixels (`"900px"`) or percent (`"80%"`); `nil` lets imgcat choose |

## `#show(path) → true`

Runs `imgcat` on `path` with `Kernel#system` (an argument array). imgcat writes to the process's
standard output. Raises `Error` (`imgcat failed or not found (it needs iTerm2's shell integration
utilities)`) when the command is missing or fails.

## `#command(path) → Array<String>`

```ruby
SQA::Chart::Terminal.new.command("c.png")                # => ["imgcat", "c.png"]
SQA::Chart::Terminal.new(width: "80%").command("c.png")  # => ["imgcat", "-W", "80%", "c.png"]
```

## Other terminals

`Terminal` is one implementation of a one-method interface: anything with `show(path)` works with
`SQA::Chart.show` and `SQA::Chart.display`. For example, a terminal that opens charts in the
default macOS viewer instead:

```ruby
class PreviewTerminal
  def show(path)
    copy = File.join(Dir.tmpdir, File.basename(path))
    FileUtils.cp(path, copy)          # display deletes the original when show returns
    system("open", copy) or raise SQA::Chart::Error, "open failed"
  end
end

SQA::Chart.show("ibm", terminal: PreviewTerminal.new)
```
