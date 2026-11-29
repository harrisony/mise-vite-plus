--- Platform helpers for Vite+ release assets.
---
--- Since 1.0.0 every Vite+ release publishes native archives on GitHub Releases,
--- with a `vp-checksums.txt` and GitHub artifact attestations. These are the files
--- the official Homebrew tap installs (HomebrewFormula/vp.rb upstream):
---   vp-<target>.tar.gz  (macOS, Linux)
---   vp-<target>.zip     (Windows)
--- where target is a Rust target triple such as "aarch64-apple-darwin".

local M = {}

M.GITHUB_OWNER = "voidzero-dev"
M.GITHUB_REPO = "vite-plus"

--- Returns the Rust target triple for the platform mise is installing for.
--- @return string target e.g. "aarch64-apple-darwin", "x86_64-unknown-linux-musl"
function M.target()
    local arch
    if RUNTIME.archType == "arm64" then
        arch = "aarch64"
    elseif RUNTIME.archType == "amd64" then
        arch = "x86_64"
    else
        error("Unsupported architecture: " .. tostring(RUNTIME.archType))
    end

    local os_type = RUNTIME.osType
    if os_type == "darwin" then
        return arch .. "-apple-darwin"
    elseif os_type == "linux" then
        return arch .. "-unknown-linux-" .. (RUNTIME.envType or "gnu")
    elseif os_type == "windows" then
        return arch .. "-pc-windows-msvc"
    end
    error("Unsupported operating system: " .. tostring(os_type))
end

--- Returns the release asset name for the target platform.
--- @return string asset e.g. "vp-aarch64-apple-darwin.tar.gz"
function M.asset_name()
    local ext = RUNTIME.osType == "windows" and ".zip" or ".tar.gz"
    return "vp-" .. M.target() .. ext
end

--- Returns the download URL of a file in a release.
--- @param version string e.g. "1.8.0"
--- @param name string asset name
--- @return string url
function M.release_url(version, name)
    return "https://github.com/"
        .. M.GITHUB_OWNER
        .. "/"
        .. M.GITHUB_REPO
        .. "/releases/download/v"
        .. version
        .. "/"
        .. name
end

--- Returns the npm registry base URL, honouring NPM_CONFIG_REGISTRY as the
--- official installer does. Never ends with a slash.
--- @return string registry
function M.registry()
    local registry = os.getenv("NPM_CONFIG_REGISTRY") or os.getenv("npm_config_registry") or ""
    if registry == "" then
        registry = "https://registry.npmjs.org"
    end
    return (registry:gsub("/+$", ""))
end

--- Returns the binary filename for the target platform.
--- @return string binary_name "vp.exe" on Windows, "vp" otherwise
function M.binary_name()
    if RUNTIME.osType == "windows" then
        return "vp.exe"
    end
    return "vp"
end

return M
