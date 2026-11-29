--- Configures environment variables for the installed Vite+ version.
--- Documentation: https://mise.jdx.dev/tool-plugin-development.html#envkeys-hook
---
--- mise owns PATH: each folder gets the vp its mise config selects. Vite+'s first
--- run would otherwise put its own shim directory first in the shell profile, with
--- shims linked to whichever version ran setup, so `vp` would ignore the folder's
--- version and break when that version is uninstalled. These variables apply only
--- while this tool is active, and only Vite+ reads them.
--- @param ctx EnvKeysCtx
--- @return EnvKey[]
function PLUGIN:EnvKeys(ctx)
    local file = require("file")

    return {
        {
            key = "PATH",
            value = file.join_path(ctx.path, "bin"),
        },
        -- First-run setup leaves shell profiles alone.
        {
            key = "VP_SELF_SETUP_NO_MODIFY_PATH",
            value = "1",
        },
        -- First-run setup answers the "manage Node.js and package managers?" prompt
        -- with system-first: Vite+ uses the node and package manager mise provides
        -- in a folder, and falls back to its managed versions where mise has none.
        -- `vp env on` changes this later.
        {
            key = "VP_NODE_MANAGER",
            value = "no",
        },
        {
            key = "VP_PM_MANAGER",
            value = "no",
        },
    }
end
