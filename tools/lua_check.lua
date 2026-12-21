-- tools/lua_check.lua: squared-pg's own Lua (lua/ and tools/) compiles.
--
--   lua tools/lua_check.lua            every file loads   (part of sqmake lint)
--
-- Each file is compiled by this Lua, so a syntax error names its file and
-- line; nothing is run. Lua's own (third-party/) is not checked.

package.path = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/lib/?.lua;" .. package.path
local sh = require("sh")

if arg[1] == "-h" or arg[1] == "--help" then print(sh.usage(arg[0])) os.exit(0) end

local root = sh.root
local count, failed = 0, false
for _, rel in ipairs(sh.lines{"git", "-C", root, "ls-files", "--cached", "--others", "--exclude-standard", "lua", "tools"}) do
  if rel:match("%.lua$") then
    count = count + 1
    local ok, err = loadfile(root .. "/" .. rel)
    if not ok then
      sh.warn(err)
      failed = true
    end
  end
end
if failed then sh.die("Lua that does not compile") end
sh.ok(count .. " Lua files compile")
