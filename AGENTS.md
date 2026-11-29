# Contributor Guidelines

This is a repository for a vfox-based Lua plugin for Mise to make installing Vite+ possible via Mise. The goal is to replicate the official Vite+ installer script (https://vite.plus) as a native Mise plugin so the behavior matches regardless of how the user installs Vite+.

## Additional Documentation

Additional documentation for this project and its tools can be found in `./docs/*.md`.

mise's plugin documentation, on its site:

- [Tool plugin development](https://mise.jdx.dev/tool-plugin-development.html): hooks and their `ctx` fields.
- [Plugin Lua modules](https://mise.jdx.dev/plugin-lua-modules.html): the modules hooks can `require` (`http`, `file`, `cmd`, `checksum`, …).
- [Publishing plugins](https://mise.jdx.dev/plugin-publishing.html): testing in an isolated mise, and releasing.

## Homebrew Formula

I've done something similar to this wit Homebrew as well (https://github.com/markmals/homebrew-tap), which you can see the full formula below:

```ruby
class VitePlus < Formula
  desc "Unified Toolchain for the Web"
  homepage "https://viteplus.dev"
  license "MIT"
  depends_on :macos

  if Hardware::CPU.arm?
    url "https://registry.npmjs.org/@voidzero-dev/vite-plus-cli-darwin-arm64/-/vite-plus-cli-darwin-arm64-0.1.15.tgz"
    sha256 "d91c4aceb9f06a6b13b21bef225b779dffcf1e3fc7467ec04d33fe4fab32d9a3"
  else
    url "https://registry.npmjs.org/@voidzero-dev/vite-plus-cli-darwin-x64/-/vite-plus-cli-darwin-x64-0.1.15.tgz"
    sha256 "c52becbbfdd668035d53709ef476459faa2c54efda82af2e1ea83e575357f77b"
  end

  def install
    # Install binary into libexec/bin/ so it sits inside a version directory
    # that mirrors the structure the install script creates (~/.vite-plus/<ver>/)
    (libexec/"bin").install Dir["**/vp"].first => "vp"

    # Create wrapper package.json so `vp install` can pull down the JS CLI
    # (needed for commands like migrate/create that delegate to JS)
    (libexec/"package.json").write <<~JSON
      {
        "name": "vp-global",
        "version": "#{version}",
        "private": true,
        "dependencies": {
          "vite-plus": "#{version}"
        }
      }
    JSON

    # vpx and vpr are multicall aliases — the vp binary changes behavior based on argv[0]
    (libexec/"bin").install_symlink "vp" => "vpx"
    (libexec/"bin").install_symlink "vp" => "vpr"

    bin.install_symlink libexec/"bin/vp"
    bin.install_symlink libexec/"bin/vpx"
    bin.install_symlink libexec/"bin/vpr"
  end

  def post_install
    # Bootstrap JS dependencies using vp itself (no external node required).
    # This runs outside the sandbox so vp can download Node if needed.
    # CI=true suppresses interactive prompts (e.g., Node manager setup).
    cd libexec do
      ENV["CI"] = "true"
      system bin/"vp", "install", "--silent"
    end

    # `vp env setup` creates shims in ~/.vite-plus/bin/ that resolve through
    # ../current/bin/vp. Standalone installs create this symlink automatically,
    # but Homebrew installs don't — create it so the shims work.
    vp_home = Pathname.new(Dir.home)/".vite-plus"
    vp_home.mkpath
    current = vp_home/"current"
    current.unlink if current.exist? || current.symlink?
    current.make_symlink(libexec)
  end

  def caveats
    <<~EOS
      Vite+ installed.

      Run `vp create` to start a project.

      If you use a Node version manager (mise, nvm, fnm, etc.),
      it may shadow the Node version that Vite+ manages. Run:

          vp env setup

      to add Vite+'s managed Node to your shell PATH.

      Try:
          vp --version
          vp help
          vp create
          vpx cowsay Vite+ FTW!
          vpr build
    EOS
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/vp --version")
    assert_match "Usage: vpx", shell_output("#{bin}/vpx --help")
    assert_match "Usage: vpr", shell_output("#{bin}/vpr --help")
  end
end
```

## How Vite+ expects to be packaged

The formula above predates Vite+ 1.x self-setup. For Vite+ 1.x, follow this section instead.

Vite+ 1.x decides at startup who owns the `vp` binary (`crates/vp_global_cli/src/self_setup.rs` upstream):

- **Bundled.** `<prefix>/node_modules/vite-plus/{package.json,dist/bin.js}` exists next to `<prefix>/bin/vp`. `vp` runs from where it was installed and does only per-user setup (shims, shell profile, Node.js preference) on first run. Homebrew Core packages Vite+ this way. This plugin uses this layout.
- **Homebrew tap.** Detected from Homebrew's `INSTALL_RECEIPT.json`. This mode only applies to Homebrew.
- **Anything else.** On first run, `vp` copies itself into its data directory (`~/.local/share/vite-plus/<version>`) and points a `current` link at it. The plugin must never trigger this.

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
