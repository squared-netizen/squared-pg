-- tools/sq_sync.lua: where the work in sqcart/ and resources/.squared
-- stands, and publishing it.
--
--   lua tools/sq_sync.lua                   both components: branch, pin, changes
--   lua tools/sq_sync.lua --name BRANCH     put detached work on a branch
--   lua tools/sq_sync.lua --land            push the branch, fast-forward main, push main
--   lua tools/sq_sync.lua --pin             write HEAD into squared-pg's pin file
--
--   --repo squared|sqcart|all    which (all)
--   --apply                      do it; without it, says what it would do
--
-- Never resets, never force-pushes, never drops a commit. A pin that is a
-- version or tag is not overwritten with a commit: tag the release, or edit
-- the pin yourself.

package.path = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/lib/?.lua;" .. package.path
local sh = require("sh")

local opt = {repo = "all"}
local i = 1
while i <= #arg do
  local a = arg[i]
  if a == "--repo" or a == "--name" then
    opt[a:sub(3)] = arg[i + 1] or sh.die(a .. " needs a value", 2)
    i = i + 1
  elseif a == "--land" then opt.land = true
  elseif a == "--pin" then opt.pin = true
  elseif a == "--apply" then opt.apply = true
  elseif a == "-h" or a == "--help" then print(sh.usage(arg[0])) os.exit(0)
  else sh.die("unknown option " .. a .. "; try --help", 2) end
  i = i + 1
end

local root = sh.root
local components = {
  {name = "squared", dir = root .. "/resources/.squared", pin = root .. "/SQUARED_VERSION"},
  {name = "sqcart", dir = root .. "/sqcart", pin = root .. "/SQCART_VERSION"},
}

print("squared-pg:  " .. root)
print(opt.apply and "mode:        APPLY" or "mode:        dry run (--apply to do it)")

local function git(c, ...) return {"git", "-C", c.dir, ...} end
local function act(words)
  if opt.apply then return sh.run(words) end
  print("  would run: " .. sh.line(words))
  return true
end

--- One component's state, or nil when it is absent or has no commits.
local function inspect(c)
  if not sh.read(git(c, "rev-parse", "--verify", "-q", "HEAD")) then return nil end
  local s = {head = sh.read(git(c, "rev-parse", "--short", "HEAD"))}
  s.branch = sh.read(git(c, "symbolic-ref", "-q", "--short", "HEAD"))
  s.dirty = (sh.read(git(c, "status", "--porcelain")) or "") ~= ""
  -- Detached, and on no branch at all: reachable only by its commit.
  s.orphan = not s.branch and (sh.read(git(c, "for-each-ref", "--contains", "HEAD", "--format=%(refname)", "refs/heads")) or "") == ""
  return s
end

local chosen = {}
for _, c in ipairs(components) do
  if opt.repo == "all" or opt.repo == c.name then chosen[#chosen + 1] = c end
end
if #chosen == 0 then sh.die("--repo is squared, sqcart or all", 2) end

print("\n== components")
local orphans = false
for _, c in ipairs(chosen) do
  local s = sh.is_dir(c.dir) and inspect(c)
  if not s then
    print("  " .. c.name .. ": not here, or no commits (lua tools/bootstrap.lua)")
  else
    print("  " .. c.name)
    print("    HEAD      " .. s.head)
    print("    branch    " .. (s.branch or "(detached)"))
    print("    pin       " .. (sh.first_line(c.pin) or "(no pin file)"))
    if s.dirty then print("    tree      UNCOMMITTED CHANGES") end
    if s.orphan then
      orphans = true
      sh.warn(c.name .. ": HEAD " .. s.head .. " is on no branch; name it first: --repo " .. c.name .. " --name BRANCH --apply")
    end
  end
end

if opt.name then
  print("\n== naming detached work")
  for _, c in ipairs(chosen) do
    local s = sh.is_dir(c.dir) and inspect(c)
    if s and s.branch then
      print("  " .. c.name .. ": already on " .. s.branch)
    elseif s then
      if sh.run(git(c, "show-ref", "--verify", "--quiet", "refs/heads/" .. opt.name)) then
        sh.die(c.name .. ": " .. opt.name .. " already exists")
      end
      act(git(c, "switch", "-c", opt.name))
    end
  end
end

if opt.land then
  print("\n== landing on main")
  for _, c in ipairs(chosen) do
    local s = sh.is_dir(c.dir) and inspect(c)
    if not s then
    elseif not s.branch then sh.warn(c.name .. ": detached; --name it first")
    elseif s.dirty then sh.warn(c.name .. ": uncommitted changes; commit first")
    else
      if s.branch ~= "main" then
        print("  " .. c.name .. ": pushing " .. s.branch .. ", then main fast-forwarded to it")
        -- --ff-only: if main has moved apart, that is for a person to settle.
        local ok = act(git(c, "push", "-u", "origin", s.branch)) and act(git(c, "fetch", "origin"))
          and act(git(c, "switch", "main")) and act(git(c, "merge", "--ff-only", s.branch))
        if not ok then sh.die(c.name .. ": could not land " .. s.branch) end
      end
      act(git(c, "push"))
    end
  end
end

if opt.pin then
  print("\n== pins")
  for _, c in ipairs(chosen) do
    local s = sh.is_dir(c.dir) and inspect(c)
    if s then
      local current = sh.first_line(c.pin) or ""
      local full = sh.read(git(c, "rev-parse", "HEAD"))
      print("  " .. c.name .. ": " .. current .. " -> " .. full)
      if current == full or current == s.head then
        print("    already pinned to HEAD")
      elseif current:match("^%x+$") and #current >= 7 and #current <= 40 then
        if opt.apply then sh.write(c.pin, full .. "\n") print("    written") else print("    would write " .. full) end
      else
        sh.warn(c.name .. ": pin '" .. current .. "' is a version or tag, not a commit; not overwriting it")
      end
    end
  end
end

print("\n== next")
if orphans then
  print("  Commits on no branch above: name them before anything else.")
elseif opt.pin and opt.apply then
  print("  Commit the pin in squared-pg: git add SQUARED_VERSION SQCART_VERSION && git commit")
else
  print("  --name BRANCH, --land, --pin; add --apply to do it.")
end
