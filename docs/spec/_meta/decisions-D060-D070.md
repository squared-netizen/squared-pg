---
title: Spec decisions — D-060 to D-070 (pending merge)
tags: [spec, meta, pending]
---

# Pending decision entries

**These are not yet in [[Spec decisions]].** Append them there, matching the
existing format, then delete this file.

## Numbering

The log runs D-001 to D-059 with **D-057 absent** — an unexplained gap, left
alone rather than filled, since a reused number is worse than a missing one.

**D-060 is written to match an existing citation.** `tools/bootstrap.sh` cites
D-060 for the pin circularity, but no such entry was ever recorded. The entry
below is reconstructed from the script's own comments and the failure it
describes; check it against your memory of that session before merging.

Earlier drafts this session proposed D-057–D-063 for these decisions. Those
numbers collide with the real D-058 and D-059 and should be discarded.
`docs/decision-D061.md` in the docs root is one such draft; its content is
D-064 below.

---

## D-060 — `--latest` exists because a pin cannot advance itself
**[[1.7 Tools]]**

`bootstrap.sh` checks out the pin; `--update` records whatever is checked out.
Running them in sequence writes the old pin straight back.

**The failure was silent and every individual step reported success.** A pushed
change to `squared` was reverted by a bootstrap doing exactly what it was told.
Nothing in the output said a version had moved backwards.

`git pull` was not the alternative: before D-065 bootstrap left each component
on a detached HEAD, where pull refuses.

`--latest` fetches, moves each component to *the remote's own default branch*
rather than an assumed `main` — a component may call it something else, and
guessing would fail in a way that looks like a network problem — and records
that as the new pin.

Rejected: making `--update` fetch first, which would silently change what "the
current checkout" means — the one thing `--update` is for.

---

## D-061 — Kit headers live at `sq_kit/include/<kit-name>/`
**[[2.9 Kits]]**

Supersedes the `sq_kit/include/squared/kit/<header>` layout shipped in the
first four kits.

A generated project compiles with two include roots, `-Isq_app/include` and
`-Isq_kit/include`. Header resolution takes the first match in `-I` order and
**issues no diagnostic when a second file of the same name exists further down
the list.** With both roots flat, any shared filename resolves silently to the
app's copy — including from inside kit sources, which surfaces as errors in a
translation unit the user never touched.

The names at risk are exactly the ones a bridge wants: `window.hpp`,
`graphics.hpp`, `event.hpp`. One prefix segment makes the roots disjoint by
construction, so no `-I` ordering discipline and no naming convention has to be
maintained by kit authors.

**The segment sits inside the include root, not above it.** A layout of
`sq_kit/<kit-name>/include/` looks equivalent when browsing the tree but is
not: the `-I` would point at `sq_kit/<kit-name>/include`, the include string
would be bare `<gl.hpp>`, and the flat-search-space problem returns in full.
Recorded because the distinction is invisible in a directory listing.

The segment is the kit name rather than a generic `squared/` because it is the
only variant that survives multiple kits in one workspace: `squared/` collides
with itself the moment a second kit appears.

Rejected: a shared installed include root under `sqsysroot`, which would have
justified a fuller namespace. Kits are owned by the workspace that contains
them; there is no shared kit and no mechanism to produce one.

---

## D-062 — Kit identifiers are exactly two dot-separated segments
**[[2.9 Kits]]**

`kit.opengl`, `kit.sfml`. Template identifiers stay free-form
(`template.android.cpp`).

D-061 derives a filesystem path segment from the kit identifier, and that
derivation must be total. `kit.sfml.x11` could map to `sfml/x11/`, `sfml_x11/`,
or be an error — each with different collision properties. Constraining the
identifier removes the question rather than answering it.

Templates are unconstrained because template identifiers never produce include
paths. **The asymmetry follows from what each identifier is used for, not from
a general naming rule.**

Already enforced in practice: `project_name` is typed `identifier`, and
`-p project_name=a.b` is refused with `template.parameter.invalid`. No new
validation was required.

---

## D-063 — The dot remains the single namespace separator
**[[2.6 Identity]]**

Confirms existing practice; recorded because it was reopened.

Underscore and hyphen alternatives were rejected. The dot reads as hierarchy —
kind, then identity, then optional qualification — and `template.android.cpp`
expresses that `android.cpp` is a subdivision of android templates, which
`template_android_cpp` flattens into one opaque token.

**The separator is already load-bearing elsewhere.** `manifest_extension()`
resolves dotted paths and consumer sections nest under dotted keys. Changing
identifier separators would leave the dot as the manifest-path separator and
something else as the identifier separator — two conventions where there is
one.

CLI cost is nil: dots are not shell metacharacters, so no quoting, no escaping,
no glob interaction.

See Q-27: §2.8.1's grammar and cartridge format §5.2's still disagree on
segment counts, and this entry does not resolve that.

---

## D-064 — Ownership tables glob the kit's own tree, enumerate outside it
**[[2.9 Kits]]**

`ownership.generated` uses a glob for the kit's own subtree (`sq_kit/**`) and
literal paths for files dropped outside it (`mk/kit_<name>.mk`).

Both forms were in use. kit.terminal globbed; kit.lua, kit.opengl and
kit.termux enumerated their single header. **The D-061 flatten showed the
difference is not cosmetic:** the glob was immune to the header move, while all
three literal entries needed rewriting, and a stale entry would have left a
file `workspace.verify` no longer tracks.

The split follows ownership itself. Everything under `sq_kit/` belongs to the
kit whatever it is named, so the pattern states a fact that stays true across
refactors. Files outside that subtree share a directory with other producers,
so the claim has to say which file is whose.

kit.lua, kit.opengl and kit.termux should be converted to the glob form; their
literal entries are correct post-flatten but remain fragile.

---

## D-065 — Vendored components sit on a branch, never detached
**[[1.7 Tools]]**

`bootstrap.sh` places each vendored component on `pin/<ref>` at the pinned
commit rather than checking out the bare ref. A 40-character SHA is abbreviated
in the branch name.

`git checkout <sha>` leaves a detached HEAD. A commit made there belongs to no
branch and is reachable only by its SHA, **with no warning at commit time, at
status time, or at any point before it is lost.**

Not hypothetical: the D-061 flatten was committed onto a detached HEAD in
`resources/.squared` and survived only because the SHA was still in scrollback.
`git push` refused it; `git status` in the parent repo showed a clean tree;
every individual step reported success.

The script's own header already made this argument for choosing a script over
submodules — that a contributor should get "an ordinary checkout on an ordinary
branch, not a detached HEAD they have to remember to fix before committing."
The implementation did not do what the rationale claimed.

**If that branch exists and has moved, the script reports and leaves it.** A
component branch that has moved means somebody worked there; discarding it
would recreate the failure this change exists to prevent, only louder.

`tools/sq-sync.sh` handles components bootstrapped before this change, which
stay detached until named.

---

## D-066 — Pin files may carry a semantic version, resolved to an exact tag
**[[1.7 Tools]]**

`SQUARED_VERSION` and `SQCART_VERSION` may contain `0.3.0`, resolved to tag
`v0.3.0` or `0.3.0`. A SHA, tag or branch name continues to work.

**A pin names one exact tag. It is not a range.** Ranges would make bootstrap
enumerate tags and select the highest match — a resolver in the one script that
touches the network, and a return to "give me whatever satisfies this", which
is the failure the pins exist to prevent. Ranges stay in cartridge manifests,
where they describe compatibility rather than select a checkout.

A SHA pin is correct and unreadable. It cannot be compared by eye against a
manifest's `requires.framework`, gives no signal about the size of a change,
and in practice went un-bumped because updating it meant copying forty
characters.

`--update` records a tag when HEAD carries one, and **refuses** when the
existing pin is a version and HEAD has no tag — silently changing a pin's kind
leaves the next reader unable to tell whether it was deliberate.

**New invariant: a published tag in `sqcart` or `squared` is never repointed.**
A semver pin is reproducible only so long as this holds. Re-tagging silently
changes what every past commit of squared-pg builds against, and nothing in the
build would report it.

Neither repository carries tags yet; until they do, semver pins cannot resolve
and bootstrap says so explicitly.

---

## D-067 — SFML on Android is a template, not a kit
**[[2.8 Templates]]** · **[[2.9 Kits]]**

`template.android.sfml` exists because SFML cannot be applied to
`template.android.cpp` as a rendering kit. Three independent blockers, each
verified in SFML 3.1.0's source:

- `src/SFML/Main/MainAndroid.cpp:491` defines `ANativeActivity_onCreate` — the
  same process entry point `android_native_app_glue` occupies. `sfml-main`
  links with `-u,ANativeActivity_onCreate` to force it in. Two definitions, one
  slot.
- `WindowImplAndroid(WindowHandle)` is an **empty stub**: the parameter is
  commented out. Adopting an existing `ANativeWindow*` compiles and does
  nothing.
- `WindowImplAndroid` reaches global `ActivityStates` sixteen times via
  `getActivity()`, which asserts on a pointer set only by SFML's own
  `ANativeActivity_onCreate`.

**SFML is the platform layer on Android; it does not plug into someone else's.**
`template.android.cpp`'s `sq_android/entry.cpp` is ownership class `seeded` —
the user's file — so a kit could not replace it even if the symbol collision
did not exist. And the kit doctrine holds: a kit adds to a workspace's build,
it does not reorganise it.

The two templates are alternatives, and `sq_app/` compiles unchanged under
both. That portability is what makes the choice reversible, and it is worth
defending.

Rejected: a renderer-contract header both kits satisfy. It would solve the
`__has_include(<opengl/gl.hpp>)` hardcoding in `template.android.cpp` — still
worth solving, see Q-29 — but it cannot solve an entry-point collision.

---

## D-068 — Vendored third-party source lives in `third-party/`; artifacts ship in the cartridge
**[[1.6 Third-party dependencies]]** · **[[2.13 Dependency graph]]**

SFML's source is vendored at `third-party/SFML-3.1.0/`, its dependencies at
`third-party/sfml-deps/`. `tools/build-sfml.sh` produces static archives into
`build/sfml-stage/`; `--install` copies them into kit.sfml's payload for local
iteration, gitignored. At release time CI builds them and they reach users
inside the cartridge.

**Source cannot live under `resources/`.** §2.13.2 makes resources inert data
with no outgoing dependencies, and §2.13.6 lists a file-type check over
resource roots as an enforcement mechanism. Eight hundred `.cpp` files and a
CMake build are what that check exists to catch; built archives are worse.

That is also why `third-party/` is at the repository root — the same place
miniz and yyjson already live.

**Generation stays a file copy.** The engine's capabilities are copy,
substitute, plan, generate, index, archive, rename. Nothing builds, and nothing
needed to: the compile happens in tooling, the same place `bootstrap.sh`
already lives and for the same reason.

The workspace stays self-contained, so the smoke suite's "the generated project
does not depend on the generator" check remains honest.

Rejected: a `package.vendor.sfml`. §2.11.1's taxonomy assigns external
frameworks to kits and reserves packages for Squared's own functionality;
putting SFML in `resources/packages/` would have contradicted it *and* put
source in a resource root.

Rejected: referencing a shared build under `sqsysroot`, which breaks the
generated-project independence invariant outright.

---

## D-069 — kit.sfml ships SFML's include tree verbatim, and archives under `sq_kit/lib/`
**[[2.9 Kits]]**

Two conventions this kit is the first to need.

**Headers at `sq_kit/include/SFML/`, capital, not a D-061 kit-name directory.**
The payload is a third party's include tree reached as `<SFML/Window.hpp>`, not
a Squared-side bridge. D-061 exists to keep *bridge* headers from colliding;
kit.sfml ships no bridge header, so there is nothing to collide with. The
scaffolded `include/sfml/sfml.hpp` was removed for the same reason — on a
case-insensitive filesystem it and `include/SFML/` are the same path, and CI
runs on macOS.

**Archives at `sq_kit/lib/`,** declared in the manifest's `binary.archives` so
the location is stated rather than implied.

The manifest also carries a `binary` block recording ABI, API level and
linkage. Nothing reads it yet. It is the field a resolve-time ABI check would
use, and without it the archives are anonymous: nothing in
`libsfml-window-s.a` says arm64-v8a at API 24.

---

## D-070 — Kits are an ordered list; ordering is the author's responsibility
**[[2.9 Kits]]**

`--kit` is accepted repeatedly and carried as an ordered list end to end. This
was found to be **already implemented**: `squaredpg.args` lists `kit` as
repeatable, `build_config` passes `kits` through, and a two-kit generation
against `template.terminal.cpp` applies both in order.

When kit-on-kit dependency is enforced, the user supplies the order and a kit
that depends on another must be listed after it. **Validation fires at
generation time.** A wrong order surfacing as a missing symbol inside generated
code is expensive to diagnose on-device and points the author at the wrong
artifact.

### The schema is already complete

Every field needed lives in `consumers.squared_pg` and none of it touches
sqcart:

- `requires.kits` — present and empty in all four original kits
- `provides` — kit.terminal declares `console.io`, `text.regex`, `files.handle`
- `conflicts_with` — **populated**: kit.terminal declares a conflict with
  kit.ncurses

Note the shape difference: a template's `requires.kits` is
`{required: [], optional: []}`; a kit's is a flat array. A template declares a
selection policy, a kit declares peers. Both intentional.

### What overlap detection can and cannot do

**Declared overlap is detectable.** Two kits claiming the same `provides`
string is a comparison of two string lists; `integration_arity` already refuses
two renderers on a single-arity area, and the smoke suite exercises it.

**Undeclared overlap is not.** Two kits that each quietly own an EGL context
without saying so are indistinguishable from two that cooperate.

The kit author's responsibility is therefore narrower than "be mindful":
declare accurately what a kit provides and conflicts with. The generator
enforces what is declared. Enumerating incompatible pairs is explicitly not
attempted — it would require sqpg to track every framework's resource model and
would still be incomplete.

### Deferred

Reading `requires.kits` for ordering, `provides` for overlap, and
`conflicts_with` for the data already waiting in it. Adding kits to an existing
workspace after generation.

---

## D-071 — `sq_app` uses SFML under template.android.sfml
**[[2.8 Templates]]** · supersedes the rule stated in D-067's rationale

`sq_app/` may include `<SFML/Graphics.hpp>` and `<SFML/Audio.hpp>` freely.
`App::render` takes an `sf::RenderTarget&`.

The template originally forbade SFML in `sq_app/` so the same class would
compile unchanged under `template.android.cpp`. **That bought portability to a
template with neither Graphics nor Audio, at the cost of making `sf::Texture`,
`sf::Font`, `sf::Text` and `sf::Sound` unreachable from the only place
application code is supposed to live.**

Found by building a real test project against the template: the first user hit
the rule immediately and overrode it, which is the clearest signal a rule is
wrong.

`sf::RenderTarget&` rather than `sf::RenderWindow&` so the same drawing code
works against an `sf::RenderTexture` — which is how a project screenshots, or
renders at a resolution it does not present at. `app.hpp` forward-declares it
rather than including `<SFML/Graphics.hpp>`, so files including `app.hpp` do
not pay for that header.

The platform layer opens an `sf::RenderWindow`; a plain `sf::Window` has no
`draw()`.

**What remains excluded is `<android/...>`.** SFML already abstracts the
platform, so reaching past it gives up portability between devices rather than
between templates. `<android/log.h>` is the exception, used by the demo.

---

## D-072 — Assets are packaged, and open by bare name
**[[2.8 Templates]]**

`mk/squared_android_package.mk` passes `-A $(SQ_ASSETS_DIR)` to `aapt2 link`,
and the template ships `sq_android/assets/`.

**Without it the directory existed, looked right, and reached nothing.** SFML
reads every file it opens on Android through `AAssetManager`, which sees only
what packaging placed under `assets/` in the APK — so every `sf::Font`,
`sf::Texture` and `sf::Music` failed to open at runtime with no build-time
complaint. Survivable under `template.android.cpp`, which draws through raw
GLES; fatal under this one.

`-A` is passed only when the directory holds something: aapt2 rejects an empty
asset directory and a freshly generated project has one. The template therefore
ships a README in `assets/`, which also means the packaging path is exercised
on the first build rather than lying dormant.

### The stamp

A file list is an unreliable prerequisite. **Removing the last asset changes no
prerequisite at all**, so make relinks nothing and the APK keeps shipping a
file the tree no longer has. `$(SQ_ASSET_STAMP)` holds names and mtimes,
sorted, and flips on add, rename, remove and touch alike.

Taken from the workaround a user wrote in their own Makefile, which is where
the defect was found.

### The path

Bare name relative to the assets root. `sq_android/assets/ui/panel.png` opens
as `"ui/panel.png"`; subdirectories survive and no prefix is wanted. SFML's
`FileInputStream` hands the path unchanged to `AAssetManager_open`
(`src/SFML/System/Android/ResourceStream.cpp`).

Assets are read from inside the APK; nothing is unpacked to storage.

One trap: that Android branch is taken only when an activity exists. Without
one, `FileInputStream` falls through to an ordinary `fopen` and silently reads
the filesystem.

---

## D-073 — Vendored dependencies are staged into the build tree
**[[1.6 Third-party dependencies]]**

`tools/build-sfml.sh` copies each dependency to
`build/sfml-build/_deps/<name>-src` and points
`FETCHCONTENT_SOURCE_DIR_<NAME>` there, rather than at
`third-party/sfml-deps/<name>` directly.

**SFML names source files by absolute path in its unity-build exclusions.**
`src/SFML/Graphics/CMakeLists.txt` excludes freetype's `pfr.c` and `smooth.c`
as `${FETCHCONTENT_BASE_DIR}/freetype-src/src/pfr/pfr.c`, because `pfr.c` uses
`local` as a variable while `src/gzip/zutil.h` does `#define local static` —
combining them in one translation unit is a syntax error.

Point the source directory anywhere else and that exclusion names a path that
does not exist. **CMake matches source-file properties by path string, not by
inode, so a symlink does not help.** `set_source_files_properties` silently
does nothing, `pfr.c` joins the unity blob, and freetype fails with seven
errors about `local` — none of which mentions unity builds, exclusions or the
source directory.

Staging by copy rather than hardlink: `cp -al` fails on Android's filesystems,
and its partial failure leaves a destination directory that makes a subsequent
`cp -a` nest the tree one level deeper. The script clears the destination
before every attempt and verifies a `CMakeLists.txt` landed.

---

## D-074 — Patched dependency trees are committed
**[[1.6 Third-party dependencies]]**

The six dependency `CMakeLists.txt` files that SFML patches are patched once by
`tools/build-sfml.sh --patch` and the results committed, rather than patched on
every build or patched into a scratch copy.

They are all `string(REPLACE)` or `string(REGEX REPLACE)` whose output no
longer matches their own input, so re-running is safe. Committing keeps the
build from mutating `third-party/`, so `git status` stays clean there and a
real edit is visible.

**The hazard is not a patch that fails; it is a patch that silently does
nothing.** These are version-pinned literal matches. Bump freetype and
`HARFBUZZ_FOUND` may not appear where expected — `string(REPLACE)` does
nothing, the patch reports success, and the build fails later somewhere
unrelated. A patched tree and an unpatched one look identical.

So `build-sfml.sh` asserts each patch's post-condition before every build and
refuses to configure otherwise. Recorded because the assertion looks like
belt-and-braces and is not: it is the only thing distinguishing the two states.

`third-party/README.md` records which six files differ from their upstream tag,
so the divergence reads as deliberate rather than as corruption.

---

## D-075 — `shared` in a manifest is spec-reserved `merged`
**[[3.5 Packages]]**

`shared` in a package's ownership class was cited in `details/plan.hpp` and never
recorded, leaving the vocabulary half-authored. It is the implementation spelling
of the spec-reserved `merged` class, which v1 does not implement (§D-020): a
file that ships in a package's payload tree and is handed to the user to own
once generated.

The leading comment in `details/plan.hpp` now says `shared`, matching the release
sequence, and the ownership tables (§2.7.4) read `shared` the same way they read
its companions.

Rejected: inventing a new reserved word distinct from `merged` — two names for an
un-implemented class, in a vocabulary that is already three words long.

---

## D-076 — Packages follow D-031's payload root, through a shared helper
**[[3.1 Packages]]** · [[2.7 Project generation model]] · [[2.2 Identity]]

A package cartridge names one payload root; that root is the package's
`tree_prefix`, exactly as D-031 chose for templates and kits. Rather than a new
resolution rule per resource kind, `detail::payload_prefix()` serves the package
resolver too — the same function that already owns the D-031 tree detection.

**[[limitations]]** Nothing a package materializes may live outside that root.

Rejected: inventing a package-shaped payload convention — packages are not a
special case, and a second convention would have to be documented, enforced, and
explained, none of which earns its keep.

---

## D-077 — `shared` is a real ownership class; provenance hashes are unconditional
**[[3.2 Packages]]** · [[2.7.4 Ownership]] · [[2.14 Workspace verification]]

The engine materializes package payload with the `shared` ownership class, with
`generated` for the build fragments a package contributes to `mk/`. Package
materialization runs `project.plan`, `project.generate`, writes to the journal,
and records provenance **including the sha256** of every payload file — the
hash is written regardless of ownership class, so a workspace verify that reads
carryover files has something to check. The earlier "materialization not
implemented" diagnostic on empty payload is replaced by a warning (D-079).

Deferred to the update path, following **[[ROADMAP]]** item 3 and
**[[limitations]]**: the `regenerate`/`.new`-writeback half of v1
ownership semantics. Generate currently records the same content to the same
path, so the conflict question does not arise until journals can advance
existing workspaces wells and write back. Until then a re-generated workspace
is refused up front.

Rejected: requiring every materialized file carry `generated` ownership as
packages took from kits — the generator cannot edit user code it never wrote
without asking first; keeping the diagnostic and silently dropping the package
was the v0 behaviour that misled users into shipping shells.

---

## D-078 — A package claims a taken path only via an explicit override
**[[3.3 Packages]]** · [[2.7.10 Generation plan]]

Allowable contribution order is template → kits → packages because reciprocal
ordering is the two orderings we must not ship (a field claiming its sequence
declaration would claim those two too). A package path that collides with a
path already claimed by the template or a kit is an integration-point conflict
(`kit.integration_point.conflict` — the same code kits use for the same situation), failed at plan time.

A package may reclaim a path another contribution already claimed only when its
cartridge manifest names that exact path in an `overrides` list; anything short
of an exact name is *not* an override, and a last-writer-wins race is not.

Rejected: last-writer-wins on collisions (silent, order-dependent, and exactly
what §2.7.10's conflict rule is for); glob overrides (a glob that matches two
paths authorises both, widening the map for what an exact path would not buy);
any override defaulting on (an author must declare intent).

---

## D-079 — Packages surface like kits in reporting and metadata
**[[3.4 Packages]]** · [[2.7 Project generation model]] · [[2.6 Storage]]

`plan`/`new`/`--json` report packages in the same shape as kits — there is no
package-shaped reporting variant. `metadata.json` records packages under
`resources.packages` as `{id, version}` objects, mirroring kits; provenance rows
list every package path with its sha256.

Rejected: a distinct package shape in reports (three kinds, three shapes, no
information gained); npm-style `package-lock` json (one more file to keep in
sync with the metadata that is already the journal).

---

## D-080 — Template `requires.packages` is advisory, never auto-injected
**[[3.5 Packages]]** · [[2.7.9 Conformance]] · *Superseded by D-082 for the
default workflow; the engine still injects nothing.*

A template's `requires.packages` is a warning source, not an injection rule.
Generating a template with a package requirement the workflow did not request
warns and continues; it never silently adds the package)Skip. The android
template declares `package.squared-core` in `requires.packages`.

Rejected: auto-injecting the package (a parameter the user did not ask for
turns up in their project unannounced); refusing to generate (turns a
rendering-less android build from a wanted state into an error).

---

## D-082 — The default workflow adds required packages, and says so
**[[3.5 Packages]]** · [[2.7.6 Package resolution]] · *Supersedes D-080 for
the default workflow (decided 2026-11-30, the user).*

A template's or a kit's `requires.packages` names what it is written
against: template.sq_tui.cpp cannot build without package.squared-tui. The
default workflow (workflow.sqpg.default) now adds each one the request did
not name, after the request's own, and prints a line for each:
`sqpg: adding package.squared-tui, which template.sq_tui.cpp is written
against`. D-080's objection was a package turning up unannounced; announced,
and listed in the workspace's README (the new `{{package_list}}` built-in),
it is what the user asked for.

The engine still injects nothing (2.7.6: selection is the workflow's): it
reports what a template or kit requires (`template.resolve` and
`kit.resolve` give `requires_packages`), and keeps warning when a request
leaves one out, for a workflow that chooses not to add it.

---

## D-081 — Cartridges are read through sq.cart (format 3.0); one build, clang and libc++
**[[2.6 Storage]]** · [[1.3 Engine]]

The engine reads every template, kit and package through sq.cart, sqcart's
3.0 reader, behind `engine/src/services/cartridge.hpp`: a `.sq` file through
`sq::cart::Archive`, a folder through `sq::cart::Folder`. A 2.0 cartridge is
refused (sqcart's spec §13: no 2.0 reading); the shipped resources moved to
3.0 once, by squared's `tools/cartridges_to_3.lua`. The cartridge format
records no provenance and knows no kinds: `template`, `kit` and `package`
are this engine's, in `kind` and in `consumers.squared_pg`, as before.

sq.cart is C++23 modules with `import std;`, so the engine is built with
clang 19 or later and libc++, C++23, by the Makefile alone (decided
2026-11-20). `cartridge.cpp` is the one source that imports a module. The
CMake build, the GCC jobs and the Apple-clang jobs are gone; CI runs Linux
x86_64 and arm64 and macOS (Homebrew's LLVM) through `tools/ci-toolchain.sh`.
sqcart's CLI shipped beside sqpg is sqcart/v3's `sqcart3`, installed as
`sqcart`.

Rejected: keeping CMake beside the Makefile (CMake's `import std` support is
experimental, and two builds to keep equal was already the source of a bug);
a second reader of exploded cartridges in the engine (two readers can
disagree about what a cartridge is).

---

## D-083 — Repository tools are Lua
**[[1.7 Tools]]** · amends D-044

Every tool in `tools/` is Lua 5.4, run with `lua` from any folder; shared
helpers are in `tools/lib/` (commands as lists of words, a JSON reader).
The everyday ones are also `sqmake` words in `build.lua` (`sqmake
check-version`, `sqmake hygiene`, `sqmake smoke`, and the release's steps as
they move). CI runs the same files, so a step made by hand and one made by
CI cannot drift. Decided 2026-12-21, Jesse: "Move them to Lua", after "i
use zsh now" and "or lua".

Why Lua and not bash: Lua is what sqterm ships for scripts ("what sqterm's
own scripts become in place of zsh and bash ones"), squared's own tools are
Lua, and sqmake's build files are Lua. One language for every script in
the system, and no shell's quirks: the reason D-044 left fish (scripts that
could not be run where they were written) is met, because `lua` runs on the
phone, on CI and on a desktop alike.

`build.lua` cannot hold the tools themselves: sqmake's Lua is sandboxed (no
`io`, no `os` but `getenv`, commands only inside a verb, and no words passed
to a step). So `build.lua` names the step and `tools/X.lua` does it.

No shell tool is left. The one-line `clang`/`clang++` wrappers CI writes
are compiler wrappers, not tools. The `install.sh` release.sh wrote into a
bundle goes with it: the bundles CI published never had one (unpack and
run `./sqpg`), and sqterm installs sqpg with `pkg`.

Rejected: keeping bash with a Lua copy (two copies drift: D-044's lesson);
fish (Jesse no longer uses it); Python (not in sqterm).

Plan: [docs/plans/tools-in-lua.md](../../plans/tools-in-lua.md).

---

## D-084 — A new workspace starts at stage `prototype`

[[2.7 Project generation model]]

A workspace's `SQ-INF/manifest.json` now carries `"stage": "prototype"` beside
`"version": "0.1.0"`. The stage is the developer's own scale (prototype,
pre-alpha, alpha, beta, release) and means only what they say it means.
`square version stage` changes it, and squared's build puts it in every
build's version line and in Android's versionName (squared's
`docs/plans/versions.md`). The generator writes the first step of the scale so
a new workspace says where it stands from its first build.
