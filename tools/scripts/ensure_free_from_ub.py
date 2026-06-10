"""
Run the below until it returns an error: then you know there is UB. Stop the script after maybe a few minutes.
cabal run > tools/tmp/out.mlir && \
    mlir-opt --arith-expand --test-lower-to-llvm tools/tmp/out.mlir > tools/tmp/out.llvm && \
    mlir-cpu-runner -e main --shared-libs ~/lib/mlir/libmlir_c_runner_utils.so --entry-point-result void tools/tmp/out.llvm
"""
from pathlib import Path
import subprocess
import argparse
from tools.lib.common import Fuzzer, MatchingOption, CheckMatch, sem_parser
from tools.scripts.check_semantics import extract_oracle_and_file

UB_REPEAT : int = 3
    
def tup_to_str(t : tuple[str]) -> str:
    t0, t1 = t
    return t0 + t1
    
def ensure_deterministic(m : CheckMatch, ctx_folder : Path, repeats: int, cmd: str) -> tuple[bool, str]:
    outputs : list[(str, str)] = []
    for _ in range(repeats): 
        res = subprocess.run(cmd, shell=True, capture_output=True)
        outputs.append((res.stdout.decode("utf-8"), res.stderr.decode("utf-8")))

    output_strs = list(map(tup_to_str, outputs))
    if all(m.matches(output_strs[0], x) for x in output_strs):
        return True, ""
    else:
        for i, o in enumerate(outputs):
            stdout, stderr = o
            with open(ctx_folder/f"run_{i+1}.txt", "w") as f:
                f.write("stdout:")
                f.write(stdout)
                f.write("stderr:")
                f.write(stderr)
        return False, f"execution contains poison. Check {ctx_folder} for outputs" 

class UBFuzzer(Fuzzer):
    def __init__(self, args: argparse.Namespace) -> None:
        super().__init__(args)

    def run(self, ctx_folder : Path) -> tuple[bool, str]:
        out_mlir = ctx_folder/"out.mlir"
        out_llvm = ctx_folder/"out.llvm"
        out_stderr = ctx_folder/"stderr.log"

        out1 = subprocess.run(f"cabal run mlir-quickcheck -v0 -- {self.args.haskell}", 
                        shell=True, capture_output=True)
        if out1.returncode != 0:
            return False, out1.stderr.decode("utf-8")
        
        _ = extract_oracle_and_file(out1.stdout.decode("utf-8"), out_mlir)
        
        out2 = subprocess.run(f"mlir-opt {self.args.mlir} {out_mlir} 1>{out_llvm}", 
                        shell=True, capture_output=True)
        if out2.returncode != 0:
            return False, out2.stderr.decode("utf-8")
        
        exec_cmd = f"mlir-cpu-runner {self.args.llvm} {out_llvm}"
        out3 = subprocess.run(exec_cmd, 
                            shell=True, capture_output=True)
        if (out3.returncode == 0):
            return ensure_deterministic(self.match, ctx_folder=ctx_folder, repeats=UB_REPEAT, cmd=exec_cmd)
        else:
            return False, out3.stderr.decode("utf-8")

if __name__ == "__main__":
    args = sem_parser("tools.scripts.ensure_free_from_ub").parse_args()
    fuzzer = UBFuzzer(args)
    fuzzer.run_until_mistmatch()