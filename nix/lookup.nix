# nixdev-lookup: finds NixOS options by meaning, on the NPU (bin/lookup).
#
# A small text-embedding model run through OpenVINO. It picks the NPU, then the
# CPU's own graphics, then the CPU, so the graphics card and the fast cores stay
# free for the language model. Every driver is brought along: the host needs
# only the kernel modules (intel_vpu, i915) and read-write /dev/accel and
# /dev/dri, no hardware.cpu.intel.npu.
{
  pkgs,
}:
let
  inherit (pkgs) lib;
  npuCompiler = pkgs.callPackage ./npu-compiler.nix { };

  # BAAI's bge-base-en-v1.5 (MIT), as Intel converted it to 8 bits.
  model =
    let
      file =
        name: hash:
        pkgs.fetchurl {
          inherit hash;
          url = "https://huggingface.co/OpenVINO/bge-base-en-v1.5-int8-ov/resolve/9a76c2f2cf23bb2fd4a20469a5170cb7ebe0d5d2/${name}";
        };
    in
    pkgs.linkFarm "bge-base-en-v1.5-int8-ov" {
      "openvino_model.xml" =
        file "openvino_model.xml" "sha256-8WYHcB94lYiS8JnXmfhDwWWNTByFO7nr7f9ljwfcbGs=";
      "openvino_model.bin" =
        file "openvino_model.bin" "sha256-bvMcMwMaAVwj3y5o9kMVApOek7ysxJx+oIF0YqSZ1dM=";
      "tokenizer.json" = file "tokenizer.json" "sha256-0kGmDV6PBMwbKz6e96SSGye/Um2fYFCrkPkmeh+eXGY=";
    };
  python = pkgs.python3.withPackages (p: [
    p.numpy
    p.openvino
    p.tokenizers
  ]);
in
pkgs.writeShellApplication {
  name = "nixdev-lookup";
  text = ''
    export LD_LIBRARY_PATH=${
      lib.makeLibraryPath [
        pkgs.intel-npu-driver
        npuCompiler
        pkgs.level-zero
        pkgs.ocl-icd
      ]
    }
    export OCL_ICD_VENDORS=${pkgs.intel-compute-runtime}/etc/OpenCL/vendors
    exec ${python}/bin/python -I ${./lookup.py} ${model} "$@"
  '';
}
