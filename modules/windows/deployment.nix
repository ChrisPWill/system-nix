{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (lib) mkEnableOption mkIf mkOption types;
  cfg = config.windows;
  nullableString = mkOption {
    type = types.nullOr types.str;
    default = null;
  };
  roots = ["profile" "appdata" "localappdata" "startup" "programs"];
  validPath = path:
    lib.all (part:
      part
      != ""
      && builtins.match ".*[<>:\"|?*\\\\[:cntrl:]].*" part == null
      && builtins.match ".*[. ]" part == null
      && builtins.match " *(con|prn|aux|nul|com[0-9¹²³]|lpt[0-9¹²³]|conin\\$|conout\\$) *(\\..*)?" (lib.toLower part) == null)
    (lib.splitString "/" path);
  destination = file: lib.toLower "${file.root}/${file.path}";
  files =
    lib.mapAttrsToList (name: file:
      file
      // {
        inherit name;
        payload = "files/${name}";
      })
    cfg.files;
  assertions =
    map (file: {
      assertion =
        builtins.match "[A-Za-z0-9][A-Za-z0-9._-]*" file.name
        != null
        && validPath file.name
        && validPath file.path
        && (file.text == null) != (file.source == null);
      message = "Invalid Windows file declaration: ${file.name}. Choose one source and a safe relative destination.";
    })
    files
    ++ [
      {
        assertion = lib.length (lib.unique (map destination files)) == lib.length files;
        message = "Windows managed file destinations must be unique (case-insensitive).";
      }
    ];
  manifest = pkgs.writeText "windows-manifest.json" (builtins.toJSON {
    schemaVersion = 1;
    inherit (cfg) profile retainGenerations packages;
    files = map (file: removeAttrs file ["source" "text"]) files;
  });
in {
  options.windows = {
    enable = mkEnableOption "the explicit native Windows deployment bundle";
    profile = mkOption {
      type = types.str;
      default = config.home.username;
      description = "Profile name recorded in the deployment manifest.";
    };
    bundle = mkOption {
      type = types.package;
      readOnly = true;
      description = "Immutable bundle for explicit native Windows deployment.";
    };
    retainGenerations = mkOption {
      type = types.ints.between 1 25;
      default = 5;
      description = "Number of configuration deployments available for rollback.";
    };
    setup.kanataX64 = mkOption {
      type = types.nullOr types.path;
      default = null;
      description = "Pinned Kanata GUI executable offered by guided setup on x64 Windows.";
    };
    setup.obsidian = mkEnableOption "guided recovery of Obsidian vaults and native Windows sync";
    packages = mkOption {
      default = {};
      type = types.attrsOf (types.submodule {
        options = {
          id = mkOption {type = types.strMatching "[A-Za-z0-9][A-Za-z0-9._+-]*";};
          version = nullableString;
          source = mkOption {
            type = types.strMatching "[A-Za-z0-9][A-Za-z0-9._-]*";
            default = "winget";
          };
          scope = mkOption {
            type = types.nullOr (types.enum ["user" "machine"]);
            default = null;
          };
          manual = mkEnableOption "installation outside the unprivileged WinGet workflow";
          setupInstallerOptions = mkOption {
            type = types.listOf (types.strMatching "[A-Za-z][A-Za-z0-9_]*=[A-Za-z0-9._-]+");
            default = [];
            description = "Installer properties passed by guided WinGet setup.";
          };
        };
      });
    };
    files = mkOption {
      default = {};
      type = types.attrsOf (types.submodule {
        options = {
          root = mkOption {type = types.enum roots;};
          path = mkOption {type = types.str;};
          source = mkOption {
            type = types.nullOr types.path;
            default = null;
          };
          text = nullableString;
          owner = nullableString;
          activation = mkOption {
            type = types.nullOr (types.enum ["glazewm" "yasb"]);
            default = null;
          };
        };
      });
    };
  };

  config = mkIf cfg.enable {
    inherit assertions;

    windows.bundle = assert lib.all (entry: lib.assertMsg entry.assertion entry.message) assertions;
      pkgs.runCommand "system-nix-windows" {
        nativeBuildInputs = [pkgs.python3 pkgs.unzip];
      } ''
        mkdir -p "$out/files"
        cp ${./scripts}/*.ps1 "$out/"
        ${lib.optionalString (cfg.setup.kanataX64 != null) ''
          mkdir -p "$out/bootstrap"
          cp ${cfg.setup.kanataX64} "$out/bootstrap/kanata.exe"
        ''}
        ${lib.optionalString cfg.setup.obsidian ''
          mkdir -p "$out/bootstrap/obsidian"
          cp ${./obsidian}/* "$out/bootstrap/obsidian/"
          unzip -p ${pkgs.fetchurl {
            url = "https://github.com/syncthing/syncthing/releases/download/v2.2.0/syncthing-windows-amd64-v2.2.0.zip";
            hash = "sha256-sdIx3jZW8/AWDwysiMZlLajlaIJ5cae0GLLAfeMYQxU=";
          }} syncthing-windows-amd64-v2.2.0/syncthing.exe > "$out/bootstrap/obsidian/syncthing.exe"
        ''}
        ${lib.concatMapStringsSep "\n" (file: let
            source =
              if file.source == null
              then pkgs.writeText file.name file.text
              else file.source;
          in "cp ${lib.escapeShellArg "${source}"} \"$out\"/${lib.escapeShellArg file.payload}")
          files}
        python ${./seal.py} ${manifest} "$out"
      '';
  };
}
