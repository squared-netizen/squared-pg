-- tools/clang_check.lua: clang-format and clang-tidy over squared-pg's own
-- C++ (app/ and engine/; never third-party/, sqcart/ or resources/).
--
--   lua tools/clang_check.lua          report                  (sqmake lint)
--   lua tools/clang_check.lua --fix    rewrite files in place  (sqmake format)
--
-- clang-tidy reads build/compile_commands.json, which sqmake writes on
-- every build: build first. $CLANG_FORMAT and $CLANG_TIDY name the tools,
-- else clang-format and clang-tidy on PATH.

package.path = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/lib/?.lua;" .. package.path
local sh = require("sh")
local json = require("json")

local fix = false
for _, a in ipairs(arg) do
  if a == "--fix" then fix = true
  elseif a == "-h" or a == "--help" then print(sh.usage(arg[0])) os.exit(0)
  else sh.die("unknown option " .. a .. "; try --help", 2) end
end

local root = sh.root
local format = os.getenv("CLANG_FORMAT") or "clang-format"
local tidy = os.getenv("CLANG_TIDY") or "clang-tidy"
for _, tool in ipairs{format, tidy} do
  if not sh.run{"sh", "-c", 'command -v "$0" >/dev/null', tool} then sh.die("no " .. tool .. " (pkg install llvm)", 2) end
end

local owned = {"app/", "engine/"}
local function is_owned(rel)
  for _, prefix in ipairs(owned) do
    if rel:sub(1, #prefix) == prefix then return true end
  end
  return false
end
local function is_cxx(rel) return rel:match("%.[ch]p?p?$") or rel:match("%.cc$") or rel:match("%.cxx$") or rel:match("%.hh$") or rel:match("%.cppm$") end

local files = {}
for _, rel in ipairs(sh.lines{"git", "-C", root, "ls-files"}) do
  if is_owned(rel) and is_cxx(rel) then files[#files + 1] = root .. "/" .. rel end
end
if #files == 0 then sh.die("no C++ sources found", 2) end

local failed = false
sh.step("clang-format, " .. #files .. " files")
if fix then
  failed = not sh.run{format, "-i", files}
else
  failed = not sh.run{format, "--dry-run", "--Werror", files}
end
if not failed then sh.ok(fix and "formatted" or "laid out as .clang-format says") end

sh.step("clang-tidy")
local db_path = root .. "/build/compile_commands.json"
local db = json.decode(sh.slurp(db_path) or "")
if type(db) ~= "table" then sh.die("no " .. db_path .. ": build first (sqmake)", 2) end
local units, seen = {}, {}
for _, entry in ipairs(db) do
  local file = entry.file or ""
  if not file:match("^/") then file = (entry.directory or root) .. "/" .. file end
  local rel = file:sub(#root + 2)
  if file:sub(1, #root + 1) == root .. "/" and is_owned(rel) and not rel:match("%.h") and not seen[rel] then
    seen[rel] = true
    units[#units + 1] = file
  end
end
for i, unit in ipairs(units) do
  print(string.format("[%d/%d] %s", i, #units, unit:sub(#root + 2)))
  local words = {tidy, "-p", root .. "/build", unit}
  if fix then words = {tidy, "-p", root .. "/build", "--fix", "--format-style=file", unit} end
  if not sh.run(words) then failed = true end
end

if failed then sh.die("clang checks failed") end
sh.ok("all clang checks passed")
