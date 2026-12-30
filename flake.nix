{
  # Pinned dev toolchain for old machines where distro packages are outdated
  # or missing (notably uv on apt/dnf/apk). Enter with:
  #   nix develop
  # The AI CLIs themselves (claude, opencode, serena/web-forager MCP, etc.)
  # are installed by the repo pipelines, not by this flake; it only provides
  # the base tools the workspace scripts expect on PATH.
  #
  # nixpkgs pinned to the nixos-25.05 stable branch: a well-established
  # release with the base packages and long-term binary cache support.
  # Node 26 comes from a separately pinned nixos-unstable input because dsh
  # requires Node >= 26.13.
  description = "AI workspace dev shell (pinned base toolchain)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.05";
    nixpkgs-node26.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs, nixpkgs-node26 }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = f:
        nixpkgs.lib.genAttrs systems (system:
          f
            (import nixpkgs { inherit system; })
            (import nixpkgs-node26 { inherit system; }));
    in {
      devShells = forAllSystems (pkgs: nodePkgs:
        let
          shell = pkgs.mkShell {
            packages =
              (with pkgs; [
                bash
                jq
                python3
                rsync
                curl
                git
                gnupg
                uv
                bubblewrap
                fuse-overlayfs
                socat
                gitleaks
                gh
              ])
              ++ [ nodePkgs.nodejs_26 ];
          };
        in {
          ai = shell;
          default = shell;
        });
    };
}
