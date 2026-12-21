-- tools/hygiene.lua: the cheap checks CI runs before anything builds.
--
--   lua tools/hygiene.lua      (or: sqmake hygiene)
--
-- Every tools/*.lua parses; every manifest.json and workflow.json is JSON;
-- no generated workspace was committed (a stray `sqpg new` in the
-- repository would ship someone's scratch project in the source tarball).
-- The version check is tools/version_check.lua, run beside this.

package.path = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/lib/?.lua;" .. package.path
local sh = require("sh")
local json = require("json")

if arg[1] == "-h" or arg[1] == "--help" then print(sh.usage(arg[0])) os.exit(0) end

local root = sh.root
local failed = false
local function bad(text)
  sh.warn(text)
  failed = true
end

-- The repository's own files, not the clones bootstrap puts inside it.
local tracked = sh.lines{"git", "-C", root, "ls-files"}

sh.step("Lua tools parse")
local count = 0
for _, file in ipairs(sh.lines{"find", root .. "/tools", "-name", "*.lua"}) do
  count = count + 1
  local ok, err = loadfile(file)
  if not ok then bad(err) end
end
sh.ok(count .. " files")

sh.step("manifests are JSON")
count = 0
local function each_json(files)
  for _, file in ipairs(files) do
    count = count + 1
    local _, err = json.decode(sh.slurp(file) or "")
    if err then bad(file:sub(#root + 2) .. ": " .. err) end
  end
end
for _, file in ipairs(tracked) do
  if file:match("manifest%.json$") or file:match("workflow%.json$") then each_json{root .. "/" .. file} end
end
-- squared's, when bootstrap has put it here.
if sh.is_dir(root .. "/resources/.squared") then
  each_json(sh.lines{"find", root .. "/resources/.squared", "-name", "manifest.json", "-not", "-path", "*/.git/*"})
end
sh.ok(count .. " files")

sh.step("no generated workspace is committed")
for _, file in ipairs(tracked) do
  -- A workspace's record, not the folder's name: resources/.squared is
  -- bootstrap's clone of squared, which shares the name.
  if file:match("%.squared/metadata%.json$") then bad("a generated workspace is committed: " .. file) end
end
if not failed then sh.ok("none") end

if failed then os.exit(1) end
