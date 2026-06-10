#!/bin/bash
mlir-opt --arith-expand --test-lower-to-llvm $1 
if [[ $? -eq 0 ]]; then
  exit 1
else
  exit 0
fi