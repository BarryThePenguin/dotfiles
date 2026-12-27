# Dotfiles

OS X configuration files. There's no place like ~/.

## Installation

```shell
$ /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
$ curl -fsSL https://raw.githubusercontent.com/BarryThePenguin/dotfiles/main/bin/bootstrap | bash
```

`bin/bootstrap [home|work|devcontainer]` installs Determinate Nix if needed,
clones this repo to `~/src/btp/dotfiles`, clones the mutable checkouts with
`scripts/bootstrap-repos`, then applies the configuration: `scripts/darwin-switch
<profile>` on macOS (nix-darwin + home-manager) or the Linux
`homeConfigurations.devcontainer` inside the devcontainer. On macOS it then
installs the global npm manifest (`scripts/install-npm-tools`) and, on work, the
.NET tools (`scripts/install-dotnet-tools`). The default profile is `home`. To
build without switching, run `just darwin-build home`.

The machine's tools, macOS defaults, declarative Homebrew brews/casks/Mac App
Store apps, launchd agents, dotfile links and shell environment are declared in
`flake.nix` and `nix/`; machine-only gaps use Homebrew, the pinned global npm
manifest (`package.json`) or the .NET tool manifest
(`.config/dotnet-tools.json`). `docs/adr/0001-adopt-nix-darwin.md` and
`docs/adr/0002-machine-tool-ownership.md` record the decisions.

[AGENTS.md](AGENTS.md) describes the repo layout, the machine-state commands
(`just darwin-switch`, `just darwin-build`, `just dotfiles-audit`,
`just verify-machine`, `just bootstrap-repos`) and how to run commands with
secrets via `scripts/with-secrets`. Operational commands are `just` recipes
(`just --list`), with their bash logic in `scripts/`.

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
