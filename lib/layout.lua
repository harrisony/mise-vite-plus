--- Install-directory layout shared by the install, satisfied and uninstall hooks.
---
--- Vite+ (1.x) treats a `vp` binary as owned by an external package manager when
--- the JavaScript CLI is bundled next to it (see `has_bundled_package` in
--- crates/vp_global_cli/src/self_setup.rs upstream):
---
---   <install>/bin/vp                          native CLI (vpx, vpr link to it)
---   <install>/bin/vp-install-lock.yaml        lockfile published with the binary
---   <install>/node_modules/vite-plus/         the matching JS CLI
---
--- In that layout `vp` runs from where mise installed it, never copies itself into
--- its data directory, and needs no `current` symlink. This is how Homebrew Core
--- packages Vite+. On Windows Vite+ always uses its managed layout, so there the
--- plugin installs only the binary and `vp` sets itself up on first run.

local M = {}

M.INSTALL_LOCKFILE = "vp-install-lock.yaml"
M.INSTALL_RECEIPT = "node_modules/.vp-install-complete"
M.SELF_SETUP_MARKER = ".vp-setup-complete"

--- Quotes a value for `sh -c`.
--- @param value string
--- @return string
function M.sh_quote(value)
    return "'" .. value:gsub("'", "'\\''") .. "'"
end

--- @param path string install directory
--- @return string
function M.bin_dir(path)
    local file = require("file")
    return file.join_path(path, "bin")
end

--- Whether the bundled JS CLI is present, with the receipt of its frozen install
--- when the release ships a lockfile (1.0.0 does not).
--- @param path string install directory
--- @return boolean
function M.has_bundled_package(path)
    local file = require("file")
    local package = file.join_path(path, "node_modules", "vite-plus")
    if not file.exists(file.join_path(package, "package.json")) then
        return false
    end
    if not file.exists(file.join_path(package, "dist", "bin.js")) then
        return false
    end
    local locked = file.exists(file.join_path(M.bin_dir(path), M.INSTALL_LOCKFILE))
    return not locked or file.exists(file.join_path(path, M.INSTALL_RECEIPT))
end

--- Reads a symlink's target, or nil when the path is not a symlink.
--- @param link string
--- @return string|nil
function M.readlink(link)
    local file = require("file")
    local cmd = require("cmd")
    local stat = file.stat(link)
    if not stat or not stat.is_symlink then
        return nil
    end
    local ok, target = pcall(cmd.exec, "readlink " .. M.sh_quote(link))
    if not ok then
        return nil
    end
    return (target:gsub("%s+$", ""))
end

--- Earlier versions of this plugin pointed ~/.vite-plus/current at a mise install
--- directory. Vite+ 1.x treats that link as a standalone install, which keeps it on
--- the legacy single-root layout. Remove the link when it points into `installs_dir`
--- (or exactly at `only_path`, if given). Anything else in ~/.vite-plus is user data
--- and is left alone.
--- @param installs_dir string|nil directory holding this plugin's installed versions
--- @param only_path string|nil remove only a link to this exact install
--- @return boolean removed
function M.remove_legacy_current_link(installs_dir, only_path)
    if RUNTIME.osType == "windows" then
        return false
    end
    local file = require("file")
    local home = os.getenv("HOME")
    if not home or home == "" then
        return false
    end
    local link = file.join_path(home, ".vite-plus", "current")
    local target = M.readlink(link)
    if not target then
        return false
    end
    local ours
    if only_path then
        ours = target == only_path
    else
        ours = installs_dir ~= nil and target:sub(1, #installs_dir + 1) == installs_dir .. "/"
    end
    if ours then
        file.remove(link)
        return true
    end
    return false
end

return M
