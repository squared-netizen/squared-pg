# squared-pg

An offline-first project generator for applications built on the Squared
framework. A native C++23 engine provides generation capability; a Lua 5.4
control layer sequences it into workflows. The output is a self-contained
developer workspace you own outright.

sqterm on Android is a first-class target. A phone with a compiler and sqmake
is enough to build what it produces, and squared-pg itself.

## Quick start

In sqterm, from its package repository:

```sh
pkg install squared-pg sqmake squared
sqpg list
sqpg new hello -t template.android.cpp -p package_name=dev.me.hello
cd hello && sqmake run
```

sqpg creates a workspace; square answers questions about it and changes it;
sqmake builds it. sqpg keeps no environment of its own: a workspace is made
wherever you run `sqpg new` (or `-o PATH`), and nothing is installed beside it.

## Build

For working on squared-pg itself: `lua tools/bootstrap.lua` clones sqcart and
squared at the commits it pins (`SQCART_VERSION`, `SQUARED_VERSION`), then

```sh
sqmake          # engine, CLI and tests (build.lua)
sqmake test     # run the tests
sqmake smoke    # generate a project, build it, run it
```

No network, after bootstrap. clang and libc++ (19 or later; 23 is what sqterm
and CI use) and sqmake are the only requirements; see
[BUILDING.md](BUILDING.md) for per-platform notes and troubleshooting.

## Use

```sh
./build/sqpg list
./build/sqpg new hello --template template.terminal.cpp --kit kit.cli
cd hello && sqmake run
```

Add a Lua script workspace alongside the C++ one:

```sh
./build/sqpg new hello --template template.terminal.cpp --kit kit.cli --kit kit.lua
```

Or build an Android app, on the phone, with no Gradle anywhere:

```sh
./build/sqpg new myapp --template template.android.cpp --kit kit.opengl \
    --platform android --param package_name=com.example.myapp
cd myapp && sqmake run
```

It builds with sqmake against the installed squared (in sqterm, `pkg install
sqmake squared`). To carry a copy of squared in the workspace instead, to
change it, add `--package package.squared-core`. A workspace has no make
files: `build.lua` and `sq/build/` are its whole build.

Or a program that takes the terminal's whole screen, on squared-tui, or the
same as a learner's first screen. A template's required packages are added
for you, and sqpg says so (`sqpg: adding package.squared-tui, ...`):

```sh
./build/sqpg new walker --template template.sq_tui.cpp
./build/sqpg new learner --template template.sq_tui.cpp.edu
./build/sqpg new modal --template template.tui_tool.cpp   # Allman, Core Guidelines, sqedit.peg
cd walker && sqmake run      # the arrows or h j k l move the @, q quits
```

See what would happen without doing it:

```sh
./build/sqpg plan hello --template template.terminal.cpp --kit kit.cli
```

## The idea

The engine is a programmable pipeline: fixed, well-tested capability with
programmable sequencing on top. It knows what a template, kit, package and asset
*are*, and how to resolve, validate and materialize them. It does not decide
which one you want.

Lua decides. It parses arguments, loads configuration, chooses the template and
kits, calls engine operations in whatever order it likes, and interprets the
results. The CLI is one consumer of that stack, not the defining interface — and
the workflows stay editable after release, without a rebuild.

```text
User / tool input  →  Lua workflow  →  engine control surface  →  workspace
```

## Layout

```text
engine/        the C++23 engine — include/ is public, src/ is not
engine/lua/    the Lua binding layer
lua/           workflows and shared Lua modules
app/           sqpg, the reference CLI host
resources/     templates, kits, packages, assets — inert data
sqcart/        the Squared Cartridge reference implementation (nested project)
third-party/   vendored dependencies
tools/         maintenance and smoke tests
docs/          specification and the two documentation trees
```

## Documentation

- [`docs/programmer/`](docs/programmer/README.md) — using the engine, writing
  workflows, authoring templates and kits
- [`docs/developer/`](docs/developer/README.md) — how it works inside, the
  patterns used, and what it deliberately does not do
- [`docs/spec/`](docs/spec/Specification%20Index.md) — the functional
  specification (an Obsidian vault)

## What ships today

**Engine.** Lifecycle state machine, ten core services, an enumerable operation
registry, a manifest-identity resource index built on `sqcart`, plan production,
and transactional new-workspace generation with provenance recording.

**Resources.** Two templates: `template.terminal.cpp` (a C++20 terminal
application that builds with sqmake and a compiler, in sqterm or on Linux)
and `template.android.cpp` (a plain NDK workspace — NativeActivity, no Java,
no Gradle, producing a signed APK on a phone).

Five kits: `kit.cli` (a command line's words, commands, options, ANSI
colour and clear codes, on squared's `sq.text`), `kit.lua` (an embedded Lua 5.4 interpreter and an
`sq_lua/` script workspace), `kit.opengl` (draws with OpenGL ES 3.0: squared's gles backend, `sq.gles` for raw GL),
`kit.termux` (Termux:API — battery, clipboard, notifications, dialogs,
speech, location, sensors), and `kit.vulkan` (squared's Vulkan 1.3 backend;
early: it clears and presents, sprites come next).

**Not yet.** Regeneration into an existing workspace, package and asset
materialization, template composition, and enforcement of the sandboxed workflow
trust tier. Each is refused with a structured error rather than approximated;
see [limitations](docs/developer/engine/limitations.md).

## Guarantees the generated project gets

- It does not depend on squared-pg. The generator is not on its build path.
- You never edit outside the working directory (`sq_app/`) to develop it.
- Nothing generator-owned is written inside that directory.
- Every generated path is recorded with the hash it had when written, so a
  future update can tell your edits from its own output without guessing.
- Its record is `SQ-INF/` (a cartridge's manifest, and `files.json`, the
  provenance table), which square reads: `square info`, `square verify`.
  Delete it and you still have a working project; you lose only the ability
  to update it in place.
