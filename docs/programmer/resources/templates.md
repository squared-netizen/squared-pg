# Authoring a template

A template defines **what kind of project is being created**: the directory
structure, the working directory, the build foundation, and the ownership class
of every path it produces.

Start from [manifests](manifests.md) for the shared envelope.

The quickest start is `sqpg new mine -t template.template`: a workspace whose
`sqmake` packs a template cartridge and whose `sqmake install` puts it where
sqpg and sqIDE's New screen find it.

## Layout

```text
templates/template.mine/
├── SQ-INF/manifest.json
└── tree/
    ├── build.lua              the user's: app = {name = ...}, then include(...)
    ├── sq/build/app.lua       generated: the settings every template reads
    ├── sq/build/template.lua  generated: this template's build
    ├── sq_app/src/main.cpp
    ├── sq_app/modules/        the app's C++ modules
    ├── test/                  one program per test/*.cpp
    ├── AGENTS.md, README.md, .clang-format, .gitignore
    └── docs/app.md
```

squared's own templates are in squared's `templates/`; their audit and plan
are [../../research/template-audit.md](../../research/template-audit.md) and
[../../plans/templates.md](../../plans/templates.md).

## The manifest

`format` `squared-cartridge`, `format_version` 3, `kind` `template`; what sqpg
reads is under `consumers.squared_pg`:

```json
"consumers": {
  "squared_pg": {
    "project_types": ["application"],
    "platforms": ["termux", "linux"],
    "working_directory": "sq_app",
    "processor": "substitute",
    "layers": {
      "application": ["sq_app"],
      "framework": [],
      "platform": [],
      "build": ["build.lua", "sq/build"],
      "resource": []
    },
    "integration_areas": ["build.lua.fragments"],
    "integration_arity": {"build.lua.fragments": "multi"},
    "parameters": [
      {"name": "project_name", "type": "identifier", "required": true},
      {"name": "description", "type": "string", "required": false,
       "default": "A terminal application."}
    ],
    "requires": {
      "framework": ">=1.0.0 <2.0.0",
      "packages": [],
      "kits": {"required": [], "optional": []},
      "engine": ">=0.1.0 <0.2.0",
      "capabilities": ["capability.template.substitute@^1.0", "capability.project.plan@^1.0"]
    },
    "ownership": {
      "generated": ["sq/build/template.lua", "sq/build/app.lua"],
      "user": [],
      "shared": [],
      "default": "user"
    }
  },
  "square": {"roles": {"app": "sq_app", "build": "build", "assets": "sq_app/assets",
                        "tests": "test", "docs": "docs"}}
}
```

## Working directory

Exactly one, and it is the promise your template makes: the user never needs to
edit anything outside it, and nothing generator-owned is written inside it. The
engine enforces the second half — a `generated` path inside it fails with
`template.ownership.invalid`.

Reference convention: `sq_app`.

## Integration areas

Named anchors kits may contribute to. A kit writing an area you do not declare
is refused before anything is written.

`integration_arity` says whether an area admits one contributor or many.
Unlisted areas default to `single`, so two kits writing the same one is a
conflict — conservative on purpose.

## Parameters

Types: `string`, `identifier`, `java_package`, `path`, `bool`, `integer`,
`enum`.

A parameter may declare `default` (a literal) or `default_from` (another
parameter's name). Defaults are pure derivations — they never read the
environment.

The engine validates against your contract and **never prompts**. Missing or
invalid parameters produce one error naming every offender.

## Splitting build files

This is the pattern to copy:

```text
build.lua               user       app = {name = "hello"}; include("sq/build/template.lua")
sq/build/template.lua   generated  this template's build: flags, sources, verbs
sq/build/app.lua        generated  the settings every template reads, the same file in each
```

The generator gets files it may rewrite freely; the user gets one it never
touches. That is the answer to "this file needs to be both user-edited and
generator-maintained", and it is much safer than marker-comment regions.
Copy `sq/build/app.lua` from a squared template unchanged: squared's
`tools/test_templates.lua` checks every template carries the same one.

## Language

Every template builds C++23 with libc++ and `import std;`, as squared does:
`app.lua` defaults `std` to `c++23`, and the template passes
`-stdlib=libc++` itself. Never leave the standard to the compiler: clang's
own default is `gnu++17`.

## Checklist

- [ ] `id` begins with `template.` and has two to eight segments
- [ ] `working_directory` is declared and no `generated` path falls inside it
- [ ] every path has an intended ownership class (`default` covers the rest)
- [ ] the build is C++23 with libc++, and `sq/build/app.lua` is squared's copy
- [ ] `{{ }}` references only declared or built-in parameters
- [ ] `requires.kits.required` lists the kits the tree assumes
- [ ] `sqpg plan` shows what you expect
- [ ] the generated project builds and runs
- [ ] the generated project references nothing in the generator tree
