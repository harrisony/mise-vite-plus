--- Cleans up before mise removes an installed Vite+ version.
--- Earlier versions of this plugin pointed ~/.vite-plus/current at the install
--- directory; remove that link when it points at the version being removed, so it
--- does not dangle. User data that Vite+ itself manages (Node.js runtimes,
--- settings, shims) is left alone: `vp implode` removes it.
--- Documentation: https://mise.jdx.dev/tool-plugin-development.html#preuninstall-hook
--- @param ctx PreUninstallCtx
function PLUGIN:PreUninstall(ctx)
    local layout = require("layout")
    layout.remove_legacy_current_link(nil, ctx.main.path)
end
