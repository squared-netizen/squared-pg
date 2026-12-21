-- tools/ci_toolchain.lua: clang and libc++ for CI, as the build needs them.
--
--   lua tools/ci_toolchain.lua BINDIR
--
-- Installs clang, lld and libc++ $LLVM (default 23: what sqterm's packages
-- carry) from apt.llvm.org on Ubuntu, and writes two wrappers into BINDIR,
-- `clang++` and `clang`, that build and link against that libc++; then
-- sqmake, bootstrapped from its source with them (BINDIR/sqmake; $SQMAKE_REF
-- a branch or tag, else its main). Put BINDIR first on PATH and pass
-- CXX=BINDIR/clang++: the engine, sq.cart and the projects `sqmake smoke`
-- generates then all use one standard library, as on the phone.
--
-- CI only: the network is used here, once, before anything builds.

package.path = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/lib/?.lua;" .. package.path
local sh = require("sh")

if arg[1] == "-h" or arg[1] == "--help" then print(sh.usage(arg[0])) os.exit(0) end
local bin = arg[1] or sh.die("usage: lua tools/ci_toolchain.lua BINDIR", 2)
if not bin:match("^/") then bin = sh.read{"pwd"} .. "/" .. bin end
local llvm = os.getenv("LLVM") or "23"
sh.run{"mkdir", "-p", bin}

local function must(words, what)
  if not sh.run(words) then sh.die(what) end
end

if sh.read{"uname", "-s"} ~= "Linux" then sh.die("no recipe for " .. (sh.read{"uname", "-s"} or "this system")) end

local codename = (sh.slurp("/etc/os-release") or ""):match("\nVERSION_CODENAME=\"?([%w-]+)") or sh.die("no VERSION_CODENAME in /etc/os-release")
must({"sh", "-c", "curl -fsSL https://apt.llvm.org/llvm-snapshot.gpg.key | sudo tee /etc/apt/trusted.gpg.d/apt.llvm.org.asc >/dev/null"},
  "could not fetch apt.llvm.org's key")
must({"sh", "-c", 'echo "$1" | sudo tee /etc/apt/sources.list.d/llvm.list >/dev/null', "sh",
  "deb http://apt.llvm.org/" .. codename .. "/ llvm-toolchain-" .. codename .. "-" .. llvm .. " main"},
  "could not add apt.llvm.org")
must({"sudo", "apt-get", "update", "-q"}, "apt-get update failed")
must({"sudo", "apt-get", "install", "--yes", "--no-install-recommends",
  "clang-" .. llvm, "lld-" .. llvm, "libc++-" .. llvm .. "-dev", "libc++abi-" .. llvm .. "-dev"},
  "could not install clang " .. llvm)

local prefix = "/usr/lib/llvm-" .. llvm
sh.write(bin .. "/clang++", "#!/bin/sh\nexec " .. prefix .. "/bin/clang++ -stdlib=libc++ -fuse-ld=lld \"$@\"\n")
sh.write(bin .. "/clang", "#!/bin/sh\nexec " .. prefix .. "/bin/clang \"$@\"\n")
sh.run{"chmod", "+x", bin .. "/clang++", bin .. "/clang"}

print((sh.read{bin .. "/clang++", "--version"} or ""):match("^[^\n]*"))
local manifest = sh.read{bin .. "/clang++", "-print-library-module-manifest-path"} or ""
print("std module manifest: " .. manifest)
if manifest == "" or not sh.exists(manifest) then sh.die("this libc++ has no std module") end

-- sqmake, from its source, with these wrappers.
if not sh.is_exec(bin .. "/sqmake") then
  local src = bin .. "/sqmake-src"
  sh.run{"rm", "-rf", src}
  local ref = os.getenv("SQMAKE_REF")
  must({"git", "clone", "--quiet", "--depth", "1", ref and {"--branch", ref} or {},
    "https://github.com/squared-netizen/sqmake", src}, "could not clone sqmake")
  must({"env", "CXX=" .. bin .. "/clang++", "CC=" .. bin .. "/clang", "sh", "tools/bootstrap.sh", cwd = src},
    "could not build sqmake")
  sh.run{"ln", "-sf", src .. "/build/sqmake", bin .. "/sqmake"}
end
sh.run{bin .. "/sqmake", "--version"}
