# Plan: templates that agree with each other and with squared

Status: Sprint 1 confirmed and done; Sprints 2 to 6 wait as each says.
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
cartridge templates through the same. Waits on: question 1 for the style
files. Repos: squared, squared-pg. Done when: `tools/test_templates.lua`
checks the shared build file is identical everywhere, and every template
builds as before (same flags, same outputs).

- [ ] `sq/build/terminal.lua`, shared; each template's `template.lua` says
      only what is its own (C1, C2).
- [ ] One `.clang-format`, `.clang-tidy`, `.gitignore` (C3, C4).
- [ ] Manifests: one platform list, layer names (C5, C6).
- [ ] template.template's cartridge on the shared files, tests in `test/` (C7).

### Sprint 4: generated code follows squared's rules

Delivers: the code a new project starts with is the code squared asks for.
Waits on: questions 2 to 4. Repos: squared, squared-pg.

- [ ] kit.terminal: its own namespace, a module, no regex facade (D1, D2).
- [ ] template.terminal.cpp: no owning raw pointer; modules (D3, D4).
- [ ] template.term.edu.cpp and kit.edu_cpp: `import std;` and `std::println` (D5).
- [ ] template.tui_tool.cpp: an error code, not a string (D6); sqedit out of
      `third_party/` (D7).
- [ ] template.kit / template.package naming (C8).

### Sprint 5: lint and format in every template

Delivers: `sqmake lint` and `sqmake format` in every project, from the one
`.clang-format`. Waits on: Sprint 3.

### Sprint 6: tests and delivery

Delivers: CI builds what every template makes; the fixes reach sqterm.

- [ ] `tools/test_templates.lua`: the cartridge templates' outputs build (E1).
- [ ] squared-pg smoke test: every template through sqpg (E2).
- [ ] squared-pg pins the new squared; sqterm's recipe follows the release
      (E3). The release tag is Jesse's.

## Questions that change the design

1. **One layout for every template's code**: Allman braces with the return
   type on its own line (template.tui_tool.cpp's, and your snippet style),
   squared's own CDDA layout, or keep each template's?
2. **Starter code in modules and `import std;`**: template.term.edu.cpp's
   hello and kit.edu_cpp's lessons to `import std;` and `std::println`;
   template.terminal.cpp's `App` and the kits' headers to modules?
3. **kit.terminal**: its namespace `sq::term` is squared-core's `sq.term`.
   Rename it (to `sq::cli`: `sq::console` is squared-core's Console too), and drop its `<regex>` helpers, which throw
   inside and which template.tui_tool.cpp forbids?
4. **Kit and package names**: a package's module `sq.<name>` like
   `sq.tui`, or its own bare name as today (sqgame's is `sqgame`)?
