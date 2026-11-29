# mise-vite-plus

A [mise](https://mise.jdx.dev) plugin to install and manage [Vite+](https://viteplus.dev) — the Unified Toolchain for the Web.

## Install Globally

```bash
mise plugin install vite-plus https://github.com/markmals/mise-vite-plus
mise install vite-plus@latest
mise use -g vite-plus@latest
```

## Install Locally

```toml
[plugins]
vite-plus = "https://github.com/markmals/mise-vite-plus"

[tools]
vite-plus = "latest"
```

## Usage

Once installed, the `vp`, `vpx`, and `vpr` commands are available:

```bash
vp --version
vp create        # Scaffold a new project
vpx cowsay hello # Run a package binary
vpr build        # Run a project script
```

Pin a specific version in a project:

```bash
mise use vite-plus@1.8.0
```

List available versions:

```bash
mise ls-remote vite-plus
```

## What the plugin does

The plugin replicates the behavior of the official [Vite+ installer](https://vite.plus) as a native mise plugin:

1. **Available** — Fetches published versions from 1.0.0 onwards from the npm registry.
2. **PreInstall** — Resolves the platform-specific GitHub release archive and its SHA-256 from `vp-checksums.txt` (macOS/Linux/Windows, x64/arm64).
3. **PostInstall** — Moves `vp` and its `vp-install-lock.yaml` into `bin/`, creates `vpx`/`vpr` multicall symlinks, and runs Vite+'s own installer to put the matching JS CLI in `node_modules/` next to the binary. `vp` then runs from the mise install, with no second copy and no `current` symlink.
4. **EnvKeys** — Adds `<install-dir>/bin` to `PATH`, and sets `VP_SELF_SETUP_NO_MODIFY_PATH=1`, `VP_NODE_MANAGER=no` and `VP_PM_MANAGER=no`, so each folder gets the `vp`, Node.js and package manager its mise config selects and shell profiles are left alone.
5. **MiseInstallSatisfied** — Reports an install missing its JS CLI, so `mise install` repairs it.

If mise's shims are on `PATH` and no other `node` is, set a global Node.js (`mise use -g node@lts`). Otherwise mise's `node` shim fails in folders with no Node.js configured, and Vite+ cannot fall back to its own.

## Development

### Prerequisites

- [mise](https://mise.jdx.dev) — manages dev tools (Lua, stylua, actionlint, etc.)
- [hk](https://hk.jdx.dev) — linting and pre-commit hooks (installed via mise)

### Setup

```bash
mise install        # Install dev tools
hk install          # Set up pre-commit hooks
mise plugin link --force vite-plus .
```

### Tasks

```bash
mise run test       # Install vite-plus in an isolated mise and home, verify its behaviour
mise run lint       # Run all linters (stylua, lua-language-server, actionlint)
mise run lint-fix   # Auto-fix lint issues
mise run ci         # Run lint + test
```

### Debugging

```bash
MISE_DEBUG=1 mise install vite-plus@latest
```

## Files

| Path                               | Purpose                                         |
| ---------------------------------- | ----------------------------------------------- |
| `metadata.lua`                     | Plugin metadata (name, version, author)         |
| `hooks/available.lua`              | Fetches versions from npm registry              |
| `hooks/pre_install.lua`            | Returns platform-specific archive URL           |
| `hooks/post_install.lua`           | Binary setup, JS bootstrap, symlinks            |
| `hooks/env_keys.lua`               | Adds `bin/` to `PATH`, sets Vite+ setup options |
| `hooks/mise_install_satisfied.lua` | Detects installs missing their JS CLI           |
| `hooks/pre_uninstall.lua`          | Removes a stale `~/.vite-plus/current` link     |
| `lib/platform.lua`                 | Platform detection and URL helpers              |
| `lib/layout.lua`                   | Install layout shared by the hooks              |
| `mise-tasks/test`                  | Integration test script                         |
| `hk.pkl`                           | Linting and pre-commit hook config              |

## License

MIT
