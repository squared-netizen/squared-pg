# kit.cli - implementation notes

Consumer-facing counterpart: [../../programmer/kits/kit.cli.md](../../programmer/kits/kit.cli.md)

kit.cli is squared's (`kits/kit.cli/` in the squared repository): its module is
`tree/sq_kit/cli/cli.cppm` and its build file `tree/sq/build/kit_cli.lua`,
which returns `uses = {"sq.text"}`. Its test, `kits/kit.cli/test/cli_test.cpp`,
is not shipped: squared's `tools/test_templates.lua` runs it in a
template.terminal.cpp workspace.

Why it is what it is (Jesse's answers in the template audit, 2026-12-21):

- **Named kit.cli, namespace `sq::cli`:** kit.terminal's `sq::term` was
  squared-core's `sq.term` namespace too.
- **Patterns, not `<regex>`:** words and `--name=value` are read with
  `sq.text`, the engine sqedit's patterns moved to; the regex helpers caught
  `std::regex_error`, and squared builds toward no exceptions.
- **Colour and clear codes in the module:** made at compile time, held in a
  24-byte array; no allocation.
- **No `FileHandle`:** files are `sq.files`' business.

Until 2026-12-21 this was kit.terminal, a header (`sq_kit/include/terminal/terminal.hpp`);
squared-pg's tests and smoke test moved to kit.cli when squared-pg pinned the
squared that has it.
