# Dotfile links with live-edit semantics, template rendering and app-owned
# file merges. Managed paths are enumerated in dotfiles-manifest.nix because
# Nix cannot run git ls-files in pure evaluation; scripts/dotfiles-audit diffs
# the manifest against the git index.
{ profile }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  manifest = import ./dotfiles-manifest.nix;
  homeDir = config.home.homeDirectory;
  dotfilesDir = "${homeDir}/src/btp/dotfiles";
  skillsDir = "${homeDir}/src/btp/skills/skills";

  symlinkEachTargets = {
    ".config/1Password" = ".config/1Password";
    ".config/hk" = ".config/hk";
    ".config/mise" = ".config/mise";
    ".config/zellij" = ".config/zellij";
    ".config/zsh" = ".config/zsh";
    ".zprezto-contrib" = ".zprezto-contrib";
    "home/agents" = "agents";
  };

  symlinkEachLinks = lib.concatLists (
    lib.mapAttrsToList (
      sourceDir: files:
      let
        targetDir =
          symlinkEachTargets.${sourceDir}
            or (throw "dotfiles manifest: no target directory for ${sourceDir}");
      in
      map (
        file:
        let
          relative = lib.removePrefix (sourceDir + "/") file;
          target = if targetDir == "" then relative else "${targetDir}/${relative}";
        in
        {
          inherit target;
          source = "${dotfilesDir}/${file}";
        }
      ) files
    ) manifest.symlinkEach
  );

  baseLinks = lib.mapAttrsToList (source: target: {
    inherit target;
    source = "${dotfilesDir}/${source}";
  }) manifest.repoLinks;

  dirLinks = lib.mapAttrsToList (source: target: {
    inherit target;
    source = "${dotfilesDir}/${source}";
  }) manifest.repoDirs;

  externalDirLinks = lib.mapAttrsToList (target: source: {
    inherit target;
    source = "${homeDir}/${source}";
  }) manifest.externalDirs;

  profileLinkMap = manifest.profileLinks.${profile} or { };
  profileLinks = lib.mapAttrsToList (source: target: {
    inherit target;
    source = "${dotfilesDir}/${source}";
  }) profileLinkMap;

  skillsTargets =
    manifest.skillsTargets.base
    ++ (manifest.skillsTargets.${profile} or [ ]);

  skillsLinks = lib.concatMap (
    targetDir:
    map (
      skillFile:
      {
        target = "${targetDir}/${skillFile}";
        source = "${skillsDir}/${skillFile}";
      }
    ) manifest.skills
  ) skillsTargets;

  allLinks =
    symlinkEachLinks
    ++ baseLinks
    ++ dirLinks
    ++ externalDirLinks
    ++ profileLinks
    ++ skillsLinks;

  templateFiles = lib.mapAttrsToList (source: target: {
    inherit target;
    content = builtins.replaceStrings [ "{{ env.HOME }}" ] [ homeDir ] (
      builtins.readFile (./.. + "/${source}")
    );
  }) manifest.templates;

  # Merges mutate app-owned files in place; render a small idempotent script.
  mergeSets =
    format:
    (manifest.merges.${format} or { })
    // ((manifest.profileMerges.${profile} or { }).${format} or { });
  mergeEntries = format: lib.mapAttrsToList (source: target: {
    inherit format source target;
  }) (mergeSets format);
  allMerges =
    mergeEntries "json" ++ mergeEntries "yaml" ++ mergeEntries "toml";

  mergeScript = pkgs.writeShellScript "merge-dotfiles-${profile}" ''
    set -euo pipefail
    export PATH=${
      lib.makeBinPath [
        pkgs.bash
        pkgs.coreutils
        pkgs.jq
        pkgs.remarshal
        pkgs.yq-go
      ]
    }:$PATH
    home="''${HOME:?}"
    repo="''${DOTFILES_DIR:-${dotfilesDir}}"
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' EXIT

    merge_json() {
      local target="$1" source="$2"
      mkdir -p "$(dirname "$target")"
      if [ -e "$target" ]; then
        jq -s '.[0] * .[1]' "$target" "$source" >"$tmp/out"
      else
        jq '.' "$source" >"$tmp/out"
      fi
      mv "$tmp/out" "$target"
    }

    merge_yaml() {
      local target="$1" source="$2"
      mkdir -p "$(dirname "$target")"
      if [ -e "$target" ]; then
        yq -o json '.' "$target" >"$tmp/target.json"
        yq -o json '.' "$source" >"$tmp/source.json"
        jq -s '.[0] * .[1]' "$tmp/target.json" "$tmp/source.json" >"$tmp/merged.json"
        yq -p json -o yaml '.' "$tmp/merged.json" >"$tmp/out"
      else
        yq -o yaml '.' "$source" >"$tmp/out"
      fi
      mv "$tmp/out" "$target"
    }

    merge_toml() {
      local target="$1" source="$2"
      mkdir -p "$(dirname "$target")"
      if [ -e "$target" ]; then
        ${pkgs.remarshal}/bin/remarshal -i "$target" -o "$tmp/target.json"
        ${pkgs.remarshal}/bin/remarshal -i "$source" -o "$tmp/source.json"
        jq -s '.[0] * .[1]' "$tmp/target.json" "$tmp/source.json" >"$tmp/merged.json"
        ${pkgs.remarshal}/bin/remarshal -i "$tmp/merged.json" -o "$tmp/out.toml"
        mv "$tmp/out.toml" "$target"
      else
        cp "$source" "$target"
      fi
    }

    ${lib.concatStringsSep "\n" (
      map (
        entry:
        "merge_${entry.format} \"$home/${entry.target}\" \"$repo/${entry.source}\""
      ) allMerges
    )}
  '';
in
{
  home.file = lib.mkMerge [
    (lib.listToAttrs (
      map (link: lib.nameValuePair link.target {
        source = config.lib.file.mkOutOfStoreSymlink link.source;
        force = true;
      }) allLinks
    ))
    (lib.listToAttrs (
      map (file: lib.nameValuePair file.target {
        text = file.content;
        force = true;
      }) templateFiles
    ))
  ];

  home.activation.mergeDotfiles = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${mergeScript}
  '';
}
