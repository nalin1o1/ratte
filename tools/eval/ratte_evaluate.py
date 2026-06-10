import argparse
from pathlib import Path
from pprint import pprint
import subprocess
import time

from tools.eval.mlirsmith_evaluate import Experiment, ExperimentResult, count_file_lines, get_folder, get_compile_args, evaluate_result, init_generation_folder, save_result
from tools.lib.common import Fuzzer, GenFileContext, base_parser, extract_oracle_and_file

def get_haskell_cmds(experiment : Experiment) -> str:
    if experiment == Experiment.ARITH:
        return "-n=200 -d=arithsem"
    if experiment == Experiment.LINALG:
        return "-n=50 -d=linalgg"
    if experiment == Experiment.TENSOR:
        return "-n=50 -d=tensor"
    raise f"Unknown experiment: {experiment}"

class CompileEvaluation(Fuzzer):
    def __init__(self, args: argparse.Namespace) -> None:
        super().__init__(args)
        init_generation_folder()

    def run_and_evaluate_files(self) -> None:
        self.build_binary()

        start_time = time.time()
        results : list[ExperimentResult] = []
        for i in range(self.args.nfiles):
            with GenFileContext(i, keep_files=True, folder=get_folder(self.args.experiment), rand_string_length=0) as folder:
                good, msg = self.run(folder)
                file_length = count_file_lines(folder/"out.mlir")
                if good:
                    results.append(ExperimentResult(True, file_length, True, file=str(folder)))
                else:
                    results.append(ExperimentResult(True, file_length, False, file=str(folder), compiler_errors=msg))
                print(f"generated and ran {i} files. all good so far...", end="\r")
        end_time = time.time()
        save_result(results, self.args.experiment)
        
        print()
        evaluation = evaluate_result(results)        
        pprint(evaluation)
        print(f"total time taken: {end_time - start_time}s")

    def run(self, ctx_folder : Path) -> tuple[bool, str]:
        out_mlir = ctx_folder/"out.mlir"
        out_expected = ctx_folder/"expected.out"

        out1 = subprocess.run(f"cabal run mlir-quickcheck -v0 -- {get_haskell_cmds(self.args.experiment)}", shell=True, capture_output=True)
        if out1.returncode != 0:
            return False, out1.stderr.decode("utf-8")
        
        expected_out = extract_oracle_and_file(
            out1.stdout.decode("utf-8"), 
            out_mlir)
        out_expected.write_text(expected_out)
        
        mlir_opt_cmd = " ".join(get_compile_args(self.args.experiment))
        out2 = subprocess.run(f"mlir-opt {mlir_opt_cmd} {out_mlir}", 
                        shell=True, capture_output=True)
        return out2.returncode == 0, out2.stderr.decode("utf-8")

if __name__ == "__main__":
    parser = base_parser("tools.scripts.evaluate_ratte")
    parser.add_argument("--experiment", help="Which experiment to run", type=Experiment.argparse, choices=list(Experiment), required=True)
    parser.add_argument("--nfiles", help="Number of files to generate", type=int, default=10)
    args = parser.parse_args()

    fuzzer = CompileEvaluation(args)
    fuzzer.run_and_evaluate_files()