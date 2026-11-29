--- Lays out the extracted Vite+ archive the way Vite+ expects an external package
--- manager to install it, then prepares its JavaScript dependencies.
--- Documentation: https://mise.jdx.dev/tool-plugin-development.html#postinstall-hook
---
--- Safe to run twice: mise reruns it on an existing install when
--- MiseInstallSatisfied reports the dependencies missing.

local layout = require("layout")

--- Files in a release archive. They all belong next to the binary: `vp` reads
--- vp-install-lock.yaml, sync-versions/ and toolchain.json from its own directory.
local ARCHIVE_FILES = { "vp", "vp.exe", "vp-shim.exe", layout.INSTALL_LOCKFILE, "sync-versions", "toolchain.json" }

--- Moves the archive's files from the install root into bin/.
--- @param path string
--- @param bin_dir string
local function place_files(path, bin_dir)
    local file = require("file")
    for _, name in ipairs(ARCHIVE_FILES) do
        local src = file.join_path(path, name)
        local dest = file.join_path(bin_dir, name)
        if file.stat(src) then
            if file.stat(dest) then
                file.remove(dest, { recursive = true })
            end
            file.move(src, dest)
        end
    end
end

--- Creates the vpx and vpr multicall aliases. The binary picks its behaviour from argv[0].
--- @param bin_dir string
--- @param binary string
local function create_aliases(bin_dir, binary)
    local file = require("file")
    for _, alias in ipairs({ "vpx", "vpr" }) do
        if RUNTIME.osType == "windows" then
            local dest = file.join_path(bin_dir, alias .. ".exe")
            if not file.exists(dest) then
                os.execute('copy "' .. file.join_path(bin_dir, binary) .. '" "' .. dest .. '"')
            end
        else
            local dest = file.join_path(bin_dir, alias)
            if not file.stat(dest) then
                file.symlink(binary, dest)
            end
        end
    end
end

--- Installs the JS CLI next to the binary with Vite+'s own installer: its pinned
--- Node.js and pnpm, a frozen install of vp-install-lock.yaml, and its completion
--- receipt. Running the official installer's handoff (VP_SELF_SETUP_SHELL=sh)
--- against a throwaway VP_HOME whose `current` points at this install makes it an
--- in-place setup: dependencies land here, and the throwaway home takes the shims
--- and settings, so nothing in the user's own Vite+ directories changes.
--- @param path string
--- @param binary_path string
--- @param version string
local function prepare_bundled_package(path, binary_path, version)
    local file = require("file")
    local cmd = require("cmd")

    local base = RUNTIME.cacheDirPath
    if not base or base == "" then
        base = path
    end
    local staging = file.join_path(base, "setup-" .. version)
    if file.stat(staging) then
        file.remove(staging, { recursive = true })
    end
    file.mkdir(staging)
    file.symlink(path, file.join_path(staging, "current"))

    local command = "env -u VP_BIN_DIR -u VP_DATA_DIR -u VP_CACHE_DIR " .. layout.sh_quote(binary_path)
    local ok, err = pcall(cmd.exec, command, {
        cwd = path,
        env = {
            VP_HOME = staging,
            VP_SELF_SETUP_SHELL = "sh",
            VP_SELF_SETUP_NO_MODIFY_PATH = "1",
            CI = "1",
        },
        timeout = 900,
    })
    file.remove(staging, { recursive = true })
    if not ok then
        error("Vite+ failed to install its JS dependencies:\n" .. tostring(err))
    end

    -- In-place setup marks the binary as a standalone install. Remove the marker so
    -- `vp` treats this directory as owned by mise and runs its per-user setup
    -- (shims, Node.js preferences) on first use, as it does under Homebrew.
    local marker = file.join_path(layout.bin_dir(path), layout.SELF_SETUP_MARKER)
    if file.exists(marker) then
        file.remove(marker)
    end

    if not layout.has_bundled_package(path) then
        error("Vite+ setup finished without installing node_modules/vite-plus into " .. path)
    end
end

--- @param ctx PostInstallCtx
function PLUGIN:PostInstall(ctx)
    local platform = require("platform")
    local file = require("file")

    local sdkInfo = ctx.sdkInfo[PLUGIN.name]
    local path = sdkInfo.path
    local version = sdkInfo.version
    local binary = platform.binary_name()
    local is_windows = RUNTIME.osType == "windows"

    local bin_dir = layout.bin_dir(path)
    file.mkdir(bin_dir)
    place_files(path, bin_dir)

    local binary_path = file.join_path(bin_dir, binary)
    if not file.exists(binary_path) then
        error("Could not find " .. binary .. " in the extracted archive at " .. path)
    end
    if not is_windows then
        os.execute("chmod +x " .. layout.sh_quote(binary_path))
    end
    create_aliases(bin_dir, binary)

    -- Windows: Vite+ always deploys its managed layout from the binary on first run.
    if is_windows then
        return
    end

    -- Drop the ~/.vite-plus/current link that earlier versions of this plugin created.
    local installs_dir = path:match("^(.*)/[^/]+$")
    if layout.remove_legacy_current_link(installs_dir, nil) then
        print("Removed ~/.vite-plus/current, which an earlier version of this plugin created.")
    end

    if not layout.has_bundled_package(path) then
        prepare_bundled_package(path, binary_path, version)
    end
end
