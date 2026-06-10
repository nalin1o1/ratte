import argparse
from pathlib import Path
import subprocess

from tools.lib.common import Fuzzer, extract_oracle_and_file, sem_parser

class SemanticFuzzer(Fuzzer):
    def __init__(self, args: argparse.Namespace) -> None:
        super().__init__(args)

    def run(self, ctx_folder : Path) -> tuple[bool, str]:
        out_mlir = ctx_folder/"out.mlir"
        out_llvm = ctx_folder/"out.llvm"
        out_expected = ctx_folder/"expected.out"
        out_actual = ctx_folder/"actual.out"
        out_stderr = ctx_folder/"stderr.log"

        executionMode = "debug" if self.args.debug else "prod"
        out1 = subprocess.run(f"cabal run mlir-quickcheck -v0 -- {self.args.haskell} --mode={executionMode}", shell=True, capture_output=True)
        if out1.returncode != 0:
            return False, out1.stderr.decode("utf-8")
        
        expected_out = extract_oracle_and_file(
            out1.stdout.decode("utf-8"), 
            out_mlir)
        out_expected.write_text(expected_out)
        
        out2 = subprocess.run(f"mlir-opt {self.args.mlir} {out_mlir} 1>{out_llvm}", 
                        shell=True, capture_output=True)
        if out2.returncode != 0:
            return False, out2.stderr.decode("utf-8")
        
        exec_cmd = f"mlir-cpu-runner {self.args.llvm} {out_llvm}"
        out3 = subprocess.run(exec_cmd, 
                            shell=True, capture_output=True)
        if (out3.returncode == 0):
            out3_out_str = out3.stdout.decode("utf-8").strip()
            out_actual.write_text(out3_out_str)
            return self.match.matches_with_error(out3_out_str, expected_out, "semantics disagrees")
        else:
            return False, out3.stderr.decode("utf-8")

if __name__ == "__main__":
    args = sem_parser("tools.script.check_semantics").parse_args()
    fuzzer = SemanticFuzzer(args)
    fuzzer.run_until_mistmatch_parallel(args.jobs)