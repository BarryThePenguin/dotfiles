if type mise &>/dev/null; then
  # mise now holds only the shrinking hold-back list, so expose it through
  # shims and keep the Nix profile ahead of the shim directory.
  . <(mise activate zsh --shims)
  . <(mise completion zsh)
  path=(
    /etc/profiles/per-user/$USER/bin(N)
    /run/current-system/sw/bin(N)
    $HOME/.nix-profile/bin(N)
    $path
  )
  typeset -gU path
fi
