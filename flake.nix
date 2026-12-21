{
  description = "Offline LeetCode production server";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/ff8c1669a92f2e940794464130164ea73ed8c9a6";

  outputs =
    { nixpkgs, ... }:
    let
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      pname = "offline-leetcode";
      nodeModules =
        pkgs.runCommand "${pname}-node-modules"
          {
            nativeBuildInputs = [ pkgs.bun ];
            outputHashMode = "recursive";
            outputHash = "sha256-XN6v01e4R2UGWCJ6ey58nnh37WKVkS7hsWIT5kHiRE8=";
          }
          ''
            export HOME="$TMPDIR"
            cp ${./package.json} package.json
            cp ${./bun.lock} bun.lock
            bun install --frozen-lockfile --ignore-scripts
            mv node_modules "$out"
          '';
    in
    {
      formatter.x86_64-linux = pkgs.nixfmt-tree;

      packages.x86_64-linux.default = pkgs.stdenvNoCC.mkDerivation {
        inherit pname;
        version = "unstable";
        src = pkgs.lib.fileset.toSource {
          root = ./.;
          fileset = pkgs.lib.fileset.unions [
            ./package.json
            ./bun.lock
            ./vite.config.ts
            ./tsconfig.json
            ./src
            ./public
          ];
        };
        nativeBuildInputs = [
          pkgs.bun
          pkgs.makeWrapper
        ];
        buildPhase = ''
          runHook preBuild
          export HOME="$TMPDIR"
          cp -R ${nodeModules} node_modules
          chmod -R u+w node_modules
          substituteInPlace node_modules/vite/bin/vite.js \
            --replace-fail '#!/usr/bin/env node' '#!${pkgs.bun}/bin/bun'
          bun run build
          runHook postBuild
        '';
        installPhase = ''
          runHook preInstall
          mkdir -p "$out/lib"
          mv .output "$out/lib/${pname}"
          makeWrapper ${pkgs.bun}/bin/bun "$out/bin/${pname}" \
            --set NODE_ENV production \
            --set-default NITRO_HOST 127.0.0.1 \
            --set-default PORT 3000 \
            --add-flags "--no-install --no-env-file $out/lib/${pname}/server/index.mjs"
          runHook postInstall
        '';
        meta.mainProgram = pname;
      };
    };
}
