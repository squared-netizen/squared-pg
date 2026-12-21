# kit.cli

Developer-facing counterpart: [../../developer/kits/kit.cli.md](../../developer/kits/kit.cli.md)

A command-line program's toolkit, as one module: `import cli;`, namespace
`sq::cli`. It lives in squared's `kits/kit.cli/`. Renamed from kit.terminal on
2026-12-21 (the template audit: [../../plans/templates.md](../../plans/templates.md)).

```sh
sqpg new hello -t template.terminal.cpp -k kit.cli
sqpg new hello -t template.term.edu.cpp -k kit.cli   # the teaching template
```

It is built on squared's `sq.text`, so the workspace builds on the installed
squared (`pkg install squared`).

| Part | What |
|---|---|
| Colour | `foreground`, `background` (16 colours), `_256`, `_rgb`; `ansi::bold`, `reset`, `clear`, `clear_line`, `home`; `colour_enabled()`: false in a pipe, for `TERM=dumb`, or under `NO_COLOR` |
| Words | `split_words(line)`: "quotes", 'quotes' and `\` escapes; `word_grammar()` for patterns of your own |
| Commands | a `constexpr` table of `Command` (name, usage, summary, word counts, function); `run_command`, `print_help` |
| Options | `read_options(table, argc, argv)`: `--name`, `--name=value`, `--name value`, `-v`, `-abc`, `-oVALUE`, `--`; `print_options` |
| Console | `read_line`, `ask`, `confirm`, `read_all`, `parse_number` |

Errors are `sq.errors` codes with the byte or the argument where they
happened; nothing throws.
