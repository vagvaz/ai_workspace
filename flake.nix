{
  # Pinned dev toolchain for old machines where distro packages are outdated
  # or missing (notably uv on apt/dnf/apk), plus the AI CLIs themselves.
  # Enter the shell with:
  #   nix develop
  # Install every CLI into a user profile with:
  #   nix profile install .
  #
  # nixpkgs is pinned to the nixos-25.05 stable branch for the base tools.
  # Node 26 and the nixpkgs CLI packages (claude-code, pi) come from a
  # separately pinned nixos-unstable input. claude-code is unfree, so
  # allowUnfree is enabled for that import.
  #
  # opencode, t3code, and dsh are packaged here from their published release
  # artifacts so old machines do not have to build them from source. Bump the
  # version and hashes below together.
  description = "AI workspace dev shell and CLI packages";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.05";
    nixpkgs-node26.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs, nixpkgs-node26 }:
    let
      # nixos-unstable (needed for Node 26 and claude-code/pi) dropped
      # x86_64-darwin, so that platform is no longer listed.
      systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ];

      forAllSystems = f:
        nixpkgs.lib.genAttrs systems (system:
          let
            pkgs = import nixpkgs { inherit system; };
            unstable = import nixpkgs-node26 {
              inherit system;
              config.allowUnfree = true;
            };
          in f system pkgs unstable);

      clisFor = system: unstable:
        let
          inherit (unstable) lib;
          isLinux = unstable.stdenv.hostPlatform.isLinux;
          libPath = lib.makeLibraryPath;

          opencodeVersion = "2.7.0";
          opencodePlatform = {
            x86_64-linux = "linux-x64";
            aarch64-linux = "linux-arm64";
            aarch64-darwin = "darwin-arm64";
          }.${system};
          opencodeHashes = {
            linux-x64 = "sha256-9jnInKi/L0jzjySu8AEgI4WUVAys+J8yJy4W3MLpluE=";
            linux-arm64 = "sha256-xs4S4Z6w+P1i8vbpxxHEaP/e1Vq0wedtwbRMA0+ERuY=";
            darwin-arm64 = "sha256-joNAeIIgBDBihllfFOkdKI6MzxFCJEoQX+X9xkG0g+I=";
          };
          opencode = unstable.stdenvNoCC.mkDerivation {
            pname = "opencode";
            version = opencodeVersion;
            src = unstable.fetchurl {
              url = "https://registry.npmjs.org/@opencode/cli-${opencodePlatform}/-/cli-${opencodePlatform}-${opencodeVersion}.tgz";
              hash = opencodeHashes.${opencodePlatform};
            };
            nativeBuildInputs = [ unstable.makeBinaryWrapper ]
              ++ lib.optionals isLinux [ unstable.autoPatchelfHook ];
            buildInputs = lib.optionals isLinux [
              unstable.stdenv.cc.cc.lib
              unstable.alsa-lib
              unstable.libpulseaudio
              unstable.libxcb
              unstable.wayland
            ];
            dontUnpack = true;
            # Bun binaries embed assets that strip/patchelf can break.
            dontStrip = true;
            installPhase = ''
              runHook preInstall
              mkdir -p $out/bin
              tar -xzf $src -C $TMPDIR
              install -Dm755 $TMPDIR/package/bin/opencode $out/bin/opencode
              wrapProgram $out/bin/opencode \
                --set OPENCODE_DISABLE_AUTOUPDATE true \
                --suffix PATH : ${lib.makeBinPath [ unstable.ripgrep ]} \
                ${lib.optionalString isLinux ''
                  --prefix LD_LIBRARY_PATH : ${libPath [
                    unstable.stdenv.cc.cc
                    unstable.wayland
                    unstable.alsa-lib
                    unstable.libpulseaudio
                    unstable.libxcb
                  ]}
                ''}
              runHook postInstall
            '';
            meta = {
              description = "AI coding agent built for the terminal";
              homepage = "https://github.com/anomalyco/opencode";
              license = lib.licenses.mit;
              mainProgram = "opencode";
            };
          };

          t3Version = "0.1.18";
          t3Platform = {
            x86_64-linux = "linux-x64";
            aarch64-linux = "linux-arm64";
            aarch64-darwin = "darwin-arm64";
          }.${system};
          t3Hashes = {
            "linux-x64" = "sha256-8OEXyh/ZMZphYdtDL5nbf1HvJtWeHv213TAB6rl/dbI=";
            "linux-arm64" = "sha256-LKcEN/o+WrAdsMn5eo1KjpzV93SBVSKBZTbxum7Qm7U=";
            "darwin-arm64" = "sha256-h/hNL8zm3cO62jNzuzL6whaJIxCmt+iJH28svkCQ8m0=";
          };
          t3code = unstable.stdenvNoCC.mkDerivation {
            pname = "t3code";
            version = t3Version;
            src = unstable.fetchurl {
              url = "https://github.com/pingdotgg/t3code/releases/download/v${t3Version}/t3-${t3Version}-${t3Platform}.tar.gz";
              hash = t3Hashes.${t3Platform};
            };
            nativeBuildInputs = [ unstable.makeBinaryWrapper ]
              ++ lib.optionals isLinux [ unstable.autoPatchelfHook ];
            buildInputs = lib.optionals isLinux [
              unstable.stdenv.cc.cc.lib
              unstable.libgcc
            ];
            dontUnpack = true;
            # Bun binaries embed assets that strip/patchelf can break.
            dontStrip = true;
            autoPatchelfIgnoreMissingDeps = true;
            installPhase = ''
              runHook preInstall
              mkdir -p $out/lib/t3 $out/bin
              tar -xzf $src --strip-components=1 -C $out/lib/t3
              makeWrapper $out/lib/t3/t3 $out/bin/t3 \
                --prefix LD_LIBRARY_PATH : ${libPath [ unstable.stdenv.cc.cc.lib unstable.libgcc ]}
              runHook postInstall
            '';
            meta = {
              description = "T3 Code CLI for coding agents";
              homepage = "https://t3.codes";
              license = lib.licenses.mit;
              mainProgram = "t3";
            };
          };

          dshVersion = "0.4.0-rc.2";
          dshTarball = unstable.fetchurl {
            url = "https://registry.npmjs.org/@deepseek-ai/dsh/-/dsh-${dshVersion}.tgz";
            hash = "sha256-Ez6sjlqNW4XabJ2PHBGX0NY5Dzg3psgLPZ/C7SjmbAc=";
          };
          dsh = unstable.buildNpmPackage {
            pname = "dsh";
            version = dshVersion;
            src = unstable.runCommand "dsh-${dshVersion}-src" { } ''
              mkdir -p $out
              tar -xzf ${dshTarball} --strip-components=1 -C $out
              install -m644 ${./nix/dsh/package-lock.json} $out/package-lock.json
            '';
            npmDepsHash = "sha256-yvLQ3ye1oZYpYnZUunLu0X2M67WT57XfFVdKNONuAsA=";
            dontNpmBuild = true;
            meta = {
              description = "DeepSeek Harness (dsh) CLI, developer preview";
              homepage = "https://github.com/deepseek-ai/deepseek-harness";
              license = lib.licenses.mit;
              mainProgram = "dsh";
            };
          };

          pi = unstable.pi-coding-agent;

          clis = {
            claude-code = unstable.claude-code;
            inherit opencode pi t3code dsh;
          };
        in clis;
    in {
      packages = forAllSystems (system: _pkgs: unstable:
        let
          clis = clisFor system unstable;
          all = unstable.symlinkJoin {
            name = "ai-workspace-clis";
            paths = builtins.attrValues clis;
          };
        in clis // {
          ai-workspace-clis = all;
          default = all;
        });

      devShells = forAllSystems (system: pkgs: unstable:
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
              ++ [
                unstable.nodejs_26
                self.packages.${system}.ai-workspace-clis
              ];
          };
        in {
          ai = shell;
          default = shell;
        });
    };
}
