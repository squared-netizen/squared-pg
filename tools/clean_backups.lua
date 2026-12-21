-- tools/clean_backups.lua: the dated backups squared's installers leave,
-- removed when the original is still there.
--
--   lua tools/clean_backups.lua DIR             what would go; removes nothing
--   lua tools/clean_backups.lua DIR --delete    remove them
--
-- Only files named exactly NAME.bak.YYYYMMDD-HHMMSS, the installers' pattern.
-- A backup whose original is gone is kept and reported: it may be the only
-- copy. .git is never entered, and $HOME, / and the app's own folders are
-- refused outright, so a mistyped DIR cannot sweep them.

package.path = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/lib/?.lua;" .. package.path
local sh = require("sh")

if arg[1] == "-h" or arg[1] == "--help" or not arg[1] then
  print(sh.usage(arg[0]))
  os.exit(arg[1] and 0 or 2)
end
local delete = arg[2] == "--delete"
if arg[2] and not delete then sh.die("the second word is --delete or nothing", 2) end

local dir = sh.read{"sh", "-c", 'cd "$0" && pwd', arg[1]} or sh.die(arg[1] .. " is not a folder")
local refused = {["/"] = true, [os.getenv("HOME") or "/"] = true, ["/data"] = true, ["/data/data"] = true}
if refused[dir] or dir:match("^/data/data/[^/]+$") or dir:match("^/data/data/[^/]+/files$") then
  sh.die("not running on " .. dir)
end

local stamp = "%.bak%.%d%d%d%d%d%d%d%d%-%d%d%d%d%d%d$"
local backups = sh.lines{"find", dir, "-name", ".git", "-prune", "-o", "-type", "f", "-name", "*.bak.*", "-print"}
table.sort(backups)
local redundant, orphaned = {}, 0
for _, b in ipairs(backups) do
  if b:match(stamp) then
    local original = b:gsub(stamp, "")
    if sh.exists(original) then
      redundant[#redundant + 1] = b
    else
      print("  keeping  " .. b:sub(#dir + 2) .. "  (no original: it may be the only copy)")
      orphaned = orphaned + 1
    end
  end
end

if #redundant == 0 then
  print("no backups to remove under " .. dir)
else
  for _, b in ipairs(redundant) do
    print("  " .. (delete and "removing" or "would remove") .. "  " .. b:sub(#dir + 2))
    if delete then os.remove(b) end
  end
  print(delete and ("removed " .. #redundant .. " backup(s)")
    or (#redundant .. " backup(s) would be removed. Run again with --delete to remove them."))
end
if orphaned > 0 then print(orphaned .. " backup(s) with no original kept") end
