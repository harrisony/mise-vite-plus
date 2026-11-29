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

The plugin installs Vite+ the way Vite+ expects an external package manager to,
so `vp` behaves as it does after the official installer or Homebrew:

1. **Available** lists Vite+ releases from 1.0.0 onwards from the npm registry, with release dates.
2. **PreInstall** downloads the native archive (`vp-<target>.tar.gz`, or `.zip` on Windows) from GitHub Releases. It is verified against the release's `vp-checksums.txt`. This is the same file the official Homebrew tap installs.
3. **PostInstall** puts `vp`, `vp-install-lock.yaml` and the archive's sidecar files in `bin/` and adds the `vpx` and `vpr` aliases. It then runs Vite+'s own installer to put the matching JS CLI in `node_modules/` next to the binary. That installer uses its pinned Node.js and pnpm and a frozen install of the lockfile.
4. **EnvKeys** adds `<install-dir>/bin` to `PATH`.
5. **MiseInstallSatisfied** reports an install whose `node_modules/` is missing, and mise repairs it on the next `mise install`.

With the JS CLI next to the binary, `vp` runs from mise's install directory.
It never copies itself into its data directory and needs no `current` link.

### First run, and each folder

mise owns `PATH`, so in each folder you get the `vp` that folder's mise config
selects. `EnvKeys` sets three variables, which only Vite+ reads:

- `VP_SELF_SETUP_NO_MODIFY_PATH=1`: the first `vp` command still does Vite+'s per-user setup, but leaves your shell profiles alone. If Vite+ put its own shim directory first in your profile, every folder would get the version that ran setup.
- `VP_NODE_MANAGER=no` and `VP_PM_MANAGER=no`: Vite+ uses the Node.js and package manager mise provides in a folder, and falls back to its own managed versions where mise has none. Run `vp env on` to prefer Vite+'s managed versions instead.

Use `mise activate` (PATH mode). In shims mode, mise's `node` shim is on `PATH`
in every folder and fails where no Node.js is configured, so Vite+ cannot fall
back to its own. Set a global Node.js (`mise use -g node@lts`) if you use shims.

You do not need `node_modules/.bin` on `PATH`. `vp` already hands project commands
to the project's own `vite-plus`, and that directory's `vp` would shadow this one.

`vp implode` removes Vite+'s own user data (runtimes, settings, shims).
`mise uninstall` removes only the install.

#### If Vite+ already edited your shell profile

Plugin commit `1d58d54` did not set these variables. If you ran `vp` with it, your
shell profiles source `~/.config/vite-plus/env`, which puts
`~/.local/share/vite-plus/bin` ahead of mise. Delete the
`. "$HOME/.config/vite-plus/env"` line from `~/.zshrc`, `~/.zshenv`, `~/.profile`
and similar files. Then open a new shell.

### Windows

Vite+ always uses its managed layout on Windows. The plugin installs the binary,
and on first run `vp` sets itself up in its own directories.

### Download verification

Vite+ releases also carry a GitHub attestation. mise can verify it, but only
with `MISE_GITHUB_TOKEN` or `GITHUB_TOKEN` set, and without one the install
fails. It is commented out in `hooks/pre_install.lua`. Uncomment the
`attestation` table to require it.

### Upgrading from plugin 1.x

Earlier versions of this plugin pointed `~/.vite-plus/current` at a mise install.
Installing any version now removes that link, and only when it points into
mise's installs. Uninstalling a version removes the link if it points at that
version. The rest of `~/.vite-plus` is left alone.

Versions before 1.0.0 are no longer offered. They were published only on npm,
without release archives.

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
mise run test       # Install vite-plus in an isolated mise and home, check its layout
mise run lint       # Run all linters (stylua, lua-language-server, actionlint)
mise run lint-fix   # Auto-fix lint issues
mise run ci         # Run lint + test
```

### Debugging

```bash
MISE_DEBUG=1 mise install vite-plus@latest
```

## Files

| Path                               | Purpose                                                         |
| ---------------------------------- | --------------------------------------------------------------- |
| `metadata.lua`                     | Plugin metadata (name, version, author)                         |
| `hooks/available.lua`              | Lists 1.x+ versions from the npm registry                       |
| `hooks/pre_install.lua`            | Returns the GitHub release archive and its SHA-256              |
| `hooks/post_install.lua`           | Lays out `bin/`, installs the bundled JS CLI                    |
| `hooks/env_keys.lua`               | Adds `bin/` to `PATH`                                           |
| `hooks/mise_install_satisfied.lua` | Reports installs missing their JS CLI                           |
| `hooks/pre_uninstall.lua`          | Removes a `~/.vite-plus/current` link left by plugin 1.x        |
| `lib/platform.lua`                 | Target triples, release URLs, npm registry                      |
| `lib/layout.lua`                   | Install layout shared by the hooks                              |
| `mise-tasks/test`                  | Integration test in an isolated mise and home                   |
| `hk.pkl`                           | Linting and pre-commit hook config                              |

## License

MIT
