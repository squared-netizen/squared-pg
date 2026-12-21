# Plan: squared-pg's tools in Lua

Status (2026-12-21): done; every tool in tools/ is Lua.

## Vision

Jesse, 2026-12-21, on `tools/release.fish`:

> whats this .fish file? i use zsh now.

> or lua

and, asked whether the tool scripts should become Lua steps in squared-pg's
`build.lua`:

> Move them to Lua

Drafted from that, **for Jesse to confirm**: every script in `tools/` is Lua,
run by the same `lua` sqterm ships, so it runs the same on the phone, on CI
and on a desktop, whatever the shell. The everyday ones are steps of
`build.lua` (`sqmake check`, `sqmake tag`), so no one needs to know a script
path. One copy of each, tested by CI: no fish, no Python, no bash beside it.

## Research

**What the rest of the squared system already does.**

- sqterm ships Lua 5.4 in its APK, its recipe says, "for scripts: what
  sqterm's own scripts become in place of zsh and bash ones"
  (`packages/lua/recipe.sh`). `lua` is on every phone that has sqpg.
- squared's tools are Lua already (`tools/test_templates.lua`,
  `tools/cartridges_to_3.lua`), run by `lua5.4` on CI and `lua` on the phone.
  They run commands with `io.popen`/`os.execute` and read their output.
  squared-pg does the same, so moving between repos holds no surprises.
- sqmake's `build.lua` is Lua, but sandboxed (sqmake `src/lua.cppm`): no
  `io`, no `os` beyond `os.getenv`, and `exec()` only inside a verb's
  `call`, with no output read back. It also passes no arguments to a step
  (extra words are goals). So the scripts cannot live inside `build.lua`
  itself: `build.lua` names the steps, and each step runs `lua tools/X.lua`.

**Lua-scripted build tools elsewhere.** xmake's tasks (`task("x")` with an
`on_run` function, run as `xmake x`) and premake's actions do this the same
way: the build file names a step, a Lua function or file does it, and
running it is one word after the tool's name. Both keep the build's own
description apart from scripts that touch git or the network, as sqmake's
sandbox does.

**What Lua lacks, and the answer.** Standard Lua has no directory listing,
`mkdir` or JSON. A small shared library in `tools/lib/` gives them:

- `run{...}` and `read{...}`: a command as a list of words, quoted for the
  shell, like sqmake's `cmd` lists; its status, or its output.
- `files(dir)`: `git ls-files` inside the repository (what a tool should
  look at anyway), `find` outside it.
- `json.lua`: a small reader, written here (no third-party code), for the
  manifest checks that use Python today.

**The scripts today** (`tools/`, 2026-12-21):

| script | lines | who runs it | becomes |
|---|---|---|---|
| bootstrap.sh | 406 | CI, release, anyone after cloning | `tools/bootstrap.lua` (before sqmake can read build.lua) |
| ci-toolchain.sh | 67 | CI only | `tools/ci_toolchain.lua` |
| version-check.sh | 120 | CI, release | `tools/version_check.lua`; `sqmake check-version` |
| release.sh | 493 | CI (status, --help), by hand | `tools/release.lua`; `sqmake check`, `source`, `bundle`, `tag` |
| smoke.sh | 335 | `sqmake smoke`, CI | `tools/smoke.lua`; `sqmake smoke` unchanged |
| clang-check.sh | 228 | by hand | `tools/clang_check.lua`; `sqmake lint`, `sqmake format` |
| lua-check.sh | 170 | by hand | `tools/lua_check.lua`; part of `sqmake lint` |
| sq-sync.sh | 277 | by hand | `tools/sq_sync.lua` |
| docs-archive.sh | 132 | by hand | `tools/docs_archive.lua` |
| clean_backups.sh | 84 | by hand | `tools/clean_backups.lua` |
| check_template_drift.sh | 114 | by hand | `tools/template_drift.lua` (both in one) |
| port_to_template.sh | 162 | by hand | `tools/template_drift.lua --write` |
| release.fish | 505 | no one (a copy of release.sh) | removed |
| clang-check.fish | 174 | no one (a copy) | removed |
| lua-check.fish | 205 | no one (a copy) | removed |
| fish-lint.py | 188 | CI, to check the fish | removed |
| split.sh | 183 | no one: "ONE TIME", done when squared split off | removed |
| probe/ | 13 files | no one: NDK and SFML probes from before sqterm | removed |

Removed files stay in git history; nothing is lost.

`release.yml` repeats much of `release.sh` in YAML (staging, the source
tarball, checksums). After the move, CI and the phone run the same
`tools/release.lua` steps, so a release made by hand and one made by CI
cannot drift.

**Release layouts that disagreed.** release.sh's bundle (`bin/`, `share/`,
an `install.sh`) was not what CI published (sqpg beside `resources/` and
`lua/`, no installer), and its source tarball held squared-pg alone, which
cannot build without sqcart. CI's are the published ones, so release.lua
makes those, and the `install.sh` goes: the release notes already say to
unpack and run `./sqpg`, and sqterm installs sqpg with `pkg`. The bundle's
`resources/` now holds squared's four kinds as folders (git archive, as the
source tarball does), not links plus the whole clone.

**No shell tool is left.** CI's one-line `clang`/`clang++` wrappers are
written by ci_toolchain.lua; they are compiler wrappers, not tools.

## End goal

**Must**
- Every tool is Lua 5.4, runs with `lua` from any folder, and finds the
  repository from its own path.
- CI runs the Lua tools themselves (no copy of their logic in YAML), and
  checks every `.lua` in `tools/` parses.
- No fish, Python or bash tool left; the spec says Lua (a decision that
  amends D-044, and §1.7).
- `sqmake tag` refuses to tag anything but an up-to-date `main` whose
  `VERSION` is the tag's, then tags and pushes. (Today's alpha.10 tag landed
  on an old commit because nothing checked.)

**Should**
- The everyday steps are `sqmake` words: `check`, `check-version`,
  `package`, `source`, `verify`, `tag`, `smoke`, `lint`, `format`.
- Each tool says what it does with `--help`, from its own header.
- Colour only on a terminal and never with `NO_COLOR`, as kit.cli does.

**Could**
- A `tools/lib/` shared with squared and sqterm when they need the same
  helpers (then it moves to squared, as an invariant several apps use).

**Extension options**
- A new tool is one Lua file and, if everyday, one `action{}` line.

Priorities: tools never ship in sqpg, so RAM and speed at run time are
untouched; Lua starts faster than bash and Python. Ergonomics is the gain:
one language, one copy, one word to run it.

## Sprints

### Sprint 1: the base, and what CI needs first (done, #31)

Delivers: CI assembles, installs its toolchain and checks the version with
Lua. Done when: CI passes with no `.sh` call before the build.

- [x] `tools/lib/sh.lua` (run, read, quote, files, exists, root) and
  `tools/lib/json.lua`.
- [x] `tools/bootstrap.lua`: clone or update to the pins, `--check`,
  `--update`, `--latest`, as bootstrap.sh does.
- [x] `tools/ci_toolchain.lua`: clang, lld and libc++ from apt.llvm.org,
  the wrappers, sqmake from source.
- [x] `tools/version_check.lua`, with the manifest checks on json.lua.
- [x] `tools/hygiene.lua`: the Lua tools parse, manifests are JSON, no
  generated workspace committed (CI's checks, from YAML and Python).
- [x] CI and release.yml install `lua5.4` and call these; the hygiene job's
  JSON check uses json.lua; "shell scripts parse" becomes "Lua tools parse".
- [x] `build.lua`'s missing-sqcart message names `lua tools/bootstrap.lua`;
  `sqmake check-version` and `sqmake hygiene`.
- [x] bootstrap.sh, ci-toolchain.sh and version-check.sh removed.

### Sprint 2: the release (done)

Delivers: one release script, run by hand and by CI. Done when: release.yml's
staging, source tarball and checksums call `tools/release.lua`, and
`sqmake tag` refuses a stale `main`.

- [x] `tools/release.lua`: check, source, bundle, verify, sums, tag,
  status, clean. `tag` checks the branch is `main`, equal to `origin/main`,
  the tree is clean and `VERSION` matches, then tags and pushes.
- [x] `build.lua` actions: `check`, `source`, `bundle`, `tag`.
- [x] release.yml calls those steps, and ci.yml makes the bundle and the
  source tarball on every pull request, so a release is never the first time.
- [x] release.sh, release.fish, fish-lint.py removed; CI's fish job removed.

### Sprint 3: smoke and lint (done)

Delivers: the end-to-end test and the code checks in Lua. Done when:
`sqmake smoke` runs `tools/smoke.lua` and passes on both CI runners.

- [x] `tools/smoke.lua`, the same checks as smoke.sh; kit.termux's JSON
  test is a file of its own, not a heredoc (since moved beside the kit, in
  squared's kits/kit.termux/test).
- [x] `tools/clang_check.lua` (clang-format, clang-tidy; no Python) and
  `tools/lua_check.lua` (every `.lua` in lua/ and tools/ compiles).
  lua-check's StyLua, lua-language-server and tree-sitter checks are
  dropped: none is in sqterm, and none is clang, neovim or Lua.
- [x] `sqmake lint` and `sqmake format`.
- [x] smoke.sh, clang-check.sh/.fish, lua-check.sh/.fish removed.

### Sprint 4: the rest (done)

Delivers: no shell tools left. Done when: `tools/` holds only `.lua`.

- [x] `tools/sq_sync.lua`, `tools/docs_archive.lua`,
  `tools/clean_backups.lua`.
- [x] `tools/template_drift.lua`: check_template_drift and port_to_template
  in one, on today's layout (sqmake, not make; no `~/sqsysroot`).
- [x] split.sh and probe/ removed; BUILDING's host check is `sqmake toolchain`.

### Tasks

- [x] A decision recording the move (D-083, amends D-044) and §1.7 rewritten.
- [x] Docs that name a `.sh` or `.fish` tool name the Lua one (decision
  records and reports from before keep their words, as history).
- [x] AGENTS.md: tools are Lua; how to run one.

## Questions

None that block. split.sh and probe/ are removed in Sprint 4 rather than
ported, since nothing has run them since squared split off and sqterm
replaced Termux; say if either should be ported instead.
