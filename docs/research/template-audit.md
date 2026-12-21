# Template audit (2026-12-21)

Every template, kit and package that `sqpg new` makes workspaces from,
checked against each other and against the squared system's rules. Feeds
the plan in [../plans/templates.md](../plans/templates.md).

Read at: squared `08f9d4b` (its `templates/`, `kits/`, `packages/`),
squared-pg `bbea82e` (`resources/generator/templates/`). squared-pg ships
squared's resources at the commit it pins in `SQUARED_VERSION` (`09bcaa4`,
2026-12-09), so what sqpg makes on the phone today is older than both.

## What was audited

| Kind | Id | Lives in | Makes |
|---|---|---|---|
| template | template.terminal.cpp | squared `templates/` | a terminal program with an `App` class (headers), kit.terminal required |
| template | template.term.edu.cpp | squared `templates/` | a learner's one-file program |
| template | template.sq_tui.cpp | squared `templates/` | a full-screen sq.tui program with a module and a test |
| template | template.sq_tui.cpp.edu | squared `templates/` | a learner's first sq.tui screen |
| template | template.tui_tool.cpp | squared `templates/` | a tool: core apart from its sq.tui frontend, sqedit's PEG, lint and format verbs |
| template | template.android.cpp | squared `templates/` | an APK on squared, NativeActivity, no Gradle |
| template | template.kit | squared-pg `resources/generator/templates/` | a workspace whose output is a kit cartridge |
| template | template.package | squared-pg | a workspace whose output is a package cartridge (sqgame was made from it) |
| template | template.template | squared-pg | a workspace whose output is a template cartridge |
| kit | kit.terminal, kit.termux, kit.opengl, kit.lua, kit.edu_cpp | squared `kits/` | what a template adds on request |
| package | package.squared-core, package.squared-tui | squared `packages/` | the framework, and sq.tui |

sqIDE and sqterm hold no templates of their own: their New screen and
`pkg install squared-pg` use these. sqIDE's and sqterm's own
`sq/build/template.lua` are template.android.cpp's and template.terminal.cpp's,
vendored when they were made.

## The rules they were checked against

- squared's developer guidelines, `squared/docs/guidelines/developer.md`
  (draft, 2026-12-17): C++23 with named modules and libc++ (4); clang for
  everything (4); errors through `sq.errors` (`Error<Code>`, `Result<T>`),
  no new `throw` (4); no third-party code beyond what is vendored (5);
  one way to do each thing, names that mean one thing (3).
- squared's error design, `packages/package.squared-core/tree/squared/docs/developer/errors.md`.
- Jesse's rules: priorities RAM, speed, ergonomics, extensibility
  (2026-12-11); "A complicated piece of code is less complicated if it always
  used in a similar manner; no surprises." (2026-12-14); "i use clang for
  everything" (2026-12-14); clang, neovim and Lua stay (2026-12-20).
- The templates' own promises: their manifests, AGENTS.md, README.md and
  `sq/build/` comments, and `tools/test_templates.lua` ("the templates'
  builds read build.lua the same way").

## Research: how other generators handle this

- **Rust's `cargo new`** writes the newest edition into the new project's
  `Cargo.toml` (`edition = "2024"`), "configured to use the latest edition
  by default"; `--edition` picks an older one
  ([edition guide](https://doc.rust-lang.org/edition-guide/editions/creating-a-new-project.html)).
- **.NET's `dotnet new`** templates default `--framework` to the SDK's own
  version (`net9.0` on SDK 9.0) and take `--langVersion` to set an older
  language in the project file
  ([SDK templates](https://learn.microsoft.com/dotnet/core/tools/dotnet-new-sdk-templates)).
- **Copier** records the answers a project was made with
  (`.copier-answers.yml`), and `copier update` regenerates from the newer
  template and reapplies the project's own changes as a diff, with conflicts
  marked inline ([updating](https://copier.readthedocs.io/en/latest/updating/)).
- **clang's own default** has been `gnu++17` since clang 16
  ([LLVM discussion](https://discourse.llvm.org/t/c-objc-switch-to-gnu-17-as-the-default-standard/64360)),
  so a build that passes no `-std` cannot use `import std;`.

What squared takes: new projects get the newest standard squared supports,
and the choice is spelled out by the template, never left to the compiler.
squared-pg already does what Copier does for files it owns (the manifest's
`ownership.generated` list, `square verify`), which is why the shared build
files can be fixed for every workspace at once.

## Findings

Each: where, what the rule says, and the fix. **Fixed** marks what this
audit's pull requests change; the rest waits on the plan.

### A. Language standard (fixed in Sprint 1)

| # | Where | Finding | Rule | Fix |
|---|---|---|---|---|
| A1 | `templates/*/tree/sq/build/app.lua:138` | `std` defaults to `c++20` unless squared's modules are used, so `import std;` with `std::println` fails in template.terminal.cpp and template.term.edu.cpp projects | C++23 (guidelines 4); Jesse's yes 2026-12-21 | default `c++23` for every template. **Fixed**, squared #243 |
| A2 | template.terminal.cpp, template.term.edu.cpp `sq/build/template.lua:22,27-38` | pass `std = "c++20"`; libc++ only with squared | libc++ (guidelines 4); `import std;` needs it | no template standard; `-stdlib=libc++` always. **Fixed**, squared #243 |
| A3 | `.clang-format` in four templates | `Standard: c++20` | C++23 | `Standard: Latest`, as template.tui_tool.cpp has. **Fixed**, squared #243 |
| A4 | manifests, AGENTS.md (terminal, android), android `docs/app.md:30` | say C++20 | match the build | say C++23. **Fixed**, squared #243 |
| A5 | template.template's cartridge `tree/build.lua` | passes no `-std` and no `-stdlib`, so its `import std;` builds as clang's default `gnu++17` and fails | C++23, libc++ | `-std=c++23 -stdlib=libc++`. **Fixed**, squared-pg #28 |
| A6 | squared-pg `SQUARED_VERSION` (`09bcaa4`) | sqpg on the phone ships 12-day-old templates | fixes reach the phone | pin the merged squared, then a release (Sprint 6) |

### B. Templates that say something untrue (Sprint 2, fixed: squared #244, squared-pg docs)

| # | Where | Finding | Fix |
|---|---|---|---|
| B1 | template.terminal.cpp `build.lua:3` | "(the same program make's Makefile builds)": there is no Makefile | drop the clause |
| B2 | AGENTS.md of template.terminal.cpp:13, template.sq_tui.cpp:13, template.tui_tool.cpp:15 | "every .cpp(m) under `sq_app/src/` is compiled": `sq_app/modules/` is compiled too | name both folders |
| B3 | template.tui_tool.cpp manifest `description` | core is in `sq_app/src/core`; it is in `sq_app/modules/core` | correct the path |
| B4 | template.terminal.cpp manifest `layers.platform` | names `sq_app/src/platform`, which no template makes | `[]`, as the other terminal templates |
| B5 | template.term.edu.cpp AGENTS.md | "`-Wall -Wextra`"; the build adds `-Wpedantic` | say all three |
| B6 | template.android.cpp `.gitignore:3`, `sq_android/entry.cpp:968,1412,1449,1455`, `tools/device.sh:3,264` | speak of `common.mk` and `make console`; the build is sqmake's (`sqmake console`) | say sqmake |
| B7 | squared-pg `docs/programmer/templates/template.term.edu.cpp.md`, `docs/developer/templates/template.term.edu.cpp.md` | describe version 0.1.0: a Makefile, `-std=c++20`, `CXX` default `c++` | rewrite for the sqmake template, or point at the template's own README. **Fixed** |
| B8 | squared-pg `docs/programmer/` | only template.term.edu.cpp has a page; five templates have none | the authoring guide shows the sqmake layout and points at the audit; the table of all templates is in the audit. **Fixed** |

### C. The same thing done several ways (Sprint 3)

| # | Where | Finding | Rule | Fix |
|---|---|---|---|---|
| C1 | `sq/build/template.lua` of the five terminal templates | about 100 lines copied five times, drifting: terminal/term.edu add `-Isq_app/src` and link kit modules into the app library; sq_tui/tui_tool require package.squared-tui and always link `sq.term`; only tui_tool has `lint` and `format`, `-Wconversion -Wshadow` and a `<regex>` check. `tools/test_templates.lua` checks only that `app.lua` is shared | one way to do each thing; no surprises (guidelines 3) | one shared `sq/build/terminal.lua` (as `app.lua` is shared), each template's `template.lua` a few lines of what is its own; the test checks the shared file is identical |
| C2 | `template.lua` of sq_tui, sq_tui.edu, tui_tool (`:58`, `:59`, `:66`) | the loop variable `s` hides the settings `s` | no surprises | rename, done with C1 |
| C3 | `.clang-format`: Google-based (4 templates), Allman with the return type on its own line (tui_tool), none (term.edu), CDDA (squared, squared-tui); `.clang-tidy` only in tui_tool | three layouts for one system | no surprises; Jesse's snippet style (2026-12-20): "allman style, return type on newlines" | one `.clang-format` and `.clang-tidy` for every template: squared's layout, Jesse 2026-12-21 (Allman, return type above the name, fit for a phone upright) |
| C4 | `.gitignore`: three versions (terminal's, term.edu's three lines, android's with make-era lines) | differ for no reason | no surprises | one base, android adds its own lines |
| C5 | manifests `platforms`: terminal and term.edu list `termux, linux, macos, desktop`; sq_tui ones `termux, linux`; template.template's cartridge `linux, android` for a terminal program | inconsistent, and android is wrong | match what each builds on | one list for the terminal templates; template.template's cartridge `termux, linux` |
| C6 | `layers.framework`: `sq_kit` (terminal), `sq_pkg` (sq_tui), `[]` (term.edu) | the same layer named three ways | one name per thing | list both folders where both can appear |
| C7 | template.template's cartridge | its own build (not `sq/build/app.lua`), tests in `sq_app/test/` where every other template uses `test/` | one way | build on the shared files; tests in `test/` |
| C8 | template.kit and template.package cartridges | module and namespace named bare `{{project_name}}`; squared's are `sq.<name>` / `sq::<name>` (squared-tui: `sq.tui`) | names say what a thing is | `sq.{{project_name}}` for packages; kits keep their own name but under one rule, written down: **question 4** |

### D. Generated code that breaks squared's rules (Sprint 4)

| # | Where | Finding | Rule | Fix |
|---|---|---|---|---|
| D1 | kit.terminal `terminal.hpp:43` | `namespace sq::term`, the namespace squared-core's `sq.term` module already uses (`term/*.cppm`) | names mean one thing (guidelines 3) | rename (`sq::cli`; `sq::console` is squared-core's Console) and make it a module: **question 3** |
| D2 | kit.terminal `terminal.hpp:35,147-160` | a facade over `<regex>` with `try`/`catch`; template.tui_tool.cpp refuses `<regex>` in the same system | no exceptions (guidelines 4); one way | drop the facade, or move it to sqedit's PEG: **question 3** |
| D3 | template.terminal.cpp `sq_app/src/app.cpp:34,36` | `new State{}` / `delete state_` (an owning raw pointer) | no manual new/delete; RAII | `std::unique_ptr`, or no pimpl |
| D4 | template.terminal.cpp `app.hpp`, kit.terminal, kit.termux, kit.opengl | headers, where every newer template and squared use named modules | C++23 with named modules (guidelines 4) | modules: **question 2** |
| D5 | template.term.edu.cpp `main.cpp`, kit.edu_cpp lessons 01-04 | `#include <iostream>` and `std::cout` | C++23 with `import std;` | `import std;` and `std::println`: **question 2** |
| D6 | template.tui_tool.cpp `command.cppm:44,126` | `std::expected<Parser, std::string>`: a string built on every error path | errors through `sq.errors` (`Error<Code>`, 12 bytes, no heap) | an error code with `describe`, as `Problem` already is beside it |
| D7 | template.tui_tool.cpp `third_party/sqedit/` | sqedit is squared's own, but sits in `third_party/` | names say what a thing is | `sq_pkg/sqedit/`, and later a package |

### E. Tests and delivery (Sprint 6)

| # | Where | Finding | Fix |
|---|---|---|---|
| E1 | `tools/test_templates.lua` | template.android.cpp's build is only loaded, never run; template.kit, .package and .template's outputs are never built | build what can be built on CI: the three cartridge templates' outputs; android's library without packaging |
| E2 | squared-pg `tools/smoke.sh` | makes one project; no check that every template's output builds | every template, through sqpg itself |
| E3 | release | fixes reach the phone only with a squared-pg release and sqterm's `packages/squared-pg/recipe.sh` | pin bump in a PR; the release tag stays Jesse's |

## What is consistent already

- One `sq/build/app.lua`, the same in every template, with the same settings
  and messages; enforced by `tools/test_templates.lua`.
- The same layout: code in `sq_app/`, the build in `build.lua` and
  `sq/build/`, tests in `test/`, assets in `sq_app/assets/`.
- The same manifest format (`squared-cartridge` 3), MIT licence, ownership
  lists naming the generated build files.
- No third-party code beyond what is allowed: kit.lua vendors Lua 5.4,
  which stays (2026-12-20).
