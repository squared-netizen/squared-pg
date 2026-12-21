-- tools/bootstrap.lua: assemble a squared-pg working tree from its sibling
-- repositories.
--
--   lua tools/bootstrap.lua            clone or update to the pinned revisions
--   lua tools/bootstrap.lua --check    what is present, and what is pinned
--   lua tools/bootstrap.lua --update   record the current checkouts as the pins
--   lua tools/bootstrap.lua --latest   move each to its default branch, and pin that
--
-- squared-pg is three repositories, assembled as:
--
--   sqcart/               sqcart, the cartridge library: code this build links
--   resources/.squared/   squared, the framework, hidden
--   resources/{templates,kits,packages,assets}  -> links into .squared/
--
-- so `resources/` reads as the resource directory (D-059).
--
-- SQCART_VERSION and SQUARED_VERSION pin each (D-063): one line, a semantic
-- version (the tag vX.Y.Z or X.Y.Z, never a range), a commit, a tag or a
-- branch. A published tag is never moved, so a version pin stays exact.
--
-- Each component sits on a branch `pin/<ref>` at the pinned commit, never
-- detached, so a commit made there belongs to a branch (D-062). A pin branch
-- that has moved on from its pin is left alone and reported: moving it would
-- lose that work. So is a component with uncommitted changes.
--
-- The network is used here and only here (§1.13). $SQCART_REMOTE and
-- $SQUARED_REMOTE override where each is cloned from.

package.path = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/lib/?.lua;" .. package.path
local sh = require("sh")

local mode = ({["--check"] = "check", ["--update"] = "update", ["--latest"] = "latest"})[arg[1] or ""]
  or (arg[1] == nil and "assemble")
if arg[1] == "-h" or arg[1] == "--help" then print(sh.usage(arg[0])) os.exit(0) end
if not mode then
  io.stderr:write("bootstrap: unknown option " .. arg[1] .. "\n")
  os.exit(2)
end

local root = sh.root
local components = {
  {name = "sqcart", dir = "sqcart", pin_file = "SQCART_VERSION",
   remote = os.getenv("SQCART_REMOTE") or "https://github.com/squared-netizen/sqcart.git"},
  {name = "squared", dir = "resources/.squared", pin_file = "SQUARED_VERSION",
   remote = os.getenv("SQUARED_REMOTE") or "https://github.com/squared-netizen/squared.git"},
}

local function path(rel) return root .. "/" .. rel end
local function git(dir, ...) return {"git", "-C", path(dir), ...} end
local function quiet(words) words.quiet = true return words end

--- The pin: the file's first line, or main for a file nobody filled in.
local function pinned(c) return sh.first_line(path(c.pin_file)) or "main" end

local function is_semver(pin) return pin:match("^%d+%.%d+%.%d+$") or pin:match("^%d+%.%d+%.%d+[-+][%w.-]+$") end

--- A pin as a ref git can check out: a version becomes its tag.
local function resolve(c, pin)
  if not is_semver(pin) then return pin end
  for _, tag in ipairs{"v" .. pin, pin} do
    if sh.run(quiet(git(c.dir, "rev-parse", "--verify", "-q", "refs/tags/" .. tag))) then return tag end
  end
  sh.die(c.dir .. " is pinned to version " .. pin .. ", but it has no tag v" .. pin .. " or " .. pin
    .. ". Tag the release there first, or pin to a commit.")
end

--- The branch a pin's checkout sits on; a full SHA is shortened to one a
--- person can type.
local function pin_branch(pin)
  if pin:match("^%x+$") and #pin == 40 then return "pin/" .. pin:sub(1, 7) end
  return "pin/" .. pin
end

local function dirty(c) return not sh.run(quiet(git(c.dir, "diff", "--quiet"))) end
local function is_repo(c) return sh.is_dir(path(c.dir) .. "/.git") or sh.exists(path(c.dir) .. "/.git") end
local function tag_at_head(c) return sh.read(git(c.dir, "describe", "--tags", "--exact-match", "HEAD")) end
local function short_head(c) return sh.read(git(c.dir, "rev-parse", "--short", "HEAD")) or "unknown" end

local function report(c)
  local pin = pinned(c)
  if not sh.exists(path(c.dir)) then
    sh.say("  %-10s %-11s pinned to %s", c.name, "absent", pin)
  elseif not is_repo(c) then
    -- A folder that is no checkout: overwriting it could lose work.
    sh.say("  %-10s NOT A REPO  %s exists but is not a git checkout", c.name, c.dir)
  else
    local note = dirty(c) and " (uncommitted changes)" or ""
    local branch = sh.read(git(c.dir, "rev-parse", "--abbrev-ref", "HEAD")) or "?"
    if branch == "HEAD" then
      branch = "DETACHED"
      note = note .. " (detached: commits here belong to no branch)"
    end
    sh.say("  %-10s %-11s %-22s pinned to %s%s", c.name, short_head(c), branch, pin, note)
  end
end

local function assemble(c)
  local pin = pinned(c)
  if sh.exists(path(c.dir)) and not is_repo(c) then
    sh.die(c.dir .. " exists and is not a git checkout. Not touching it: move it aside if it is stale.")
  end
  if not sh.exists(path(c.dir)) then
    sh.say("  cloning %s", c.name)
    if not sh.run{"git", "clone", "--quiet", c.remote, path(c.dir)} then sh.die("could not clone " .. c.remote) end
  end
  -- Fetch first: the pin may name a commit or tag this clone has not seen.
  sh.run(git(c.dir, "fetch", "--quiet", "--all", "--tags"))
  if dirty(c) then
    sh.say("  %-10s has uncommitted changes; leaving it alone", c.name)
    sh.say("             (pinned to %s; commit or stash to move it)", pin)
    return
  end
  local ref = resolve(c, pin)
  local branch = pin_branch(pin)
  local target = sh.read(git(c.dir, "rev-parse", "--verify", "-q", ref .. "^{commit}"))
  if not target then sh.die(c.name .. ": cannot resolve " .. ref .. " to a commit") end
  if sh.run(git(c.dir, "show-ref", "--verify", "--quiet", "refs/heads/" .. branch)) then
    local tip = sh.read(git(c.dir, "rev-parse", "refs/heads/" .. branch))
    sh.run(git(c.dir, "checkout", "--quiet", branch))
    if tip ~= target then
      -- Ahead, behind or apart: someone worked here. Moving it would lose that.
      sh.say("  %-10s on %s at %s, which is not the pinned %s", c.name, branch, short_head(c), target:sub(1, 7))
      sh.say("             Leaving it. Push or reconcile it, then run this again.")
      return
    end
  elseif not sh.run(git(c.dir, "checkout", "--quiet", "-b", branch, target)) then
    sh.die(c.name .. ": could not check out " .. branch)
  end
  sh.say("  %-10s -> %s on %s", c.name, pin, branch)
end

--- Links resources/<kind> to the squared clone's, beside generator/.
--- squared's kinds once sat under its own resources/: both are accepted, so
--- either repository can move first.
local function link()
  local inner
  if sh.is_dir(path("resources/.squared/templates")) then
    inner = ""
  elseif sh.is_dir(path("resources/.squared/resources/templates")) then
    inner = "resources/"
  else
    return
  end
  for _, kind in ipairs{"templates", "kits", "packages", "assets"} do
    local target = path("resources/" .. kind)
    if sh.exists(target) and not sh.is_link(target) then
      sh.say("  %-10s %s exists and is not a link; leaving it", kind, "resources/" .. kind)
    else
      sh.run{"ln", "-sfn", ".squared/" .. inner .. kind, target}
    end
  end
  sh.say("  linked     templates kits packages assets -> .squared/%s", inner)
end

--- Writes a pin: the tag at HEAD when there is one (kept readable), else
--- the commit.
local function record(c, allow_sha)
  local tag = tag_at_head(c)
  if tag then
    sh.write(path(c.pin_file), (tag:gsub("^v", "")) .. "\n")
    return true
  end
  if not allow_sha then return false end
  sh.write(path(c.pin_file), sh.read(git(c.dir, "rev-parse", "HEAD")) .. "\n")
  return true
end

if mode == "check" then
  print("squared-pg components:")
  for _, c in ipairs(components) do report(c) end
elseif mode == "assemble" then
  sh.say("bootstrap: assembling into %s", root)
  for _, c in ipairs(components) do assemble(c) end
  link()
  print("\nAssembled. Build with:\n\n  sqmake && sqmake test")
elseif mode == "update" then
  for _, c in ipairs(components) do
    if is_repo(c) then
      local old = sh.first_line(path(c.pin_file))
      if record(c, not (old and is_semver(old))) then
        sh.say("  %-10s pinned to %s", c.name, pinned(c))
      else
        -- A version pin is not quietly turned into a commit.
        sh.warn(string.format("%s is pinned to version %s but HEAD %s carries no tag. Not overwriting: "
          .. "tag the release, or write the commit into %s yourself.", c.name, old, short_head(c), c.pin_file))
      end
    end
  end
  print("\nCommit the version files: they record what this tree was tested against.")
elseif mode == "latest" then
  for _, c in ipairs(components) do
    if not is_repo(c) then
      sh.say("  %-10s absent; run without --latest first", c.name)
    elseif dirty(c) then
      sh.say("  %-10s uncommitted changes; leaving it alone", c.name)
    else
      sh.run(git(c.dir, "fetch", "--quiet", "--all", "--tags"))
      -- The remote's own default branch, not an assumed main.
      local head = sh.read(git(c.dir, "rev-parse", "--abbrev-ref", "origin/HEAD")) or "origin/main"
      local branch = head:gsub("^origin/", "")
      if not sh.run(quiet(git(c.dir, "checkout", "--quiet", branch))) then
        sh.run(git(c.dir, "checkout", "--quiet", "-B", branch, head))
      end
      sh.run(quiet(git(c.dir, "merge", "--quiet", "--ff-only", head)))
      record(c, true)
      sh.say("  %-10s -> %s (%s)", c.name, pinned(c), branch)
    end
  end
  -- Each onto a pin branch at its new pin, as a plain run leaves it.
  print("")
  for _, c in ipairs(components) do
    if is_repo(c) then assemble(c) end
  end
  link()
  print("\nPins updated. Commit the version files, and check the build:\n\n  sqmake && sqmake test")
end
