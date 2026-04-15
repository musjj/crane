{
  cargo,
  cargoHelperFunctionsHook,
  configureCargoCommonVarsHook,
  configureCargoVendoredDepsHook,
  crateNameFromCargoToml,
  inheritCargoArtifactsHook,
  installCargoArtifactsHook,
  lib,
  mkCrossToolchainEnv,
  replaceCargoLockHook,
  rsync,
  rustc,
  pkgsBuildHost,
  pkgsHostTarget,
  stdenv,
  stdenvBuildHost ? pkgsBuildHost.stdenv,
  stdenvHostTarget ? pkgsHostTarget.stdenv,
  vendorCargoDeps,
  writeText,
  writeTOML,
  zstd,
}:

lib.extendMkDerivation {
  constructDrv = stdenv.mkDerivation;
  excludeDrvArgNames = [ ];
  excludeFunctionArgNames = [ ];
  extendDrvArgs =
    finalAttrs:
    args@{
      # A directory to an existing cargo `target` directory, which will be reused
      # at the start of the derivation. Useful for caching incremental cargo builds.
      cargoArtifacts,
      # A command (likely a cargo invocation) to run during the derivation's build
      # phase. Pre and post build hooks will automatically be run.
      buildPhaseCargoCommand,
      # A command (likely a cargo invocation) to run during the derivation's check
      # phase. Pre and post check hooks will automatically be run.
      checkPhaseCargoCommand ? "",
      # A command  to run during the derivation's install
      # phase. Pre and post install hooks will automatically be run.
      installPhaseCommand ? "mkdir -p $out",
      doIncludeCrossToolchainEnv ? true,
      crateName ? crateNameFromCargoToml args,
      pname ? finalAttrs.crateName.pname,
      version ? finalAttrs.crateName.version,
      pnameSuffix ? "",
      ...
    }:
    let
      crossEnv = lib.optionalAttrs finalAttrs.doIncludeCrossToolchainEnv (
        mkCrossToolchainEnv.override { inherit stdenv stdenvBuildHost stdenvHostTarget; }
      );
      cargoLockFromContents =
        if args ? cargoLockContents then
          writeText "Cargo.lock" args.cargoLockContents
        else if args ? cargoLockParsed then
          writeTOML "Cargo.lock" args.cargoLockParsed
        else
          null;
      cargoLock = args.cargoLock or cargoLockFromContents;
    in
    crossEnv
    // args
    // lib.optionalAttrs (cargoLock != null) { inherit cargoLock; }
    // {
      inherit pnameSuffix;
      inherit crateName;
      inherit cargoArtifacts;
      inherit buildPhaseCargoCommand;
      inherit checkPhaseCargoCommand;
      inherit installPhaseCommand;
      inherit doIncludeCrossToolchainEnv;

      pname = "${pname}${finalAttrs.pnameSuffix}";
      inherit version;

      # Controls whether cargo's `target` directory should be copied as an output
      doInstallCargoArtifacts = args.doInstallCargoArtifacts or true;

      # A directory of vendored cargo sources which can be consumed without network
      # access. Directory structure should basically follow the output of `cargo vendor`.
      cargoVendorDir = args.cargoVendorDir or (vendorCargoDeps args);

      nativeBuildInputs =
        (args.nativeBuildInputs or [ ])
        ++ (crossEnv.nativeBuildInputs or [ ])
        ++ [
          cargo
          cargoHelperFunctionsHook
          configureCargoCommonVarsHook
          configureCargoVendoredDepsHook
          inheritCargoArtifactsHook
          installCargoArtifactsHook
          replaceCargoLockHook
          rsync
          rustc
          zstd
        ];

      buildPhase =
        args.buildPhase or ''
          runHook preBuild
          cargo --version
          ${finalAttrs.buildPhaseCargoCommand}
          runHook postBuild
        '';

      checkPhase =
        args.checkPhase or ''
          runHook preCheck
          ${finalAttrs.checkPhaseCargoCommand}
          runHook postCheck
        '';

      configurePhase =
        args.configurePhase or ''
          runHook preConfigure
          echo default configurePhase, nothing to do
          runHook postConfigure
        '';

      installPhase =
        args.installPhase or ''
          runHook preInstall
          ${finalAttrs.installPhaseCommand}
          runHook postInstall
        '';
    };
  inheritFunctionArgs = true;
  transformDrv = lib.id;
}

#   crateName = crateNameFromCargoToml args;
#   cleanedArgs = builtins.removeAttrs args [
#     "buildPhaseCargoCommand"
#     "cargoLock"
#     "cargoLockContents"
#     "cargoLockParsed"
#     "checkPhaseCargoCommand"
#     "installPhaseCommand"
#     "pnameSuffix"
#     "outputHashes"
#     "stdenv"
#   ];
#     if args ? cargoLockContents then
#       writeText "Cargo.lock" args.cargoLockContents
#     else if args ? cargoLockParsed then
#       writeTOML "Cargo.lock" args.cargoLockParsed
#     else
#       null;
#   cargoLock = args.cargoLock or cargoLockFromContents;

#   baseDrvArgs =
#     crossEnv // cleanedArgs // lib.optionalAttrs (cargoLock != null) { inherit cargoLock; };
# in
# chosenStdenv.mkDerivation (
#   baseDrvArgs
#   // {
#   }
# )
