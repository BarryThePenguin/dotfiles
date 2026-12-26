# Nix-owned tools. Every package here is removed from mise's [tools] in the
# same change (one-owner invariant). Tools nixpkgs lacks or lags materially
# behind upstream stay in .config/mise/*.toml with a justification.
{ pkgs }:
let
  base = with pkgs; [
    age
    ast-grep
    atuin
    cargo
    cargo-binstall
    clippy
    cloudflared
    fluxcd
    forgejo-cli
    gh
    go
    golangci-lint
    hk
    jq
    kopia
    mkcert
    nodejs_26
    nogon
    opentelemetry-collector-contrib
    prettier
    python315
    ripgrep
    rustc
    rustfmt
    shellcheck
    sops
    starship
    temurin-bin-27
    typescript
    typescript-language-server
    usage
    uv
    watchexec
    woodpecker-cli
    yq-go
    zellij
  ];

  home = with pkgs; [
    cosign
    deno
    github-copilot-cli
    kind
    kubectl
    kubernetes-helm
    lima
    slsa-verifier
  ];

  work = with pkgs; [
    csharp-ls
    databricks-cli
    datadog-pup
    dotnet-sdk_11
    git-lfs
    glab
    ilspycmd
  ];
in
{
  inherit base home work;

  packagesFor =
    profile:
    base ++ (if profile == "home" then home else if profile == "work" then work else [ ]);
}
