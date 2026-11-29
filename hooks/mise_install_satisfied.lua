--- Reports whether an installed Vite+ version is complete. An interrupted install,
--- or a removed node_modules, leaves the binary without its bundled JS CLI; Vite+
--- would then copy itself into its own data directory on first run. Returning false
--- makes mise rerun PostInstall on the existing install.
--- Documentation: https://mise.jdx.dev/tool-plugin-development.html#miseinstallsatisfied-hook
--- @param ctx MiseInstallSatisfiedCtx
--- @return MiseInstallSatisfiedResult
function PLUGIN:MiseInstallSatisfied(ctx)
    local file = require("file")
    local platform = require("platform")
    local layout = require("layout")

    if not file.exists(file.join_path(layout.bin_dir(ctx.path), platform.binary_name())) then
        return { satisfied = false, reason = "missing bin/" .. platform.binary_name() }
    end
    -- Windows installs carry only the binary; Vite+ manages the rest itself.
    if RUNTIME.osType ~= "windows" and not layout.has_bundled_package(ctx.path) then
        return { satisfied = false, reason = "missing node_modules/vite-plus or its install receipt" }
    end
    return { satisfied = true }
end
