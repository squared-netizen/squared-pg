-- tools/docs_archive.lua: the documentation tree in one archive, to share.
--
--   lua tools/docs_archive.lua [DEST]      squared-pg-docs-<version>-<date>.zip in DEST ($HOME)
--   lua tools/docs_archive.lua --list      what would go in, writing nothing
--
-- A .zip when zip is installed, else a .tar.gz. Obsidian's workspace and
-- editor scratch files stay out, so two archives of the same docs match.
-- Made under $TMPDIR and moved into place, so a stopped run leaves no half
-- archive; a second one on the same day gets -2, -3, never overwrites.

package.path = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/lib/?.lua;" .. package.path
local sh = require("sh")

local dest, list_only
for _, a in ipairs(arg) do
  if a == "--list" then list_only = true
  elseif a == "-h" or a == "--help" then print(sh.usage(arg[0])) os.exit(0)
  elseif a:match("^%-") then sh.die("unknown option " .. a, 2)
  elseif dest then sh.die("only one destination", 2)
  else dest = a end
end
dest = dest or os.getenv("HOME") or sh.die("no destination and no $HOME", 2)

local root = sh.root
if not sh.is_dir(root .. "/docs") then sh.die("no docs/ under " .. root) end

local function skipped(rel)
  return rel:match("^docs/%.obsidian/") or rel:match("^docs/%.trash/") or rel:match("%.DS_Store$")
    or rel:match("%.swp$") or rel:match("%.tmp$") or rel:match("~$")
end
local files = {}
for _, f in ipairs(sh.lines{"find", "docs", "-type", "f", cwd = root}) do
  if not skipped(f) then files[#files + 1] = f end
end
table.sort(files)

local version = (sh.slurp(root .. "/VERSION") or "unversioned"):match("^%s*(.-)%s*$")
local zip = sh.run{"sh", "-c", "command -v zip >/dev/null"}
local ext = zip and ".zip" or ".tar.gz"
local base = "squared-pg-docs-" .. version .. "-" .. os.date("%Y-%m-%d")

if list_only then
  print("would archive as: " .. base .. ext .. "\n             to: " .. dest .. "\n")
  for _, f in ipairs(files) do print(f) end
  os.exit(0)
end

local tmp = os.getenv("TMPDIR")
if not tmp or tmp == "" then tmp = "/tmp" end
local scratch = sh.read{"mktemp", "-d", tmp .. "/squared-pg-docs.XXXXXX"} or sh.die("could not make a scratch folder")
local made = scratch .. "/" .. base .. ext
local list_file = scratch .. "/files"
sh.write(list_file, table.concat(files, "\n") .. "\n")
local ok
if zip then
  -- -X: no host-specific attributes, so the same docs give the same archive.
  ok = sh.run{"sh", "-c", 'zip -q -X "$0" -@ < "$1"', made, list_file, cwd = root}
else
  ok = sh.run{"tar", "czf", made, "-T", list_file, cwd = root}
end
if not ok then sh.run{"rm", "-rf", scratch} sh.die("could not make the archive") end

sh.run{"mkdir", "-p", dest}
local target, n = dest .. "/" .. base .. ext, 2
while sh.exists(target) do
  target = dest .. "/" .. base .. "-" .. n .. ext
  n = n + 1
end
local moved = sh.run{"mv", made, target}
sh.run{"rm", "-rf", scratch}
if not moved then sh.die("could not move it to " .. dest) end
print(target)
print("  " .. #files .. " files, " .. (sh.read{"du", "-h", target} or ""):match("^%S+"))
