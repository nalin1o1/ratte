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

class JustRun(Fuzzer):
    def __init__(self, args: argparse.Namespace) -> None:
        super().__init__(args)
        init_generation_folder()

    def just_run(self) -> None:
        self.build_binary()

        start_time = time.time()
        for i in range(self.args.nfiles):
            with GenFileContext(i, keep_files=True, folder=get_folder(self.args.experiment), rand_string_length=0) as folder:
                _, _ = self.run(folder)
                print(f"generated and ran {i} files. all good so far...", end="\r")
        end_time = time.time()
        print(f"total time taken: {end_time - start_time}s")

    def run(self, ctx_folder : Path) -> tuple[bool, str]:
        out1 = subprocess.run(f"cabal run mlir-quickcheck -v0 -- {get_haskell_cmds(self.args.experiment)}", shell=True, capture_output=True)
        return out1.returncode == 0, out1.stderr.decode("utf-8")


if __name__ == "__main__":
    parser = base_parser("tools.scripts.ratte_run")
    parser.add_argument("--experiment", help="Which experiment to run", type=Experiment.argparse, choices=list(Experiment), required=True)
    parser.add_argument("--nfiles", help="Number of files to generate", type=int, default=10)
    args = parser.parse_args()

    fuzzer = JustRun(args)
    fuzzer.just_run()