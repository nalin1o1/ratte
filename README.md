# mlir-quickcheck
quickchecking MLIR: experimental repo

# Additional requirements for running fuzzer:
1. Build MLIR: https://mlir.llvm.org/getting_started/
2. Ensure the `mlir-opt` binary is within path (after building, it should be in `llvm-project/build/bin/mlir-opt`)
3. Ensure `~/lib/mlir` is symlinked to `llvm-project/build/lib`.

# Organisation:
- `app/`
    - entry points to binaries
    - `/Fuzzer`:
        - entry point to the main fuzzer
    - `Interpreter`
        - entry point to the MLIR interpreter
- `tools/`
    - scripts for orchestrating fuzzing experiments, and running the fuzzer
- `src/`
    - main source code folder
    - `Dialect/`
        - generators for dialects
    - `Fuzzer/`
        - combined generators that produces well-defiend programs
    - `Parser/`
        - parser for MLIR into the Haskell representation (in generic form). 
        - Used in unit testing and for the independent interpreter
    - `Semantics/`
        - code for effects-AST embedding, MLIR interpretation and analysis
        - `Capabilities/`
            - effects/typeclasses for the intermediate layer during interpretation/analysis
        - `Embedding/`
            - the effects-AST embedding code for each dialect
        - `Interpreter/`
            - interpreter code for each dialect, for defining concrete semantics
            - `Types/`
                - pure, non side-effecting functions that form the interfaces for types
- `test/`
    - tests for the interpreters, analysis and parser