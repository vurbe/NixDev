# Intel's NPU compiler, the piece nixpkgs' intel-npu-driver leaves out.
#
# Without it the driver opens the NPU but every model fails to compile with
# ZE_RESULT_ERROR_UNSUPPORTED_FEATURE. Taken from Intel's own driver release,
# which must be the version of nixpkgs' driver: move the two together.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  dpkg,
  onetbb,
  zlib,
  zstd,
  intel-npu-driver,
}:
assert lib.assertMsg (intel-npu-driver.version == "1.38.0")
  "nix/npu-compiler.nix is for NPU driver 1.38.0, nixpkgs has ${intel-npu-driver.version}: move it to the same release";
stdenv.mkDerivation {
  pname = "intel-npu-compiler";
  version = "1.38.0";

  src = fetchurl {
    url = "https://github.com/intel/linux-npu-driver/releases/download/v1.38.0/linux-npu-driver-v1.38.0.20260910-34487311128-ubuntu2404.tar.gz";
    hash = "sha256-HvzUtgwiq+51HY8nBZYsvMKlad5Fx+DmcM8Ir7/NwdI=";
  };
  sourceRoot = ".";

  nativeBuildInputs = [
    autoPatchelfHook
    dpkg
  ];
  buildInputs = [
    onetbb
    zlib
    zstd
    stdenv.cc.cc.lib
  ];

  installPhase = ''
    runHook preInstall
    dpkg-deb -x intel-driver-compiler-npu_*.deb compiler
    install -Dm755 -t $out/lib $(find compiler -name 'libopenvino_intel_npu_compiler*.so' -type f)
    # The name nixpkgs' driver opens; the loader finds its other half beside it.
    ln -s libopenvino_intel_npu_compiler_loader.so $out/lib/libnpu_driver_compiler.so
    runHook postInstall
  '';

  meta = {
    description = "Compiler for Intel NPUs, used by the Level Zero NPU driver";
    homepage = "https://github.com/intel/linux-npu-driver";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
  };
}
