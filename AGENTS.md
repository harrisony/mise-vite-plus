# Contributor Guidelines

This is a repository for a vfox-based Lua plugin for Mise to make installing Vite+ possible via Mise. The goal is for `vp` to behave the same however the user installs Vite+: the official installer script (https://vite.plus), Homebrew, or this plugin.

## Additional Documentation

Additional documentation for this project and its tools can be found in `./docs/*.md`:

- `docs/tool-plugin-development.md`: mise's tool plugin hooks and their `ctx` fields.
- `docs/plugin-lua-modules.md`: the Lua modules hooks can `require` (`http`, `file`, `cmd`, `checksum`, …).
- `docs/plugin-publishing.md`: how to test in an isolated mise and how to release.

These are copies of pages from https://mise.jdx.dev and can go out of date. When a hook or module does not behave as described, read the live page.

## How Vite+ expects to be packaged

Vite+ 1.x decides at startup who owns the `vp` binary (`crates/vp_global_cli/src/self_setup.rs` upstream):

- **Bundled.** `<prefix>/node_modules/vite-plus/{package.json,dist/bin.js}` exists next to `<prefix>/bin/vp`. `vp` runs from where it was installed and does only per-user setup (shims, shell profile, Node.js preference) on first run. Homebrew Core packages Vite+ this way. This plugin uses this layout.
- **Homebrew tap.** Detected from Homebrew's `INSTALL_RECEIPT.json`. This mode only applies to Homebrew.
- **Anything else.** On first run, `vp` copies itself into its data directory (`~/.local/share/vite-plus/<version>`) and points a `current` link at it. A second copy of `vp` is the bug this plugin exists to avoid.

Every `vp` command runs that check first, except `VP_DUMP_DIRS=1` and `VP_SELF_SETUP_SUPPORT_CHECK`. So `PostInstall` must not run `vp` against the install directory before `node_modules/vite-plus` exists. Doing so triggers the copy.

The plugin's install directory looks like this:

```text
<install>/
├── bin/
│   ├── vp                      # from vp-<target>.tar.gz on GitHub Releases
│   ├── vpx -> vp, vpr -> vp    # multicall aliases; vp reads argv[0]
│   ├── vp-install-lock.yaml    # published lockfile; vp reads it from beside itself
│   ├── sync-versions/, toolchain.json   # optional sidecars from the archive
├── package.json, pnpm-lock.yaml
└── node_modules/
    ├── vite-plus/              # the matching JS CLI
    └── .vp-install-complete    # receipt of the frozen install
```

`PostInstall` fills `node_modules` with Vite+'s own installer, not with `npm` or `pnpm` directly. It runs the official installer's handoff (`VP_SELF_SETUP_SHELL=sh vp`) against a throwaway `VP_HOME` whose `current` link points at the install directory. That makes it an in-place setup with Vite+'s pinned Node.js and pnpm, a frozen install of the lockfile, and the receipt. Afterwards it removes `bin/.vp-setup-complete`, so `vp` treats the install as externally owned.

Rules that follow from this:

- Do not create `~/.vite-plus/current` or any other `current` link. With one present, `vp` uses the legacy single-root layout.
- Do not run `vp env setup` or `vp install` during install. The first `vp` run does the user setup.
- Keep `VP_SELF_SETUP_NO_MODIFY_PATH=1` in `EnvKeys`. Without it, the first run puts Vite+'s shim directory first in the user's shell profile. Those shims link to the version that ran setup, so they override every folder's mise config.
- `EnvKeys` sets `VP_NODE_MANAGER=no` and `VP_PM_MANAGER=no` so that Vite+ prefers the Node.js and package manager mise provides.
- On Windows, Vite+ always uses its managed layout. The plugin installs only the binary there.
- Only 1.0.0 and later have GitHub release archives. Earlier versions are not supported.

## Upstream references

When Vite+ changes how it installs, check these first (in https://github.com/voidzero-dev/vite-plus, at the release tag):

- `packages/cli/install.sh`: the official installer. It downloads the binary and hands off to `vp`.
- `HomebrewFormula/vp.rb` and `rfcs/official-homebrew-tap.md`: the authors' own packaging for an outside package manager.
- `rfcs/directory-layout.md`: split (XDG) and single-root layouts, and the `VP_*` directory variables.
- `crates/vp_global_cli/src/self_setup.rs`, `crates/vp_setup/src/lockfile.rs`: ownership detection, in-place setup, lockfile and receipt checks.
- Homebrew Core's `Formula/v/vite-plus.rb`: the bundled layout, built from source.

## Testing

`mise run test` installs a fixed version in an isolated mise and an isolated HOME/XDG, then checks the layout. Mise's own isolation variables do not stop `vp` from writing to the user's home, so keep the HOME isolation. Run the test from outside the repository if mise reports the repository's `mise.toml` as untrusted.
