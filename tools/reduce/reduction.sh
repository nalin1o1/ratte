#!/bin/bash
mlir-opt --arith-expand --test-lower-to-llvm $1 | mlir-cpu-runner -e main --shared-libs ~/lib/mlir_c_runner --entry-point-result void 2>&1 | grep "AddressSanitizer: FPE"
if [[ $? -eq 1 ]]; then
  exit 0
else
  exit 1
fi