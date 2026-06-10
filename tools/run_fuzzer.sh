#!/bin/bash

FUZZER=$1
EXTRA_ARGS=$2
LIB=$HOME/lib/mlir
LLVM_ARGS="-e main --shared-libs \"$LIB/libmlir_c_runner_utils.so,$LIB/libmlir_runner_utils.so\" --entry-point-result void"

case $FUZZER in

  arith | Arith)
    python -m tools.scripts.check_semantics \
      --match=exact \
      --haskell="-d arithsem -n=500"\
      --mlir="--arith-expand --test-lower-to-llvm" \
      --llvm="$LLVM_ARGS" \
      "${@:2}"
    ;;

  linalg-generic | LinAlgGeneric)
    ASAN_OPTIONS="detect_leaks=0" \
      python -m tools.scripts.check_semantics \
        --match=noaddresses \
        --haskell="-d linalgg -n=50"\
        --mlir="-one-shot-bufferize -func-bufferize -cse -canonicalize -convert-vector-to-scf -test-lower-to-llvm" \
        --llvm="$LLVM_ARGS" \
        "${@:2}"
    ;;

  tensor | Tensor)
    ASAN_OPTIONS="detect_leaks=0" \
      python -m tools.scripts.check_semantics \
        --match=noaddresses \
        --haskell="-d tensor -n=200"\
        --mlir="-one-shot-bufferize -func-bufferize -cse -canonicalize -convert-vector-to-scf -test-lower-to-llvm" \
        --llvm="$LLVM_ARGS" \
        "${@:2}"
    ;;

  *)
    echo "unknown fuzzer name."
    ;;
esac