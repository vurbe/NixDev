# llama.cpp for bin/llm, from the `llama-cpp` input.
#
# Upstream's own package compiles the CPU code for plain x86-64, and the
# model's experts run there: building every CPU variant and choosing at run
# time doubled the speed. CUDA 12 because 13 dropped Pascal (the GTX 1070 Ti,
# capability 6.1), and over Vulkan that card reads prompts three times slower.
# Vulkan is built too, for the machines without an NVIDIA card.
{
  nixpkgs,
  system,
  src,
}:
let
  cuda = system == "x86_64-linux";
  pkgs = import nixpkgs {
    inherit system;
    config = {
      allowUnfree = cuda; # CUDA
      cudaCapabilities = [ "6.1" ];
      cudaForwardCompat = false;
    };
    overlays = [ (final: _: { cudaPackages = final.cudaPackages_12_9; }) ];
  };
  inherit (pkgs) lib;
  linux = pkgs.stdenv.hostPlatform.isLinux;
in
(pkgs.callPackage "${src}/.devops/nix/package.nix" {
  useCuda = cuda;
  useVulkan = linux;
  useWebUi = false;
}).overrideAttrs
  (old: {
    cmakeFlags =
      old.cmakeFlags
      ++ lib.optionals linux [
        "-DGGML_BACKEND_DL=ON"
        "-DGGML_CPU_ALL_VARIANTS=ON"
      ];
  })
