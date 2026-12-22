-- tools/release.lua: a squared-pg release, the same on the phone and on CI.
--
--   lua tools/release.lua check            everything CI checks, here      (sqmake check)
--   lua tools/release.lua source           the source tarball, built offline to prove it  (sqmake source)
--   lua tools/release.lua bundle           a binary bundle for this computer  (sqmake bundle)
--   lua tools/release.lua verify FILE      unpack a tarball somewhere clean and prove it works
--   lua tools/release.lua sums             dist/SHA256SUMS for the tarballs in dist/
--   lua tools/release.lua tag              tag main and push it: the release starts  (sqmake tag)
--   lua tools/release.lua status           where the release stands
--   lua tools/release.lua clean            remove dist/
--
--   --out=DIR      where tarballs go (dist/)
--   --version=V    the version (VERSION's)
--   --no-verify    source: skip building the tarball
--
-- release.yml runs `source`, `bundle` and `sums`, so a release made here
-- and one made by CI are the same tarballs. `tag` is how a release starts:
-- it tags only an up-to-date main whose VERSION is the tag's, after
-- `check`, then pushes the tag when you say yes. CI drafts the release;
-- nothing is public until the draft is published.
--
-- The source tarball is the primary artifact: on the phone sqpg is built
-- from it (sqterm's pkg recipe), with no network, in about a minute. A
-- bundle is for Linux computers: unpack it and run ./sqpg, which finds its
-- resources beside itself. No bundle is made for Android: it would link one
-- installation's libc++ and break at the next upgrade.
--
-- Uses $TMPDIR, never /tmp (the phone has none), and $SQMAKE, else sqmake.

package.path = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/lib/?.lua;" .. package.path
local sh = require("sh")

local root = sh.root
local opts, words = {out = root .. "/dist"}, {}
for _, a in ipairs(arg) do
  local k, v = a:match("^%-%-([%w-]+)=(.*)$")
  if k == "out" then opts.out = v
  elseif k == "version" then opts.version = v
  elseif a == "--no-verify" then opts.no_verify = true
  elseif a == "-h" or a == "--help" then words = {"help"} break
  elseif a:match("^%-") then sh.die("unknown option " .. a .. "; try --help", 2)
  else words[#words + 1] = a end
end
local command = words[1] or "help"
if command == "help" then print(sh.usage(arg[0])) os.exit(0) end

local sqmake = os.getenv("SQMAKE") or "sqmake"

--- sqmake run from `dir`, by cd rather than -C: the build file reads $PWD
--- for where its source is (test_cli runs build/sqpg there), and -C
--- leaves $PWD where the caller was. A source tarball unpacked elsewhere
--- then tested the wrong tree's sqpg.
local function sqmake_in(dir, env, ...) return {cwd = dir, env, sqmake, ...} end
local lua = arg[-1] or "lua"
local version = opts.version or (sh.slurp(root .. "/VERSION") or ""):match("^%s*(.-)%s*$")
if version == "" then sh.die("no VERSION") end
local tag = "v" .. version

local function must(words, what) if not sh.run(words) then sh.die(what) end end
local function git(...) return {"git", "-C", root, ...} end
local function quiet(words) words.quiet = true return words end

--- $TMPDIR, made when unset (the phone has no /tmp).
local function tmpdir()
  local t = os.getenv("TMPDIR")
  if not t or t == "" then
    t = root .. "/.tmp"
    sh.run{"mkdir", "-p", t}
  end
  return t
end

--- A fresh folder under $TMPDIR, removed by the caller.
local function scratch()
  return sh.read{"mktemp", "-d", tmpdir() .. "/release.XXXXXX"} or sh.die("could not make a scratch folder")
end

--- linux-x86_64, linux-aarch64, android-aarch64: an Android binary will not
--- run on a Linux computer of the same machine, so the two are told apart.
local function platform()
  local os_name = (sh.read{"uname", "-s"} or "unknown"):lower()
  if sh.read{"uname", "-o"} == "Android" then os_name = "android" end
  local machine = sh.read{"uname", "-m"} or "unknown"
  machine = ({amd64 = "x86_64", arm64 = "aarch64"})[machine] or machine
  return os_name .. "-" .. machine
end

local function check()
  sh.step("version")
  must({lua, root .. "/tools/version_check.lua"}, "version drift")
  sh.step("hygiene")
  must({lua, root .. "/tools/hygiene.lua"}, "hygiene failed")
  sh.step("the vendored inputs are present")
  for _, f in ipairs{"third-party/lua-5.4.8/src/lua.h", "third-party/yyjson-0.12.0/src/yyjson.h",
                     "third-party/crypto-algorithms/sha256.c", "sqcart/v3/src/sq.cart.cppm",
                     "resources/templates", "LICENSE", "VERSION"} do
    if not sh.exists(root .. "/" .. f) then sh.die("missing: " .. f .. " (lua tools/bootstrap.lua)") end
  end
  sh.ok("offline build inputs complete")
  sh.step("build, test, smoke")
  local env = {"env", "TMPDIR=" .. tmpdir()}
  must(sqmake_in(root, env), "build failed")
  must(sqmake_in(root, env, "test"), "tests failed")
  must(sqmake_in(root, env, "smoke"), "smoke test failed")
  sh.ok("build clean")
  sh.step("sqcart, on its own")
  must(sqmake_in(root .. "/sqcart/v3", env, "test"), "sqcart's tests failed")
  sh.ok("sqcart clean")
end

--- Builds an unpacked source tree, offline, with its tests.
local function builds(dir)
  local env = {"env", "TMPDIR=" .. tmpdir()}
  return sh.run(sqmake_in(dir, env)) and sh.run(sqmake_in(dir, env, "test"))
end

--- The source tarball: this repository, sqcart/ and squared's four kinds,
--- each at its pin, by git archive (so nothing ignored or uncommitted goes
--- in), squared's as real folders under resources/, not links.
local function source()
  local name = "squared-pg-" .. version
  local tmp = scratch()
  local stage = tmp .. "/" .. name
  sh.run{"mkdir", "-p", stage .. "/sqcart", stage .. "/resources", opts.out}
  local squared = root .. "/resources/.squared"
  must({"sh", "-c", 'git -C "$1" archive --format=tar HEAD | tar -x -C "$2"', "sh", root, stage}, "git archive failed")
  must({"sh", "-c", 'git -C "$1" archive --format=tar HEAD | tar -x -C "$2"', "sh", root .. "/sqcart", stage .. "/sqcart"},
    "git archive of sqcart failed")
  must({"sh", "-c", 'git -C "$1" archive --format=tar HEAD templates kits packages assets | tar -x -C "$2"', "sh",
    squared, stage .. "/resources"}, "git archive of squared failed")
  local out = opts.out .. "/" .. name .. "-src.tar.gz"
  must({"sh", "-c", 'tar -C "$1" -cf - "$2" | gzip -9 > "$3"', "sh", tmp, name, out}, "could not write " .. out)
  sh.run{"rm", "-rf", tmp}
  sh.ok(out)
  return out
end

--- A binary bundle: sqpg and sqcart beside resources/ and lua/, as sqpg
--- looks for them, from this computer's build.
local function bundle()
  local plat = platform()
  if plat:match("^android") then
    sh.die("no bundle for Android: it would link this installation's libc++ and break at the next "
      .. "upgrade. The source tarball is the phone's: lua tools/release.lua source")
  end
  for _, f in ipairs{"build/sqpg", "build/sqcart3"} do
    if not sh.is_exec(root .. "/" .. f) then sh.die("no " .. f .. ": build first (OPT=-O2 sqmake)") end
  end
  local name = "squared-pg-" .. version .. "-" .. plat
  local tmp = scratch()
  local stage = tmp .. "/" .. name
  sh.run{"mkdir", "-p", stage .. "/resources", opts.out}
  sh.run{"cp", root .. "/build/sqpg", stage .. "/sqpg"}
  sh.run{"cp", root .. "/build/sqcart3", stage .. "/sqcart"}
  -- The generator's own resources, and squared's four kinds as folders.
  must({"cp", "-R", root .. "/resources/generator", root .. "/lua", stage .. "/"}, "could not copy resources")
  sh.run{"mv", stage .. "/generator", stage .. "/resources/generator"}
  must({"sh", "-c", 'git -C "$1" archive --format=tar HEAD templates kits packages assets | tar -x -C "$2"', "sh",
    root .. "/resources/.squared", stage .. "/resources"}, "git archive of squared failed")
  for _, f in ipairs{"LICENSE", "README.md", "BUILDING.md"} do sh.run{"cp", root .. "/" .. f, stage .. "/"} end
  sh.write(stage .. "/VERSION", version .. "\n")
  -- Proved from the bundle before it ships, not after.
  if not (sh.run{"./sqpg", "list", cwd = stage, quiet = true} and sh.run{"./sqpg", "describe", cwd = stage, quiet = true}) then
    sh.run{"rm", "-rf", tmp}
    sh.die("the bundled sqpg cannot find its resources")
  end
  local out = opts.out .. "/" .. name .. ".tar.gz"
  must({"tar", "czf", out, "-C", tmp, name}, "could not write " .. out)
  sh.run{"rm", "-rf", tmp}
  sh.ok(out)
  return out
end

--- Unpacks a tarball somewhere clean: a bundle is run, a source tree built.
local function verify(file)
  if not file or not sh.exists(file) then sh.die("no such tarball: " .. tostring(file)) end
  sh.step("verifying " .. file:match("[^/]*$"))
  local tmp = scratch()
  if not sh.run{"tar", "xzf", file, "-C", tmp} then sh.run{"rm", "-rf", tmp} sh.die("could not unpack") end
  local dir = sh.lines{"find", tmp, "-mindepth", "1", "-maxdepth", "1", "-type", "d"}[1]
  local ok, what
  if not dir then
    ok, what = false, "the tarball holds no folder"
  elseif sh.is_exec(dir .. "/sqpg") then
    ok = sh.run{"./sqpg", "list", cwd = dir, quiet = true}
    what = ok and "the bundled sqpg runs and finds its resources" or "the bundled sqpg cannot find its resources"
  elseif sh.exists(dir .. "/build.lua") then
    ok = builds(dir)
    what = ok and "the source tarball builds offline and its tests pass" or "the source tarball does not build on its own"
  else
    ok, what = false, "not a squared-pg tarball"
  end
  sh.run{"rm", "-rf", tmp}
  if not ok then sh.die(what) end
  sh.ok(what)
end

local function sums()
  local files = sh.lines{"find", opts.out, "-maxdepth", "1", "-name", "*.tar.gz"}
  if #files == 0 then sh.die("no tarballs in " .. opts.out) end
  local names = {}
  for _, f in ipairs(files) do names[#names + 1] = f:match("[^/]*$") end
  table.sort(names)
  local text = sh.read{"sha256sum", names, cwd = opts.out} or sh.die("sha256sum failed")
  sh.write(opts.out .. "/SHA256SUMS", text .. "\n")
  print(text)
end

--- Tags main and pushes it, after making sure the tag lands where it should:
--- on main, as origin has it, clean, with this VERSION, checked.
local function tag_release()
  sh.step("where the tag would go")
  local branch = sh.read(git("rev-parse", "--abbrev-ref", "HEAD"))
  if branch ~= "main" then
    sh.die("on " .. (branch == "HEAD" and "no branch" or branch) .. ", not main: git checkout main && git pull")
  end
  must(git("fetch", "--quiet", "origin", "main", "--tags"), "could not fetch origin")
  local here, there = sh.read(git("rev-parse", "HEAD")), sh.read(git("rev-parse", "origin/main"))
  if here ~= there then sh.die("main is not origin's main (" .. here:sub(1, 7) .. " here, " .. there:sub(1, 7) .. " there): git pull") end
  local changes = sh.lines(git("status", "--porcelain"))
  if #changes > 0 and #sh.lines(git("-c", "core.fileMode=false", "status", "--porcelain")) == 0 then
    -- Every file reads as executable on some phone storage, so git sees a
    -- mode change on each one that is not: no content has changed.
    sh.die("only file modes differ (this storage marks every file executable): "
      .. "git config core.fileMode false, then sqmake tag again")
  end
  if #changes > 0 then
    -- Name them: on a clone nobody edited, they are files a tool left that
    -- .gitignore should cover.
    for i = 1, math.min(#changes, 10) do sh.say("   %s", changes[i]) end
    if #changes > 10 then sh.say("   ... and %d more (git status --short)", #changes - 10) end
    sh.die("uncommitted changes: commit or stash them first")
  end
  if sh.run(quiet(git("rev-parse", "-q", "--verify", "refs/tags/" .. tag))) then
    sh.die(tag .. " already exists here (git show " .. tag .. "); it points at "
      .. (sh.read(git("rev-parse", "--short", tag .. "^{commit}")) or "?"))
  end
  if (sh.read(git("ls-remote", "--tags", "origin", "refs/tags/" .. tag)) or "") ~= "" then
    sh.die(tag .. " already exists on origin")
  end
  sh.ok("main at " .. here:sub(1, 7) .. ", as origin has it, VERSION " .. version)
  check()
  must(git("tag", "-a", tag, "-m", "squared-pg " .. version), "could not tag")
  sh.ok("tagged " .. tag)
  io.write("\n   Pushing " .. tag .. " starts the release, which drafts it on GitHub.\n   Push it now? [y/N] ")
  io.stdout:flush()
  local answer = io.read("l") or ""
  if not answer:match("^[yY]") then
    print("   Not pushed. When ready: git push origin " .. tag)
    return
  end
  must(git("push", "origin", tag), "push failed; the tag is still here: git push origin " .. tag)
  sh.ok("pushed " .. tag .. "; the release is running")
end

local function status()
  sh.say("   %-11s %s", "version", version)
  sh.say("   %-11s %s", "platform", platform())
  sh.say("   %-11s %s", "branch", sh.read(git("rev-parse", "--abbrev-ref", "HEAD")) or "?")
  sh.say("   %-11s %s", "commit", sh.read(git("rev-parse", "--short", "HEAD")) or "?")
  local changes = #sh.lines(git("status", "--porcelain"))
  sh.say("   %-11s %s", "tree", changes == 0 and "clean" or (changes .. " change(s), uncommitted"))
  local at = sh.read(git("rev-parse", "--short", tag .. "^{commit}"))
  sh.say("   %-11s %s", "tag", at and (tag .. " at " .. at) or (tag .. " not made"))
  for _, f in ipairs(sh.lines{"find", opts.out, "-maxdepth", "1", "-name", "*.tar.gz"}) do
    sh.say("   %-11s %s", "tarball", f:match("[^/]*$"))
  end
end

sh.step("squared-pg " .. version .. " (" .. command .. ")")
if command == "check" then
  check()
elseif command == "source" then
  local out = source()
  if not opts.no_verify then verify(out) end
elseif command == "bundle" then
  verify(bundle())
elseif command == "verify" then
  verify(words[2] or os.getenv("TARBALL"))
elseif command == "sums" then
  sums()
elseif command == "tag" then
  tag_release()
elseif command == "status" then
  status()
elseif command == "clean" then
  sh.run{"rm", "-rf", opts.out}
  sh.ok("removed " .. opts.out)
else
  sh.die("unknown command " .. command .. "; try --help", 2)
end
