-- tools/smoke.lua: end to end. Generate workspaces, build them, run them,
-- and check that what came out is what the plan promised.
--
--   lua tools/smoke.lua [BUILD_DIR]      (or: sqmake smoke)
--
-- BUILD_DIR holds sqpg (build/). A workspace builds with $SQMAKE, else the
-- sqmake on PATH. Scratch work goes under $TMPDIR, never /tmp (the phone
-- has none), and is removed at the end, pass or fail.
-- kit.termux's own test (squared's kits/kit.termux/test) is built in a
-- generated workspace: the only way to reach a module inside a cartridge.

package.path = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/lib/?.lua;" .. package.path
local sh = require("sh")
local json = require("json")

if arg[1] == "-h" or arg[1] == "--help" then print(sh.usage(arg[0])) os.exit(0) end

local root = sh.root
local build = arg[1] or (root .. "/build")
local sqpg = build .. "/sqpg"
local sqmake = os.getenv("SQMAKE") or sh.read{"sh", "-c", "command -v sqmake"} or ""

local tmp = os.getenv("TMPDIR")
if not tmp or tmp == "" then tmp = "/tmp" end
local scratch = sh.read{"mktemp", "-d", tmp .. "/squared-pg-smoke.XXXXXX"} or error("could not make a scratch folder")

local function cleanup() sh.run{"rm", "-rf", scratch} end
local function fail(text)
  io.stderr:write("smoke: FAIL: " .. text .. "\n")
  cleanup()
  os.exit(1)
end
local function step(text) print("\n== " .. text) end
local function at(rel) return scratch .. "/" .. rel end

--- sqpg's words, run in the scratch folder: true when it exits 0.
local function pg_words(...)
  local words = {sqpg, ...}
  words.cwd = scratch
  return words
end
local function pg(...) return sh.run(pg_words(...)) end
local function pg_quiet(...)
  local words = pg_words(...)
  words.quiet = true
  return sh.run(words)
end
local function pg_out(...)
  local words = pg_words(...)
  words.stderr = true
  return sh.read(words) or ""
end

local function is_file(rel) return sh.run{"test", "-f", at(rel)} end
local function has(rel, text) return ((sh.slurp(at(rel)) or ""):find(text, 1, true)) ~= nil end

--- The files under these folders (relative to scratch) whose text matches.
local function any_file(dirs, pattern, plain)
  for _, d in ipairs(dirs) do
    for _, f in ipairs(sh.lines{"find", at(d), "-type", "f"}) do
      if (sh.slurp(f) or ""):find(pattern, 1, plain) then return f end
    end
  end
  return nil
end

--- A program's output given text on its standard input.
local function feed(input, words)
  local file = at(".input")
  sh.write(file, input)
  return sh.read{"sh", "-c", '"$@" < "$0"', file, words, cwd = words.cwd} or ""
end

--- sqmake in a workspace, with the squared this test installs (PREFIX).
local function sqmake_in(dir, extra)
  local words = {"env", "PREFIX=" .. at("prefix"), sqmake, extra or {}}
  words.cwd = at(dir)
  return words
end
local function require_files(dir, list)
  for _, f in ipairs(list) do
    if not is_file(dir .. "/" .. f) then fail("missing " .. dir .. "/" .. f) end
  end
end
local placeholder = "{{[%l_]+}}"  -- {{name}}; Lua's own {{...}} is no placeholder

if not sh.is_exec(sqpg) then fail("no sqpg at " .. sqpg .. " (run sqmake first)") end
if sqmake == "" or not sh.is_exec(sqmake) then fail("no sqmake (set SQMAKE, or put it on PATH)") end

step("engine reports itself")
if not pg("describe") then fail("describe") end

step("resources are indexed")
local list = pg_out("list")
for _, id in ipairs{"template.terminal.cpp", "kit.cli", "kit.lua"} do
  if not list:find(id, 1, true) then fail(id .. " not indexed") end
end

step("planning creates nothing")
if not pg_quiet("plan", "phantom", "--template", "template.terminal.cpp", "--kit", "kit.cli") then fail("plan") end
if sh.exists(at("phantom")) then fail("plan created a workspace") end

step("a missing required kit is refused before anything is written")
if pg_quiet("plan", "bare", "--template", "template.terminal.cpp") then fail("template.kit.required was not enforced") end

step("generate with kit.cli")
if not pg("new", "hello", "--template", "template.terminal.cpp", "--kit", "kit.cli") then fail("generate") end
require_files("hello", {"build.lua", "sq/build/template.lua", "sq/build/kit_cli.lua", "sq_app/src/main.cpp",
  "sq_app/modules/app.cppm", "sq_kit/cli/cli.cppm", "SQ-INF/manifest.json", "SQ-INF/files.json"})
-- kit.lua was not chosen, so nothing it gives may appear; nor make's files.
for _, f in ipairs{"sq_app/lua", "sq/build/kit_lua.lua", "Makefile", "mk"} do
  if sh.exists(at("hello/" .. f)) then fail(f .. " present in a workspace without it") end
end
if not has("hello/sq_app/modules/app.cppm", '"hello"') then fail("substitution did not run") end
local left = any_file({"hello/sq_app", "hello/sq", "hello/build.lua"}, placeholder)
if left then fail("unsubstituted placeholder left behind in " .. left) end
-- §2.7.13: no host path in the workspace's record, so it can move.
if has("hello/SQ-INF/manifest.json", scratch) or has("hello/SQ-INF/files.json", scratch) then
  fail("absolute host path in SQ-INF")
end

step("the generated project builds")
-- kit.cli builds on squared's sq.text, from the installed squared: here the
-- one sqpg carries, where `pkg install squared` puts it. A copy, not a
-- link: sqmake's glob, which finds the installed versions, follows none.
sh.run{"mkdir", "-p", at("prefix/share/squared/0.0.0")}
sh.run{"cp", "-R", root .. "/resources/.squared/packages/package.squared-core/tree/squared",
  at("prefix/share/squared/0.0.0/squared")}
if not sh.run(sqmake_in("hello")) then fail("generated project does not build") end
if not sh.is_exec(at("hello/build/hello")) then fail("no binary produced") end

step("the generated project runs")
-- The prompt has no newline after it, so echoed output shares its line:
-- the content is matched, not the line's shape.
local app = {at("hello/build/hello")}
if not feed("echo smoke-ok\nquit\n", app):find("smoke-ok", 1, true) then fail("app did not echo") end
if not feed("words a b c\nquit\n", app):find("3: c", 1, true) then fail("words were not split") end
if not (sh.read{app[1], "echo one-shot-ok"} or ""):find("one-shot-ok", 1, true) then fail("one-shot mode failed") end
if not sh.run{"sh", "-c", '"$0" </dev/null >/dev/null', app[1]} then fail("app did not survive empty input") end

step("the generated project does not depend on the generator")
local generated = {"hello/build.lua", "hello/sq", "hello/sq_app"}
local bad = any_file(generated, "squared-pg/resources", true) or any_file(generated, root, true)
if bad then fail("generated project names the generator's tree: " .. bad) end

step("regenerating over an existing workspace is refused")
if pg_quiet("new", "hello", "--template", "template.terminal.cpp", "--kit", "kit.cli") then fail("an existing workspace was overwritten") end

step("generate with kit.lua as well")
if not pg("new", "scripted", "--template", "template.terminal.cpp", "--kit", "kit.cli", "--kit", "kit.lua") then fail("generate scripted") end
if not is_file("scripted/sq_app/lua/main.lua") then fail("kit.lua did not seed the script workspace") end
if not is_file("scripted/sq/build/kit_lua.lua") then fail("kit.lua did not give its build file") end
if not sh.run(sqmake_in("scripted")) then fail("scripted project does not build") end

step("generation is deterministic")
-- One name, two places: equivalent inputs, byte-identical output, the
-- record included (§2.7.13).
sh.run{"mkdir", "-p", at("det/a"), at("det/b")}
for _, d in ipairs{"det/a", "det/b"} do
  if not sh.run{sqpg, "new", "twin", "--template", "template.terminal.cpp", "--kit", "kit.cli", "--kit", "kit.lua",
    cwd = at(d), quiet = true} then fail("generate twin in " .. d) end
end
if not sh.run{"diff", "-r", at("det/a/twin"), at("det/b/twin"), quiet = true} then
  fail("two equivalent requests produced different output")
end

step("the workspace's manifest says what it was made from")
if not has("hello/SQ-INF/manifest.json", '"template.terminal.cpp@') then fail("SQ-INF/manifest.json made_from") end

step("kit.termux generates and its JSON parser is correct")
if not pg_quiet("new", "phone", "--template", "template.terminal.cpp", "--kit", "kit.cli", "--kit", "kit.termux") then
  fail("generate with kit.termux")
end
require_files("phone", {"sq_kit/termux/termux.cppm", "sq/build/kit_termux.lua"})
sh.run{"cp", root .. "/resources/.squared/kits/kit.termux/test/termux_test.cpp", at("phone/test/")}
local phone_test = sqmake_in("phone", {"test"})
local phone_out, phone_err = sh.read{"sh", "-c", '"$@" 2>&1', "sh", phone_test, cwd = phone_test.cwd}
if not phone_out or not phone_out:find("tests passed", 1, true) then
  io.stderr:write(phone_out or phone_err or "", "\n")
  fail("the kit.termux test did not build or did not pass")
end

step("no platform is assumed when none is given")
if not pg_quiet("plan", "anyplat", "--template", "template.terminal.cpp", "--kit", "kit.cli") then
  fail("generation without an explicit platform")
end

step("generate an android workspace")
if not pg("new", "droid", "--template", "template.android.cpp", "--kit", "kit.opengl", "--platform", "android",
  "--param", "package_name=com.example.droid") then fail("generate droid") end
require_files("droid", {"build.lua", "sq/build/template.lua", "sq/build/kit_opengl.lua", "sq_app/src/main.cpp",
  "sq/build/app.lua", "sq_android/AndroidManifest.xml", "sq_android/res/values/strings.xml",
  "sq_android/res/drawable/ic_launcher_foreground.xml", "sq_android/res/mipmap-anydpi-v26/ic_launcher.xml",
  "sq_android/res/mipmap-hdpi/ic_launcher.png", "SQ-INF/manifest.json",
  "SQ-INF/files.json"})
local droid_left = any_file({"droid/sq_app", "droid/build.lua", "droid/sq"}, placeholder)
if droid_left then fail("unsubstituted placeholder in the android workspace: " .. droid_left) end
-- kit.opengl 1.0.0 is thin: it chooses squared's gles backend and brings
-- no header of its own.
if sh.exists(at("droid/sq_kit/include/opengl/gl.hpp")) then fail("kit.opengl still writes sq::gl's header") end
if not has("droid/sq/build/kit_opengl.lua", 'graphics = "gles"') then fail("kit.opengl does not choose gles") end
if not has("droid/sq_android/AndroidManifest.xml", 'package="com.example.droid"') then fail("package name did not substitute") end
-- app_label's default_from is project_name, an engine built-in: declared
-- defaults are applied after the built-ins.
if not has("droid/sq_android/res/values/strings.xml", '<string name="app_name">droid</string>') then
  fail("default_from did not resolve against a built-in")
end

step("the icon survived as a binary payload")
-- §2.8.8: substitution into a PNG would corrupt it unnoticed.
if not sh.run{"cmp", "-s", at("droid/sq_android/res/mipmap-hdpi/ic_launcher.png"),
  root .. "/resources/templates/template.android.cpp/tree/sq_android/res/mipmap-hdpi/ic_launcher.png"} then
  fail("the launcher icon was altered in transit")
end

step("what is in sq_app and sq_android is the user's")
local plan_text = sh.read{sqpg, "plan", "droid2", "--template", "template.android.cpp", "--kit", "kit.opengl",
  "--platform", "android", "--param", "package_name=com.example.droid", "--json", cwd = scratch}
local plan = plan_text and json.decode(plan_text)
if not plan or type(plan.steps) ~= "table" then fail("plan --json") end
-- Nothing generator-owned may land in sq_app/ or sq_android/: both are yours.
for _, s in ipairs(plan.steps) do
  if s.ownership == "generated" and (s.path:match("^sq_app") or s.path:match("^sq_android")) then
    fail("ownership violation in the android plan: " .. s.path)
  end
end

step("android builds without a rendering kit")
if not pg_quiet("new", "bare", "--template", "template.android.cpp", "--platform", "android",
  "--param", "package_name=com.example.bare") then fail("generate without a kit") end
if sh.exists(at("bare/sq_kit")) then fail("sq_kit present without a rendering kit") end
if sh.exists(at("bare/sq/build/kit_opengl.lua")) then fail("kit build file present without the kit") end
-- How the app meets Android is squared's (1.76.0): no copy is seeded, and the
-- build takes squared's android/app/, which knows no renderer by name.
if sh.exists(at("bare/sq_android/entry.cpp")) then fail("the platform layer is seeded again: it is squared's") end
if not has("bare/sq/build/template.lua", '/android/app/*.cpp') then fail("the build does not take squared's platform layer") end
local layer = sh.slurp(root .. "/resources/.squared/packages/package.squared-core/tree/squared/android/app/entry.cpp") or ""
if not layer:find("\nimport sq.graphics;", 1, true) and not layer:match("^import sq%.graphics;") then
  fail("the platform layer does not use the renderer-agnostic context")
end

step("an android workspace with kit.vulkan")
if not pg_quiet("new", "vk", "--template", "template.android.cpp", "--kit", "kit.vulkan", "--platform", "android",
  "--param", "package_name=com.example.vk") then fail("generate with kit.vulkan") end
if not has("vk/sq/build/kit_vulkan.lua", 'graphics = "vulkan"') then fail("kit.vulkan does not choose vulkan") end
if sh.exists(at("vk/sq/build/kit_opengl.lua")) then fail("kit.opengl's build file came with kit.vulkan") end
if pg_quiet("plan", "both", "--template", "template.android.cpp", "--kit", "kit.opengl", "--kit", "kit.vulkan",
  "--platform", "android", "--param", "package_name=com.example.both") then fail("kit.opengl and kit.vulkan were both accepted") end

step("two renderers on a single-arity area are refused")
if pg_quiet("plan", "clash", "--template", "template.android.cpp", "--kit", "kit.opengl", "--kit", "kit.opengl",
  "--platform", "android", "--param", "package_name=com.example.clash") then fail("render.backend accepted two contributors") end

step("a terminal kit is refused on the android template")
if pg_quiet("plan", "wrong", "--template", "template.android.cpp", "--kit", "kit.cli",
  "--platform", "android", "--param", "package_name=com.example.wrong") then fail("kit.cli was accepted on template.android.cpp") end

step("an invalid application id is refused")
if pg_quiet("plan", "badid", "--template", "template.android.cpp", "--kit", "kit.opengl",
  "--platform", "android", "--param", "package_name=notapackage") then fail("an invalid java package was accepted") end

step("squared-tui: its templates, their package added for them, generate, build and test")
-- The package is not named: the default workflow adds it, and says so
-- (D-082); named, it is not added twice.
if not pg_out("plan", "tuibare", "--template", "template.sq_tui.cpp")
  :find("adding package.squared-tui, which template.sq_tui.cpp is written against", 1, true) then
  fail("template.sq_tui.cpp's package was not added")
end
if pg_out("plan", "tuinamed", "--template", "template.sq_tui.cpp", "--package", "package.squared-tui"):find("adding", 1, true) then
  fail("a named package was added again")
end
local squared_core = root .. "/resources/.squared/packages/package.squared-core/tree/squared"
for _, pair in ipairs{{"template.sq_tui.cpp", "walker"}, {"template.sq_tui.cpp.edu", "learner"}, {"template.tui_tool.cpp", "modal"}} do
  local t, n = pair[1], pair[2]
  if not pg_quiet("new", n, "--template", t) then fail("generate " .. t) end
  require_files(n, {"build.lua", "sq/build/template.lua", "sq/build/package_squared_tui.lua",
    "sq_pkg/squared_tui/module.cppm", "sq_app/src/main.cpp"})
  -- squared-core from the pinned checkout, as the workspace's own squared/
  -- (the template's escape hatch; on a phone, the installed SDK's).
  sh.run{"ln", "-s", squared_core, at(n .. "/squared")}
  for _, verb in ipairs{"build", "test"} do
    local log = at(n .. "/" .. verb .. ".log")
    local words = sqmake_in(n, verb == "test" and {"test"} or {})
    local run = {"sh", "-c", 'log=$1; shift; "$@" > "$log" 2>&1', "sh", log, words}
    run.cwd = words.cwd
    if not sh.run(run) then
      io.stderr:write(sh.read{"tail", "-20", log} or "", "\n")
      fail(verb .. " " .. t)
    end
  end
  if not sh.is_exec(at(n .. "/build/" .. n)) then fail(t .. ": no build/" .. n) end
end
if not has("walker/test.log", "board: all assertions passed") then fail("template.sq_tui.cpp's board test did not run") end
if not has("modal/test.log", "command_test: ok") then fail("template.tui_tool.cpp's tests did not run") end
if not has("walker/README.md", "Packages: package.squared-tui") then fail("the workspace README does not list its package") end

cleanup()
print("\nsmoke: all checks passed")
