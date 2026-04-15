{
  lib,
  pkgs,
  pkgsBuildBuild,
  pkgsBuildHost,
  pkgsHostTarget,
  stdenv,
  stdenvBuildHost ? pkgsBuildHost.stdenv,
  stdenvHostTarget ? pkgsHostTarget.stdenv,
}:
let
  cranePrefix = "__CRANE_EXPORT_";
in
let
  varsForPlatform =
    buildKind: chosenPkgs:
    let
      ccPrefix = stdenv.cc.targetPrefix;
      cargoEnv = stdenv.hostPlatform.rust.cargoEnvVarTarget;
      # Configure an emulator for the platform (if we need one, and there's one available)
      runnerAvailable =
        !(stdenv.buildPlatform.canExecute stdenv.hostPlatform)
        && stdenv.hostPlatform.emulatorAvailable pkgsBuildBuild;
    in
    # Most non-trivial crates require this, lots of hacks are done for this.
    (lib.optionalAttrs stdenv.hostPlatform.isMinGW {
      "${cranePrefix}CARGO_TARGET_${cargoEnv}_RUSTFLAGS" = "-L native=${chosenPkgs.windows.pthreads}/lib";
    })
    // (lib.optionalAttrs runnerAvailable {
      "${cranePrefix}CARGO_TARGET_${cargoEnv}_RUNNER" = stdenv.hostPlatform.emulator pkgsBuildBuild;
    })
    // {
      # Point cargo to the correct linker
      "${cranePrefix}CARGO_TARGET_${cargoEnv}_LINKER" = "${ccPrefix}cc";

      # Set environment variables for the cc crate (see https://docs.rs/cc/latest/cc/#external-configuration-via-environment-variables)
      "${cranePrefix}CC_${cargoEnv}" = "${ccPrefix}cc";
      "${cranePrefix}CXX_${cargoEnv}" = "${ccPrefix}c++";
      "${cranePrefix}AR_${cargoEnv}" = "${ccPrefix}ar";

      # Set environment variables for the cc crate again, this time using the build kind
      # In theory, this should be redundant since we already set their equivalents above, but we set them again just to be sure
      # This way other potential users of e.g. "HOST_CC" also use the correct toolchain
      "${cranePrefix}${buildKind}_CC" = "${ccPrefix}cc";
      "${cranePrefix}${buildKind}_CXX" = "${ccPrefix}c++";
      "${cranePrefix}${buildKind}_AR" = "${ccPrefix}ar";
    };
in
lib.optionalAttrs (stdenv.buildPlatform != stdenv.hostPlatform) (
  lib.mergeAttrsList [
    {
      # Set the target we want to build for (= Cargo target platform, Nixpkgs host platform)
      # The configureCargoCommonVars setup hook will set CARGO_BUILD_TARGET to this value if the user hasn't specified their own target to use
      "${cranePrefix}CARGO_BUILD_TARGET" = stdenv.hostPlatform.rust.rustcTarget;

      # Pull in any compilers we need
      nativeBuildInputs = [
        stdenvBuildHost.cc
        stdenvHostTarget.cc
      ];
    }

    # NOTE: This is Cargo's host platform (i.e. the platform Cargo runs on) and Nixpkgs's build platform.
    (varsForPlatform "HOST" pkgsBuildHost)
    # NOTE: This is Cargo's target platform (i.e. the platform Cargo builds for) and Nixpkgs's host platform.
    (varsForPlatform "TARGET" pkgsHostTarget)
  ]
)
