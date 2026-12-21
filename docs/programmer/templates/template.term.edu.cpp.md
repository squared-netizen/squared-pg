# template.term.edu.cpp

Developer-facing counterpart: [../../developer/templates/template.term.edu.cpp.md](../../developer/templates/template.term.edu.cpp.md)

A minimal terminal workspace for learning to program: one program, a short
`build.lua`, and the C++ standard library. It lives in squared's
`templates/template.term.edu.cpp/`; its own `README.md` is what a learner reads.

Use `template.terminal.cpp` instead for a program run by a table of commands, with kit.cli, and
`template.sq_tui.cpp.edu` for a first screen drawn with squared-tui.

## Make one

```sh
sqpg new hello -t template.term.edu.cpp                    # just the program
sqpg new hello -t template.term.edu.cpp -k kit.edu_cpp     # plus lessons in lessons/cpp/
sqpg new hello -t template.term.edu.cpp -k kit.cli         # plus words, commands and colour
cd hello && sqmake run
```

## What it makes

```text
build.lua              yours: app = {name = "hello"}, then include("sq/build/template.lua")
sq/build/template.lua  generated: the build
sq/build/app.lua       generated: the settings every template reads
sq_app/src/main.cpp    the program
sq_app/assets/         files the program reads
docs/app.md            notes on the program
AGENTS.md              how an AI assistant should help a learner here
```

## Build

`sqmake` builds `build/hello`, `sqmake run` runs it, `sqmake test` builds and
runs each `test/*.cpp`. The program is C++23 with libc++ and `import std;`,
built with `-Wall -Wextra -Wpedantic`. `app.optimize = false` builds `-O0 -g`
for a debugger. `app.uses = {"sq.data"}` adds one of squared's modules
(`pkg install squared`); every setting is listed in `sq/build/app.lua`.

The compiler is `$CXX`, else clang++ (clang and libc++ 19 or later).
