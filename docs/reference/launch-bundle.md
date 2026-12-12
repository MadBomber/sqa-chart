# SQA::Chart::LaunchBundle

Decides which Gemfile, if any, `bin/sqa-chart` activates before it loads anything else. It mirrors
sqa-cli's `SQA::CLI::LaunchBundle`.

## Why it exists

Run from a checkout, the launcher must activate the repository's bundle: otherwise neither `lib/`
nor, in dev bundle mode, the sibling `../sqa` checkout is on the load path, and
`require "sqa/chart"` fails with a `LoadError`.

The SQA workspace's direnv exports `BUNDLE_GEMFILE` as a bare relative name (`Gemfile` or
`Gemfile.local`), which Bundler would resolve against the *current* directory. LaunchBundle
resolves it against the checkout instead, so `bin/sqa-chart` works from anywhere.

An installed gem ships no Gemfile: RubyGems has already activated its dependencies and LaunchBundle
does nothing.

The file has no dependencies, because it runs before the bundle is active.

## `LaunchBundle.gemfile_path(repo_root, env_value) → String or nil`

| Situation | Result |
|---|---|
| no `Gemfile` in `repo_root` (installed gem) | `nil` |
| `env_value` empty or unset | `<repo_root>/Gemfile` |
| `env_value` absolute and present | `env_value` |
| `env_value` relative and present in `repo_root` | `<repo_root>/<env_value>` |
| `env_value` names a missing file | `<repo_root>/Gemfile` |

## `LaunchBundle.activate!(repo_root, env: ENV) → String or nil`

Sets `env["BUNDLE_GEMFILE"]` to `gemfile_path` and requires `bundler/setup`. Returns the Gemfile
activated, or `nil` when there is none.

## The launcher

```ruby
#!/usr/bin/env ruby
require_relative "../lib/sqa/chart/launch_bundle"
SQA::Chart::LaunchBundle.activate!(File.expand_path("..", __dir__))

require "sqa/chart"
exit SQA::Chart::CLI.start(ARGV)
```

Copy this pattern for any executable that must run straight from a checkout.
