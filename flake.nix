{
  description = "A Nix-flake-based environment for Manyfold manifests";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs, ... }:
    let
      lib = nixpkgs.lib;
      supportedSystems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];

      forEachSupportedSystem = f: lib.genAttrs supportedSystems (system: f {
        pkgs = import nixpkgs { inherit system; };
      });

      stripShebang = text: lib.removePrefix "#!/bin/bash\n" text;

      mkScript = pkgs: { name, src, runtimeInputs }:
        pkgs.writeShellApplication {
          inherit name runtimeInputs;
          text = stripShebang (builtins.readFile src);
        };

      mkMakeApp = pkgs: { name, target, extraArgs ? [ ] }:
        pkgs.writeShellApplication {
          inherit name;
          runtimeInputs = with pkgs; [ bash coreutils gnumake gnugrep gnused kubectl ];
          text = ''
            exec make -C ${self} SHELL=${pkgs.bash}/bin/bash ${lib.escapeShellArgs ([ target ] ++ extraArgs)}
          '';
        };

      scripts = pkgs: {
        create-rclone-secret = mkScript pkgs {
          name = "create-rclone-secret";
          src = ./scripts/create-rclone-secret.sh;
          runtimeInputs = with pkgs; [ kubectl kubeseal ];
        };

        dump-postgres = mkScript pkgs {
          name = "dump-postgres";
          src = ./scripts/dump-postgres.sh;
          runtimeInputs = with pkgs; [ kubectl gzip ];
        };

        init-sealed-secrets = mkScript pkgs {
          name = "init-sealed-secrets";
          src = ./scripts/init-sealed-secrets.sh;
          runtimeInputs = with pkgs; [ kubectl kubeseal openssl ];
        };

        restore-postgres = mkScript pkgs {
          name = "restore-postgres";
          src = ./scripts/restore-postgres.sh;
          runtimeInputs = with pkgs; [ kubectl gzip postgresql ];
        };

        run-resync = mkScript pkgs {
          name = "run-resync";
          src = ./scripts/run-resync.sh;
          runtimeInputs = with pkgs; [ kubectl ];
        };

        run-unlock-job = mkScript pkgs {
          name = "run-unlock-job";
          src = ./scripts/run-unlock-job.sh;
          runtimeInputs = with pkgs; [ kubectl ];
        };
      };

      makeTargets = pkgs: {
        make-help = mkMakeApp pkgs {
          name = "make-help";
          target = "help";
        };

        manual-sync-from-gdrive = mkMakeApp pkgs {
          name = "manual-sync-from-gdrive";
          target = "ManualSync";
          extraArgs = [ "DIRECTION=from-gdrive" ];
        };

        manual-sync-to-gdrive = mkMakeApp pkgs {
          name = "manual-sync-to-gdrive";
          target = "ManualSync";
          extraArgs = [ "DIRECTION=to-gdrive" ];
        };

        manual-sync-bidirectional = mkMakeApp pkgs {
          name = "manual-sync-bidirectional";
          target = "ManualSync";
          extraArgs = [ "DIRECTION=bidirectional" ];
        };
      };
    in
    {
      packages = forEachSupportedSystem ({ pkgs }: scripts pkgs // makeTargets pkgs);

      apps = forEachSupportedSystem ({ pkgs }:
        lib.mapAttrs (name: pkg: {
          type = "app";
          program = "${pkg}/bin/${name}";
        }) (scripts pkgs // makeTargets pkgs));

      devShells = forEachSupportedSystem ({ pkgs }: {
        default = pkgs.mkShell {
          packages = with pkgs; [
            bash
            automake
            gnumake
            kubectl
            kubeseal
            gzip
            openssl
            postgresql
          ] ++ builtins.attrValues (scripts pkgs);
        };
      });
    };
}
