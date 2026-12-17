{
  # Pinned dev toolchain for old machines where distro packages are outdated
  # or missing (notably uv on apt/dnf/apk). Enter with:
  #   nix develop
  # The AI CLIs themselves (claude, opencode, serena/web-forager MCP, etc.)
  # are installed by the repo pipelines, not by this flake; it only provides
  # the base tools the workspace scripts expect on PATH.
  #
  # nixpkgs pinned to the nixos-25.05 stable branch: a well-established
  # release with all needed packages (incl. uv, bubblewrap, fuse-overlayfs,
  # socat, gitleaks, recent LTS nodejs) and long-term binary cache support.
  description = "AI workspace dev shell (pinned base toolchain)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.05";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = f:
        nixpkgs.lib.genAttrs systems (system: f (import nixpkgs { inherit system; }));
    in {
      devShells = forAllSystems (pkgs:
        let
          shell = pkgs.mkShell {
            packages = with pkgs; [
              bash
              jq
              python3
              rsync
              curl
              git
              gnupg
              nodejs
              uv
              bubblewrap
              fuse-overlayfs
              socat
              gitleaks
              gh
            ];
          };
        in {
          ai = shell;
          default = shell;
        });
    };
}
