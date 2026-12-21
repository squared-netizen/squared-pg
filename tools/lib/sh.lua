-- tools/lib/sh.lua: what squared-pg's tools need that standard Lua lacks.
--
--   local sh = dofile(arg[0]:match("^(.*)/[^/]*$") .. "/lib/sh.lua")
--   sh.root                      the repository, found from the script's path
--   sh.run{"git", "status"}      run a command; true when it exits 0
--   sh.read{"git", "rev-parse", "HEAD"}   its output, trimmed, or nil
--   sh.lines{"git", "ls-files"}  its output, line by line
--   sh.exists(path), sh.is_dir(path), sh.slurp(path), sh.write(path, text)
--   sh.say/ok/warn/die           output, coloured on a terminal
--
-- A command is a list of words, as in sqmake's `cmd`, never a string: each
-- word is quoted, so a space or a quote in a path is only a character. A
-- word that is a table is spread, so lists of flags can be passed whole.
-- Lua 5.4 (sqterm's `lua`, CI's `lua5.4`); nothing else.

local sh = {}

local function quote(word)
  word = tostring(word)
  if word:match("^[%w%-%./_=:+,@%%]+$") then return word end
  return "'" .. word:gsub("'", [['\'']]) .. "'"
end
sh.quote = quote

local function flatten(words, out)
  out = out or {}
  for _, w in ipairs(words) do
    if type(w) == "table" then flatten(w, out) else out[#out + 1] = w end
  end
  return out
end

--- The command line for a list of words, run from `words.cwd` when given.
function sh.line(words)
  local parts = {}
  for _, w in ipairs(flatten(words)) do parts[#parts + 1] = quote(w) end
  local line = table.concat(parts, " ")
  if words.cwd then line = "cd " .. quote(words.cwd) .. " && " .. line end
  if words.quiet then line = line .. " >/dev/null 2>&1" end
  return line
end

--- Runs a command, attached. True when it exited 0, and its status.
function sh.run(words)
  io.stdout:flush()
  local ok, _, status = os.execute(sh.line(words))
  return ok == true, status
end

--- A command's standard output, trailing newlines trimmed; nil when it
--- failed. `words.stderr = true` keeps its errors too.
function sh.read(words)
  local line = sh.line(words) .. (words.stderr and " 2>&1" or " 2>/dev/null")
  local p = io.popen(line)
  local text = p:read("a")
  local ok = p:close()
  if not ok then return nil, text end
  return (text:gsub("\n+$", ""))
end

--- A command's output, line by line (an empty table when it failed).
function sh.lines(words)
  local text = sh.read(words)
  local out = {}
  if text then
    for l in text:gmatch("[^\n]+") do out[#out + 1] = l end
  end
  return out
end

function sh.exists(path)
  return sh.run{"test", "-e", path} or sh.run{"test", "-L", path}
end

function sh.is_dir(path) return (sh.run{"test", "-d", path}) end
function sh.is_link(path) return (sh.run{"test", "-L", path}) end
function sh.is_exec(path) return (sh.run{"test", "-x", path}) end

--- A file's text, or nil.
function sh.slurp(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local text = f:read("a")
  f:close()
  return text
end

function sh.write(path, text)
  local f = assert(io.open(path, "wb"))
  f:write(text)
  f:close()
end

--- A file's first line that is not blank or a # comment, trimmed.
function sh.first_line(path)
  local text = sh.slurp(path)
  if not text then return nil end
  for l in text:gmatch("[^\n]+") do
    local t = l:match("^%s*(.-)%s*$")
    if t ~= "" and not t:match("^#") then return t end
  end
  return nil
end

-- The repository: this file is <root>/tools/lib/sh.lua.
do
  local here = debug.getinfo(1, "S").source:match("^@(.*)$") or ""
  local dir = here:match("^(.*)/tools/lib/[^/]*$")
  if not dir or dir == "" then dir = "." end
  sh.root = sh.read{"sh", "-c", 'cd "$1" && pwd', "sh", dir} or dir
end

-- Output. Colour only on a terminal, and never with NO_COLOR.
local colour = os.getenv("NO_COLOR") == nil and os.getenv("TERM") ~= "dumb"
  and sh.run{"test", "-t", "1"}
local function paint(code, text) return colour and ("\27[" .. code .. "m" .. text .. "\27[0m") or text end

function sh.step(text) print(paint("1;36", ":: " .. text)) end
function sh.say(...) print(string.format(...)) end
function sh.ok(text) print("   " .. paint("32", "ok") .. "  " .. text) end
function sh.warn(text) io.stderr:write("   " .. paint("33", "!!") .. "  " .. text .. "\n") end
function sh.die(text, status)
  io.stderr:write("   " .. paint("31", "xx") .. "  " .. text .. "\n")
  os.exit(status or 1)
end
sh.paint = paint

--- A script's header comment, for --help: its first lines that start
--- with "--".
function sh.usage(path)
  local out = {}
  for l in ((sh.slurp(path) or "") .. "\n"):gmatch("([^\n]*)\n") do
    local c = l:match("^%-%- ?(.*)$")
    if not c then break end
    out[#out + 1] = c
  end
  return table.concat(out, "\n")
end

return sh
