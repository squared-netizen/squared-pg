-- tools/template_drift.lua: where a generated workspace's files have moved
-- on from the template and kits it was made from, and carrying those
-- changes back.
--
--   lua tools/template_drift.lua WORKSPACE           one line a file: same, DIFFERS, ...
--   lua tools/template_drift.lua WORKSPACE --diff    and each difference
--   lua tools/template_drift.lua WORKSPACE --port    write the changes into the template's files
--
--   --only PATH    just this file, as the workspace names it (more than once is fine)
--
-- The workspace's SQ-INF/files.json says where each file came from, and
-- SQ-INF/manifest.json the values it was made with. Each source is rendered
-- with those values before comparing, so "same" means what sqpg writes today
-- and DIFFERS is a real change, never a {{placeholder}}. Only files the
-- generator wrote are compared, from a template or kit in resources/.
--
-- --port merges the workspace's change into the source with git merge-file,
-- keeping its {{placeholders}}, and writes it only when the result renders
-- to the workspace's file exactly. A conflict, or a change on a placeholder's
-- line, leaves the file alone and says why. The template's git history is
-- the backup: review with git -C resources/.squared diff.

package.path = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/lib/?.lua;" .. package.path
local sh = require("sh")
local json = require("json")

local opt, only = {}, {}
local i = 1
while i <= #arg do
  local a = arg[i]
  if a == "--diff" then opt.diff = true
  elseif a == "--port" then opt.port = true
  elseif a == "--only" then only[arg[i + 1] or sh.die("--only needs a path", 2)] = true i = i + 1
  elseif a == "-h" or a == "--help" then print(sh.usage(arg[0])) os.exit(0)
  elseif a:match("^%-") then sh.die("unknown option " .. a .. "; try --help", 2)
  else opt.workspace = a end
  i = i + 1
end
if not opt.workspace then sh.die("which workspace? lua tools/template_drift.lua WORKSPACE", 2) end

local root = sh.root
local ws = sh.read{"sh", "-c", 'cd "$0" && pwd', opt.workspace} or sh.die(opt.workspace .. " is not a folder")
local manifest = json.decode(sh.slurp(ws .. "/SQ-INF/manifest.json") or "")
local files = json.decode(sh.slurp(ws .. "/SQ-INF/files.json") or "")
if type(manifest) ~= "table" or type(files) ~= "table" then
  sh.die(ws .. " has no SQ-INF/manifest.json and files.json: is it a generated workspace?")
end

-- The values it was made with: the recorded parameters (built-ins included).
local consumers = manifest.consumers or {}
local values = {}
for k, v in pairs((consumers.squared_pg or {}).parameters or {}) do
  if type(v) ~= "table" then values[k] = tostring(v) end
end
values.project_name = values.project_name or manifest.title

--- A source's text with every {{key}} it has a value for replaced.
local function render(text)
  return (text:gsub("{{([%w_]+)}}", function(k) return values[k] end))
end

--- The source a workspace file came from, or nil.
local function source_of(path, origin)
  for _, kind in ipairs{"templates", "kits", "packages"} do
    local f = root .. "/resources/" .. kind .. "/" .. origin .. "/tree/" .. path
    if sh.run{"test", "-f", f} then return f end
  end
  return nil
end

local function count_changes(a, b)
  return #sh.lines{"sh", "-c", 'diff "$0" "$1" | grep "^[<>]"', a, b}
end

local tmp = os.getenv("TMPDIR")
if not tmp or tmp == "" then tmp = "/tmp" end
local scratch = sh.read{"mktemp", "-d", tmp .. "/sqdrift.XXXXXX"} or sh.die("could not make a scratch folder")
local function at(name) return scratch .. "/" .. name end

print("workspace: " .. ws)
local paths = {}
for path, info in pairs(files) do
  if type(info) == "table" and info.class == "generated" and (next(only) == nil or only[path]) then paths[#paths + 1] = path end
end
table.sort(paths)

local ported, differs = 0, 0
for _, path in ipairs(paths) do
  local info = files[path]
  local src = source_of(path, info.origin or "")
  local mine = ws .. "/" .. path
  if not sh.run{"test", "-f", mine} then
    sh.say("  %-9s %s (gone from the workspace)", "gone", path)
  elseif not src then
    sh.say("  %-9s %s (no source in %s)", "unknown", path, info.origin or "?")
  else
    local source_text = sh.slurp(src)
    sh.write(at("rendered"), render(source_text))
    if sh.run{"cmp", "-s", at("rendered"), mine} then
      sh.say("  %-9s %s", "same", path)
    else
      differs = differs + 1
      sh.say("  %-9s %s (%d lines, from %s)", "DIFFERS", path, count_changes(at("rendered"), mine), info.origin)
      if opt.diff then
        local d = sh.read{"sh", "-c", 'diff -u --label "source/$2 (rendered)" --label "workspace/$2" "$0" "$1" | head -120 | sed "s/^/    /"',
          at("rendered"), mine, path}
        if d then print(d) end
      end
      if opt.port then
        local left = render(source_text):match("{{([%w_]+)}}")
        if left then
          sh.say("  %-9s %s (no value for {{%s}})", "skip", path, left)
        else
          sh.write(at("merged"), source_text)
          if not sh.run{"git", "merge-file", "-q", at("merged"), at("rendered"), mine} then
            sh.say("  %-9s %s (conflict: the workspace changed a line with a placeholder, or beside one)", "skip", path)
          else
            sh.write(at("check"), render(sh.slurp(at("merged"))))
            if not sh.run{"cmp", "-s", at("check"), mine} then
              sh.say("  %-9s %s (the merged source would not render to the workspace's file; left alone)", "skip", path)
            else
              sh.write(src, sh.slurp(at("merged")))
              sh.say("  %-9s %s -> %s", "ported", path, src:sub(#root + 2))
              ported = ported + 1
            end
          end
        end
      end
    end
  end
end
sh.run{"rm", "-rf", scratch}

if opt.port then
  print(string.format("== %d ported", ported))
  if ported > 0 then print("  review: git -C resources/.squared diff") end
elseif differs > 0 then
  print("== " .. differs .. " differ; --diff shows them, --port carries them back")
end
