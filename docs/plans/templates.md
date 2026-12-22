# Plan: templates that agree with each other and with squared

Status (2026-12-21): Sprints 1 and 2 done; Sprint 3's layout, Sprint 4's
starter code, Sprint 4a (kit.cli) and kit.termux done; the rest wait as each says.
Research: [../research/template-audit.md](../research/template-audit.md).

## Vision

Jesse, 2026-12-21, answering "Should every template make new projects
C++23?":

> yes. audit all the templates for inconsistency and compliance.

Drafted from his rules, **for Jesse to confirm**: every template makes a
workspace that builds as it comes, in C++23 with `import std;`, follows
squared's developer guidelines, and is laid out and built the same way as
every other template, so moving from one kind of project to another holds no
surprises. Templates differ only in what makes them that kind of project.

## End goal

**Must**
- Every template's project is C++23 with libc++ and `import std;`, set by
  the template, never by the compiler's default.
- Every template's project builds and its tests pass on CI, as it comes.
- Nothing a template says (manifest, AGENTS.md, README, comments) is untrue.
- Generated code follows squared's rules: modules, no owning raw pointers,
  no exceptions, errors through `sq.errors`, names that mean one thing.

**Should**
- One shared terminal build (`sq/build/terminal.lua`), as `app.lua` is
  shared, so a fix lands in every template at once.
- One `.clang-format`, `.clang-tidy` and `.gitignore` base for every template.
- `lint` and `format` verbs in every template, not only template.tui_tool.cpp.
- A page per template in squared-pg's programmer docs.

**Could**
- Write the standard into `build.lua` (`std = "c++23"`), as `cargo new`
  writes the edition, so a later change of default never changes an
  existing project.
- A `square check` that compares a workspace with the rules here.

**Extension options**
- A template of one's own (template.template) gets the shared build files,
  so it starts consistent; extensions through cartridges, as
  [squared's extension plan](https://github.com/squared-netizen/squared/blob/main/docs/plans/extensions.md) says.

Priorities: none of this costs RAM or speed at run time; one shared build
file makes builds read no more than now. Ergonomics is the gain.

## Sprints

### Sprint 1: C++23 everywhere (done)

Delivers: every new project is C++23 and `std::println` works as it comes.
Repos: squared, squared-pg. Done when: `tools/test_templates.lua` builds a
`std::println` program in each terminal template with no settings, and it
reports C++23.

- [x] `sq/build/app.lua`: `std` defaults to `c++23` (A1). squared #243
- [x] terminal templates: libc++ always (A2). squared #243
- [x] `.clang-format` `Standard: Latest`; docs say C++23 (A3, A4). squared #243
- [x] template.template's cartridge builds C++23 with libc++ (A5). squared-pg #28

### Sprint 2: say only what is true

Delivers: every comment, manifest and doc matches what the template does.
No generated code changes. Repos: squared, squared-pg.

- [x] B1 to B6 in squared's templates. squared #244
- [x] B7, B8 in squared-pg's docs: the term.edu pages and the authoring guide (`programmer/resources/templates.md`) describe the sqmake templates.

### Sprint 3: one way to build

Delivers: the five terminal templates build through one shared file; the
cartridge templates through the same. Waits on: the numbers in "squared's layout"
for the style files. Repos: squared, squared-pg. Done when: `tools/test_templates.lua`
checks the shared build file is identical everywhere, and every template
builds as before (same flags, same outputs).

- [ ] `sq/build/terminal.lua`, shared; each template's `template.lua` says
      only what is its own (C1, C2).
- [x] One `.clang-format` (squared's layout, above) in every template, the
      starter code laid out by it; the test checks they are one file.
      squared #246 (C3)
- [ ] One `.clang-tidy` and `.gitignore` base (C3, C4).
- [ ] Manifests: one platform list, layer names (C5, C6).
- [ ] template.template's cartridge on the shared files, tests in `test/` (C7).

### Sprint 3b: squared's code in squared's layout

Delivers: squared's own code laid out as its templates are. Waits on: the
numbers in "squared's layout"; the other threads' open pull requests, which
would all conflict. One reformatting commit per repository, listed in a
`.git-blame-ignore-revs`.

### Sprint 4: generated code follows squared's rules

Delivers: the code a new project starts with is the code squared asks for.
Questions 2 to 5 answered. Repos: squared, squared-pg.

- [x] template.term.edu.cpp's hello and kit.edu_cpp's lessons: `import std;`
      and `std::println` (D5). squared #246
- [x] template.terminal.cpp: the module `app`, a table of commands run by
      kit.cli, with a test; no headers, no owning raw pointer (D3, D4).
      squared #246
- [x] kit.terminal becomes kit.cli: module `cli`, namespace `sq::cli`
      (Sprint 4a) (D1, D2). squared #246; squared-pg #30 pins it.
- [x] kit.termux: the module `termux`, its test beside it (squared's
      `kits/kit.termux/test`, run by `tools/test_templates.lua` and by
      squared-pg's smoke test) (D4). squared #248
- [x] kit.opengl: no module of its own after all. It became thin (the
      graphics facade audit's F8, Jesse's pick on 2026-12-22): it chooses
      squared's gles backend, and `sq.gles` is its way down. squared #252
      (kit.opengl 1.0.0).
- [ ] template.terminal.cpp: no owning raw pointer; modules (D3, D4).
- [ ] template.tui_tool.cpp: an error code, not a string (D6). Its
      `third_party/sqedit/peg.cppm` is a copy of `sqedit.peg`, which sqedit
      itself dropped on 2026-12-15 for squared's `sq.text` (sqedit 04656e5,
      squared #198): the template moves to `uses = {"sq.text"}` and
      `import sq.text;`, and the copy goes (D7).
- [ ] template.kit / template.package: modules keep their own name, as
      today; the manifests and READMEs say the rule (C8, question 4).

### Sprint 4a: `sq::cli`, command lines parsed with patterns

Delivers: a program reads a typed command, or its own arguments, the same
way in every squared tool: words, quotes, options and a command table, with
an error that says where, and help made from the table. Jesse's words
(question 3) are the vision: rename, clean up, and parse commands with
sqedit's patterns.

**What exists.** kit.terminal (`terminal.hpp`, 397 lines): print and read
helpers on `std::cout`, `ask` and `confirm`, `parse_number` (no throw), a
`<regex>` facade that catches `std::regex_error`, and a `FileHandle` on
`<fstream>`. template.terminal.cpp's `App` splits its own command lines by
hand. sqedit's pattern engine now lives in squared-core as `sq.text`
(`Pattern::compile`, `match`, `find`, named captures; errors as
`Result`, no exceptions; one allocation per search).

**Research.**
- CLI11 (C++): options bound to variables, nested subcommands, header-only;
  parse errors are exceptions, caught by its `CLI11_PARSE` macro
  ([comparison with Boost.PO](https://iscinumpy.gitlab.io/post/comparing-cli11-and-boostpo/)).
  Take: a command table with help made from it. Avoid: exceptions; a large
  header in every file.
- clap (Rust): a builder and a derive form; its FAQ gives "faster compile
  times" as a reason to choose the builder
  ([FAQ](https://docs.rs/clap/latest/aarch64-apple-darwin/src/clap/_faq.rs.html)).
  Take: one table, plain data, no code generation.
- Other C++ parsers, compared:
  [hackingcpp's list](https://hackingcpp.com/cpp/libs/cmdline_args_parsing.html).
  None reads a line a person types at a prompt; squared's tools need both.

**End goal.**
- Must: split a line into words with `"quotes"`, `'quotes'` and `\`
  escapes, by an `sq.text` grammar, as views into the line (no copies);
  a command table (name, words it takes, one line of help) that finds the
  command, checks its words and runs it through a function pointer and a
  `void*`, as squared's callbacks are; `--long`, `-s`, `--name=value` and
  `--` for a program's own arguments; errors as `sq.errors`
  (`Error<Code>`: which code, at which column); `help` made from the table.
- Should: print, read a line, `ask`, `confirm` and `parse_number`, on
  `std::print` and `std::from_chars` (kit.terminal's, kept).
- Could: completion of command names from the table (for sqIDE and sqterm).
- Goes: the `<regex>` facade (patterns replace it) and `FileHandle`
  (squared's `sq.files` is the one way to read and write files).

**Where it lives** (Jesse, question 5): kit.terminal is renamed **kit.cli**.
Its module is `cli` (a kit's own name, question 4), its namespace
`sq::cli` (question 3), in `sq_kit/cli/cli.cppm`. It is built on squared's
`sq.text`, so a workspace with kit.cli builds on the installed squared: the
kit's build file names `sq.text` in a new `uses` field, which the template's
build adds to `app.uses` (Sprint 3's shared build reads it).

**ANSI colour and clear codes** (Jesse, question 5), for programs that print
line by line: the 8 and bright 8 colours, 256 colours and 24-bit colour for
text and background; bold, dim, italic, underline, reverse; reset; clear the
screen, clear the line, cursor home. As `constexpr` text, so `std::print`
writes them with no allocation, and a `colour_enabled()` that is false when
output is not a terminal or `NO_COLOR` is set and not empty, as
[no-color.org](https://no-color.org/) asks. sq.tui keeps its own codes for
the full screen, which it draws cell by cell; kit.cli's are for a line.

Tasks: rename kit.terminal to kit.cli (template.terminal.cpp requires it,
template.term.edu.cpp offers it); the colour and clear codes; the grammar and its tests (every quote
and escape, every error column); the table and help; options; the console
helpers moved over; template.terminal.cpp's `App` on it, as modules (D3, D4);
a benchmark of a 200-command table looked up 1 million times, with the
number in the pull request.

### Sprint 5: lint and format in every template

Delivers: `sqmake lint` and `sqmake format` in every project, from the one
`.clang-format`. Waits on: Sprint 3.

### Sprint 6: tests and delivery

Delivers: CI builds what every template makes; the fixes reach sqterm.

- [ ] `tools/test_templates.lua`: the cartridge templates' outputs build (E1).
- [ ] squared-pg smoke test: every template through sqpg (E2).
- [ ] squared-pg pins the new squared; sqterm's recipe follows the release
      (E3). The release tag is Jesse's.

## squared's layout

Jesse's words (above) fix two rules; the rest is chosen for reading on a
phone held upright. Proposed, for Jesse to confirm:

| Rule | Proposed | Why |
|---|---|---|
| Braces | Allman: every `{` on its own line | Jesse |
| Return type | on its own line above the name, in declarations and definitions | Jesse |
| Line width | 60 columns | a phone held upright shows about 45 to 60 monospace columns at a readable size, less sqIDE's line numbers; 100 (squared today) wraps nearly every long line |
| Indent | 4 spaces, no tabs | squared's today; 2 would save width but every existing file changes |
| Arguments that do not fit | one per line, each indented once | reads top to bottom with no sideways scroll |
| Binary operators in a broken line | at the start of the next line | the operator is the first thing seen on a narrow line |
| Pointers and references | `char *p`, `T &x` | squared's today |
| Short functions | none on one line, except empty ones | Allman puts the brace on its own line anyway |

One `.clang-format` carries it, in squared (`.clang-format` at the root of the
framework) and a copy in every template. Bringing squared's own code into
line is its own sprint (3b), done in one reformatting commit per repository so
`git blame` can skip it.

## Questions that change the design

1. **One layout for every template's code.** Answered, Jesse 2026-12-21:
   "Squareds own. Allman with the return type on the line above the
   identifier. And whatever format makes the most sense on a phone in
   portrait view." So squared's layout is redefined, and every template takes
   it; see "squared's layout" below. The numbers there are proposed, for
   Jesse to confirm.
2. **Starter code in modules and `import std;`.** Answered, Jesse
   2026-12-21: "All of it". template.term.edu.cpp's hello, kit.edu_cpp's
   lessons, template.terminal.cpp's `App` and the kits' headers all become
   modules with `import std;` and `std::println` (Sprint 4).
3. **kit.terminal.** Answered, Jesse 2026-12-21: "rename and clean up and
   add sqedit helpers for parsing cli commands." Namespace `sq::cli`, a
   module, the `<regex>` helpers dropped, and command-line parsing on
   sqedit's patterns in their place. Planned in Sprint 4a below.
4. **Kit and package names.** Answered, Jesse 2026-12-21: "Their own name".
   A package's module is its own name (`sqgame`); `sq.` is kept for what
   squared ships, which `uses` in build.lua reads as squared's modules.
5. **Where `sq::cli` lives.** Answered, Jesse 2026-12-21: "rename
   kit.terminalnas kit cli. make sure it has ansi color and clear codes in
   the module." It stays a kit, renamed kit.cli, with ANSI colour and clear
   codes in its module. See Sprint 4a.
