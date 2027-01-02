# Nix-owned tools. Every package here has exactly one machine owner. Tools
# nixpkgs lacks use Homebrew, the global npm manifest, the .NET tool manifest or
# a small derivation (nix/twg.nix) when no channel exists.
{ pkgs }:
let
  twg = import ./twg.nix { inherit pkgs; };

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
    secretspec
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
    twg
  ];
in
{
  inherit base home work;

  packagesFor =
    profile:
    base
    ++ (
      if profile == "home" then
        home
      else if profile == "work" then
        work
      else
        [ ]
    );
}
