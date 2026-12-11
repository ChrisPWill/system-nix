{pkgs, ...}: let
  inherit (pkgs) fetchurl lib stdenvNoCC;
  version = "0.177.1";
  sources = {
    x86_64-linux = {
      target = "x86_64-unknown-linux-musl";
      hash = "sha256-rd3aVOSGpB44twB3HUuw2hodUcx3orV9vQ6/sI8Gq/M=";
    };
    aarch64-linux = {
      target = "aarch64-unknown-linux-musl";
      hash = "sha256-BST1HEqKcK99NLIz/mN/t2YoO2qpgD9z1Nm78NjN4wU=";
    };
    aarch64-darwin = {
      target = "aarch64-apple-darwin";
      hash = "sha256-Gik1FcJ8cghQSCnyfM29/y1nBhxNmviPhIRV6dNkjQI=";
    };
    x86_64-darwin = {
      target = "x86_64-apple-darwin";
      hash = "sha256-Sg/eTLbrqHTPcY/MtJAMdkgAGtUaYYupxekoLqNJWR4=";
    };
  };
  source = sources.${stdenvNoCC.hostPlatform.system};
in
  stdenvNoCC.mkDerivation {
    pname = "codex";
    inherit version;

    # nixpkgs trails upstream releases. Pin the complete official package so
    # the CLI, sandbox, execution helpers and voice runtime stay in sync.
    src = fetchurl {
      url = "https://github.com/openai/codex/releases/download/rust-v${version}/codex-package-${source.target}.tar.gz";
      inherit (source) hash;
    };

    sourceRoot = ".";
    nativeBuildInputs = lib.optionals stdenvNoCC.hostPlatform.isLinux [pkgs.autoPatchelfHook];
    buildInputs = lib.optionals stdenvNoCC.hostPlatform.isLinux [pkgs.glibc];

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -R bin codex-package.json codex-path codex-resources "$out/"
      runHook postInstall
    '';

    # Preserve upstream signatures on macOS.
    dontFixup = stdenvNoCC.hostPlatform.isDarwin;
    doInstallCheck = stdenvNoCC.buildPlatform.canExecute stdenvNoCC.hostPlatform;
    installCheckPhase = ''
      runHook preInstallCheck
      "$out/bin/codex" --version | grep -Fx "codex-cli ${version}"
      runHook postInstallCheck
    '';

    meta = {
      description = "OpenAI coding agent for the terminal";
      homepage = "https://github.com/openai/codex";
      license = lib.licenses.asl20;
      mainProgram = "codex";
      platforms = builtins.attrNames sources;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    };
  }
