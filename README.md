# Dotfiles

OS X configuration files. There's no place like ~/.

## Installation

```shell
$ /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
$ curl -fsSL https://raw.githubusercontent.com/BarryThePenguin/dotfiles/main/bin/bootstrap | bash
```

`bin/bootstrap [home|work|devcontainer]` installs Determinate Nix if needed,
clones this repo to `~/src/btp/dotfiles`, clones the mutable checkouts with
`scripts/bootstrap-repos`, then applies the configuration: `scripts/apply
<profile>` on macOS (nix-darwin + home-manager, then the global npm manifest and
on work the .NET tools, ending with verification) or the Linux
`homeConfigurations.devcontainer` inside the devcontainer. The default profile
is `home`. To build without switching, run `just darwin-build home`.

The machine's tools, macOS defaults, declarative Homebrew brews/casks/Mac App
Store apps, launchd agents, dotfile links and shell environment are declared in
`flake.nix` and `nix/`; machine-only gaps use Homebrew, the pinned global npm
manifest (`package.json`) or the .NET tool manifest
(`.config/dotnet-tools.json`). `docs/adr/0001-adopt-nix-darwin.md` and
`docs/adr/0002-machine-tool-ownership.md` record the decisions.

[AGENTS.md](AGENTS.md) describes the repo layout, the machine-state commands
(`just apply`, `just darwin-switch`, `just darwin-build`, `just dotfiles-audit`,
`just verify-machine`, `just bootstrap-repos`), and how tools resolve their own
credentials: estate-owned tools take an explicit environment override or a
generated native file and otherwise fail naming `just refresh-secrets`, which
is the only writer (`~/.npmrc`, `~/.config/issue-tools/credentials.json`,
`~/.config/ci/woodpecker-token`, `~/.config/doist/todoist-token`,
`~/.pi/agent/auth.json`) and is run
explicitly on a new machine and after rotating a 1Password item. This is
least-privilege by default, not an OS boundary against same-UID agents.
`secretspec.toml` declares secret names, 1Password references, scopes and the
live-1Password/SOPS provider chains; `secretspec` serves launchd,
MCP servers, the `refresh-secrets` writer and the agent skill, while SOPS stays
the committed offline fallback and GitOps/at-rest store. Operational commands
are `just` recipes (`just --list`), with their bash logic in `scripts/`.

## Includes

- https://github.com/dracula/ghostty.git
- https://github.com/marzocchi/zsh-notify.git
- https://github.com/sorin-ionescu/prezto.git

## See also

- [yoshuawuyts/dotfiles](https://github.com/yoshuawuyts/dotfiles)
- [pengwynn/dotfiles](https://github.com/pengwynn/dotfiles)
- [kevensuttle/osxdefaults](https://github.com/kevinSuttle/macOS-Defaults/blob/master/.macos)
- [marcusandre/dotfiles](https://github.com/marcusandre/dotfiles)
- [nicknikolov/dotfiles](https://github.com/nicknikolov/dotfiles)

## License

[MIT][license] © [Jonathan Haines][author]

<!-- Definitions -->

[license]: LICENSE
[author]: http://jonno.dev
