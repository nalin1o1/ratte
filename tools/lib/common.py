import abc
import argparse
from enum import Enum
import itertools
import random
import re
import shutil
from signal import SIGINT, SIGTERM, signal
import subprocess
from pathlib import Path
from multiprocessing import Pool, Value
import os
import sys
from typing import Optional
import tqdm

TMP : Path = Path("tools/tmp/")

class MatchingOption(Enum):
    EXACT = 0,
    NOADDRESSES = 1

    # fns for arguments in argparse
    # from: https://stackoverflow.com/a/55500795/2938375
    def __str__(self):
        return self.name.lower()

    def __repr__(self):
        return str(self)

    @staticmethod
    def argparse(s):
        try:
            return MatchingOption[s.upper()]
        except KeyError:
            return s
    
class CheckMatch:
    def __init__(self, option : MatchingOption) -> None:
        self.option = option
        self.address_re = re.compile(r"0x[0-9a-fA-F]+")

    def matches(self, s1 : str, s2 : str) -> bool:
        if self.option == MatchingOption.EXACT:
            return s1 == s2
        elif self.option == MatchingOption.NOADDRESSES:
            return self.address_re.sub("", s1) == self.address_re.sub("", s2)
        else:
            raise f"Unknown matching option supplied: {self.option}" 

    def matches_with_error(self, actual : str, expected : str, error : str = "") -> tuple[bool, str]:
        if self.matches(actual, expected):
            return True, ""
        else:
            return False, error

class GenerationError(Exception):
    pass

class GenFileContext:
    def __init__(self, file_id : int, keep_files : bool = False, rand_string_length : int = 10, folder : Optional[Path] = None) -> None:
        self.file_id = file_id
        self.keep_files = keep_files
        # adding a random string to avoid other threads overwriting the folder
        root = folder if folder is not None else TMP

        rand_suffix = "" if rand_string_length == 0 else f"_{rand_string(rand_string_length)}"
        self.file_path = root/f"{self.file_id}_{rand_suffix}"
        self.error_folder = root/"errors"
        self.error_folder.mkdir(parents=True, exist_ok=True)

    def __enter__(self) -> Path:
        signal(SIGINT, self._sigint_handler)
        signal(SIGTERM, self._sigterm_handler)
        self.file_path.mkdir(parents=False, exist_ok=True)
        return self.file_path
    
    def __exit__(self, exc_type, exc_value, traceback) -> bool:
        if exc_value is None:
            # print(f"cleanup (normal) on {self.file_path.name}")
            self._cleanup()
        elif isinstance(exc_value, SystemExit):
            pass # SystemExit goes together with KeyboardInterrupt, which is handles cleanup
        elif not isinstance(exc_value, GenerationError):
            # abnormal termination (some other exception)
            self._cleanup()
        elif isinstance(exc_value, GenerationError):
            self._record_error()
        else:
            print(f"unhandled exception: {repr(exc_value)}")
        return False
    
    def _sigint_handler(self, signal_received, frame):
        # from: https://aalvarez.me/posts/gracefully-exiting-python-context-managers-on-ctrl-c/
        self.__exit__(KeyboardInterrupt, KeyboardInterrupt("Keyboard interrupted."), None)
        sys.exit(0)

    def _sigterm_handler(self, signal_received, frame):
        self.__exit__(InterruptedError, InterruptedError("Process terminated."), None)
        sys.exit(0)

    def _cleanup(self) -> None:
        if not self.keep_files:
            for f in self.file_path.glob('*'):
                if f.is_file(): f.unlink()
            self.file_path.rmdir()

    def _record_error(self) -> None:
        error_path = self.error_folder/self.file_path.name
        shutil.copytree(self.file_path, error_path)
        self._cleanup()

class Fuzzer(abc.ABC):
    def __init__(self, args: argparse.Namespace) -> None:
        self.args = args
        self.match = CheckMatch(args.match)
    
    @abc.abstractmethod
    def run(self, ctx_folder : Path) -> tuple[bool, str]:
        raise NotImplementedError("run method not implemented in Fuzzer class")
    
    @staticmethod
    def build_binary() -> None:
        out = subprocess.run(f"cabal build", shell=True, capture_output=True)
        if out.returncode != 0:
            raise ValueError(f"cabal build failed: {out.stderr.decode('utf-8')}")
        else:
            print("built successfully!")

    def _run_single(self, folder : Path) -> None:
        good, msg = self.run(folder)
        if not good:
            # move file into errors folder
            raise GenerationError(f"file {folder.name} contains errors/UBs: {msg}")

    def run_until_mistmatch(self) -> None:
        self.build_binary()

        generated : int = 1
        while True:
            with GenFileContext(generated, self.args.keep_files) as folder:
                self._run_single(folder)
                print(f"generated and ran {generated} files. all good so far...", end="\r")
            generated += 1
    
    def _run_in_process(self, _) -> None:
        # folder for file based on current process ID
        run_id = os.getpid()
        with GenFileContext(run_id, self.args.keep_files) as folder:
            self._run_single(folder)
                
    # parallelized version of the above function, firing each run to a process
    def run_until_mistmatch_parallel(self, n_threads : int | None = None, n_files : int = int(1e8)) -> None:
        thread_used = n_threads if n_threads is not None else os.cpu_count() - 1
        print(f"running with {thread_used} threads")
        self.build_binary()
        try:
            with Pool(processes=thread_used) as p:
                for _ in tqdm.tqdm(
                    p.imap_unordered(self._run_in_process, itertools.repeat((None,), n_files)), 
                    total=float("inf"),#n_files,
                    desc="generating and executing files"):
                    pass
        except:
            print() # ensure errors are printed on new line, to show progress text above
            raise

def rand_string(len : int) -> str:
    return (f"%0{len}x") % random.randrange(16**len)
    
def extract_oracle_and_file(fuzzer_output : str, file_out : Path) -> str:
    file_content, fuzzer_output = fuzzer_output.strip().split("--== Expected output:")
    fuzzer_output = fuzzer_output.split("--== End of output.")[0].strip()
    file_out.write_text(file_content.strip())
    return fuzzer_output

def base_parser(name : str) -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog=name)
    parser.add_argument("--keep-files", help="Keep generated files", action="store_true")
    parser.add_argument("--match", help="Matching conditions", type=MatchingOption.argparse, choices=list(MatchingOption), default=MatchingOption.EXACT)
    parser.add_argument("-j", "--jobs", help="Number of parallel jobs to run", type=int, default=None)
    parser.add_argument("--debug", help="Debug mode", action="store_true")
    return parser

def sem_parser(name : str) -> argparse.ArgumentParser:
    parser = base_parser(name)
    parser.add_argument("-hs", "--haskell", help="Args to pass into mlir-quickcheck", required=True, type=str)
    parser.add_argument("-m", "--mlir", help="Args to pass to mlir-opt", required=True, type=str)
    parser.add_argument("-l", "--llvm", help="Args to pass to mlir-cpu-runner (llvm interpreter)", required=True, type=str)
    return parser