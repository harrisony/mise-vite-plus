--- Returns download information for a specific Vite+ version.
--- Downloads the native archive from GitHub Releases, as the official Homebrew tap
--- does, verified against the SHA-256 in the release's vp-checksums.txt.
--- Mise downloads, verifies and extracts it.
--- Documentation: https://mise.jdx.dev/tool-plugin-development.html#preinstall-hook
--- @param ctx PreInstallCtx
--- @return PreInstallResult
function PLUGIN:PreInstall(ctx)
    local platform = require("platform")
    local http = require("http")
    local version = ctx.version
    local asset = platform.asset_name()

    local sums_url = platform.release_url(version, "vp-checksums.txt")
    local resp, err = http.try_get({ url = sums_url })
    if err ~= nil then
        error("Failed to fetch " .. sums_url .. ": " .. err)
    end
    if resp.status_code ~= 200 then
        error(
            "GitHub returned status "
                .. resp.status_code
                .. " for "
                .. sums_url
                .. ". Vite+ publishes release archives from 1.0.0 onwards."
        )
    end

    local sha256
    for line in resp.body:gmatch("[^\r\n]+") do
        local hash, name = line:match("^(%x+)%s+%*?(%S+)$")
        if name == asset then
            sha256 = hash:lower()
            break
        end
    end
    if not sha256 then
        error("vp-checksums.txt for Vite+ " .. version .. " has no entry for " .. asset)
    end

    return {
        version = version,
        url = platform.release_url(version, asset),
        sha256 = sha256,
        -- Vite+ releases carry a GitHub attestation, but mise verifies GitHub
        -- attestations only when MISE_GITHUB_TOKEN or GITHUB_TOKEN is set, and fails
        -- the install without one. The official Homebrew tap checks only the SHA-256.
        -- See https://mise.jdx.dev/tool-plugin-development.html#verify-downloads
        -- attestation = {
        --     github_owner = platform.GITHUB_OWNER,
        --     github_repo = platform.GITHUB_REPO,
        -- },
    }
end
