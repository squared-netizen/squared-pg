-- tools/version_check.lua: the version has not drifted between the places
-- that hold a copy.
--
--   lua tools/version_check.lua      (or: sqmake check-version)
--
-- VERSION is the single source. Three other places carry a copy or a
-- constraint, and each fails quietly when it disagrees:
--
--   engine/src/engine.cpp            the #ifndef fallback, used when built by hand
--   resources/**/manifest.json       `engine.version`, the range the engine must meet
--   lua/workflows/**/workflow.json   `requires_engine`
--
-- A built build/sqpg is asked too: one built after VERSION changed that
-- still reports the old version means the build is not passing the define
-- (drift, a failure); one built before is only stale (rebuild it).

package.path = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/lib/?.lua;" .. package.path
local sh = require("sh")
local json = require("json")

if arg[1] == "-h" or arg[1] == "--help" then print(sh.usage(arg[0])) os.exit(0) end

local root = sh.root
local failed = false
local function note(text) print("  " .. text) end
local function bad(text)
  io.stderr:write("  " .. sh.paint("31", "FAIL") .. " " .. text .. "\n")
  failed = true
end

local version = (sh.slurp(root .. "/VERSION") or ""):match("^%s*(.-)%s*$")
if version == "" then sh.die("no VERSION file") end
note("VERSION            " .. version)

-- The numeric core is what a range is compared against.
local major, minor = version:match("^(%d+)%.(%d+)")

-- The compiled-in fallback.
local engine = sh.slurp(root .. "/engine/src/engine.cpp") or ""
local fallback = engine:match('\n#%s*define%s+SQUARED_PG_VERSION%s+"([^"]*)"')
if not fallback then
  bad("engine/src/engine.cpp has no SQUARED_PG_VERSION fallback")
elseif fallback ~= version then
  bad("engine.cpp fallback is " .. fallback .. ", VERSION is " .. version)
else
  note("engine.cpp         " .. fallback)
end

-- What a built binary reports.
local binary = root .. "/build/sqpg"
if sh.is_exec(binary) then
  local first = sh.read{binary, "describe"} or ""
  local reported = first:match("^%S+%s+(%S+)") or "?"
  if reported == version then
    note("build/sqpg         " .. reported)
  elseif sh.read{"find", binary, "-newer", root .. "/VERSION"} ~= "" then
    bad("build/sqpg reports " .. reported .. " but was built after VERSION changed")
    note("  its build is not passing -DSQUARED_PG_VERSION")
  else
    print("  " .. sh.paint("33", "stale") .. " build/sqpg reports " .. reported .. "; rebuild it")
  end
end

-- Engine ranges. Not a full range evaluation (the engine does that, and is
-- tested): this catches the usual drift, a range naming a major.minor the
-- version has moved past.
local function check(kind, field, get)
  local files = sh.lines{"find", root .. "/" .. kind[1], "-name", kind[2], cwd = root}
  table.sort(files)
  for _, file in ipairs(files) do
    local data, err = json.decode(sh.slurp(file) or "")
    local name = file:sub(#root + 2)
    if not data then
      bad(name .. ": not JSON (" .. err .. ")")
    else
      local range = get(data)
      if type(range) == "string" and range ~= "" and not range:find(major .. "." .. minor, 1, true) then
        bad(name .. " " .. field .. " '" .. range .. "' does not mention " .. major .. "." .. minor)
      end
    end
  end
end

check({"resources", "manifest.json"}, "engine range", function(m)
  return type(m.engine) == "table" and m.engine.version or nil
end)
check({"lua/workflows", "workflow.json"}, "requires_engine", function(w) return w.requires_engine end)

if failed then
  io.stderr:write("\n  Fix VERSION, or the file that disagrees with it.\n")
  os.exit(1)
end
print("  " .. sh.paint("32", "ok") .. "   version is consistent")
